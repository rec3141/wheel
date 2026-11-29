class_name AudioDirector
extends Node
## Plays Wheel's sound. Listens on the Bus and reads the World; never writes
## to either (except Bus "cue", the visual twin of a sound cue).
##
## - Buses: Music (stems, one bus per stem underneath), Stingers, Ambience,
##   Positional, SFX, UI, created in code (_ensure_buses).
## - Music: a MusicMachine per life turns events into commands; this node
##   applies them. Cuts (fade <= 0.03 s) set the player volume in the same
##   call as the event, so the Hell riff stops on the frame the Hold event
##   arrives; the mixer then ramps the change over one mix block (512 frames,
##   11.6 ms at 44.1 kHz). See audio/README.md for the measured latency.
## - Positional: whispers in wall cells, one loop per landmark, loops on
##   entities (phone, flame), one-shots at event positions, bat echoes from
##   raycasts. AudioStreamPlayer3D under the pipeline's SubViewport, whose
##   camera is the listener (audio_listener_enable_3d is switched on here).
## - Footsteps from player speed, a heartbeat from fear, god-realm layers.
## Options: data/tuning.json "audio" (volumes, reduced intensity, mono...).

const CONFIG_PATH := "res://data/audio.json"
const MANIFEST_PATH := "res://assets/audio/manifest.json"
const AUDIO_DIR := "res://assets/audio/"
const BUSES := ["Music", "Stingers", "Ambience", "Positional", "SFX", "UI"]
const CUT_FADE := 0.03       ## fades at or below this are applied instantly

class Stem:
	const INSTANT := 0.03
	var key := ""
	var player: AudioStreamPlayer
	var gain := 0.0          ## linear, current
	var target := 0.0        ## linear
	var rate := 0.0          ## linear units per second
	var extra_db := 0.0      ## from param_gain
	var sync := ""

	func set_target(db: float, fade: float) -> void:
		target = db_to_linear(db) if db > -79.0 else 0.0
		if fade <= INSTANT:
			gain = target
			rate = 0.0
			apply()
		else:
			rate = absf(target - gain) / fade

	func step(dt: float) -> void:
		if gain != target:
			gain = move_toward(gain, target, rate * dt) if rate > 0.0 else target
			apply()

	func apply() -> void:
		if player:
			player.volume_db = linear_to_db(gain) + extra_db if gain > 1e-4 else -80.0

var main: Node = null            ## scenes/main.gd: we read main.world and main.pipeline
var w: World
var config: Dictionary = {}
var manifest: Dictionary = {}
var machine: MusicMachine
var realm_cfg: Dictionary = {}
var stems: Dictionary = {}       ## key -> Stem
var params: Dictionary = {}
var rng := RandomNumberGenerator.new()   ## audio-only randomness; never touches the sim
var last_cut: Dictionary = {}    ## timing of the last instant cut (latency measurement)
var log_cuts := false

var _old: Array = []             ## [Stem] fading out from the previous life
var _streams: Dictionary = {}
var _space: Node3D
var _pool2d: Array = []
var _pool3d: Array = []
var _scheduled: Array = []       ## [{at, cmd}]
var _whispers: Array = []
var _whisper_cfg: Dictionary = {}
var _whisper_db := 0.0
var _whisper_cue_at := -100.0
var _landmarks: Array = []
var _ent_loops: Dictionary = {}  ## entity id -> {player, spec}
var _layers: Array = []
var _layers_db := 0.0
var _pulse_next := 0.0
var _pulse_bpm_fixed := -1.0
var _steps := ""
var _step_dist := 0.0
var _last_step := 0
var _clock := 0.0
var _duck := 0.0
var _duck_until := -1.0
var _still := 0.0
var _still_reported := 0
var _was_moving := false
var _silenced := false
var _cued_once: Dictionary = {}
var _probe_frame := -1
var _buffer: Array = []          ## events of a life being built, replayed once it is presented
var _buffering := false
var _whisper_level_db := 0.0
var _warned: Dictionary = {}
var _hold_until := -1.0          ## start_delay: state changes wait until then
## The fidelity ladder: current values on the World bus, and the cross-fade
## between the last realm's rung and this one's (data/audio.json "fidelity").
const FID_KEYS := ["crush", "lowpass_hz", "width", "reverb", "room"]
var fidelity: Dictionary = {}
var _fid_from: Dictionary = {}
var _fid_to: Dictionary = {}
var _fid_t := 1.0
var _fid_dur := 4.0

func _ready() -> void:
	config = JsonUtil.load_dict(CONFIG_PATH)
	manifest = JsonUtil.load_dict(MANIFEST_PATH).get("assets", {})
	_ensure_buses()
	apply_options()
	Bus.subscribe_all(_on_event)
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--audio-log":
			log_cuts = true
		if args[i] == "--audio-probe" and i + 1 < args.size():
			_probe_frame = int(args[i + 1])
			log_cuts = true
			# latency probe: only the music stems are heard, so the cut is a clean drop
			for b in ["Ambience", "Stingers", "Positional", "SFX", "UI"]:
				AudioServer.set_bus_mute(AudioServer.get_bus_index(b), true)

func _exit_tree() -> void:
	Bus.unsubscribe_all(_on_event)
	for n in find_children("*", "AudioStreamPlayer", true, false):
		(n as AudioStreamPlayer).stop()
	if _space:
		for n in _space.get_children():
			(n as AudioStreamPlayer3D).stop()
	_streams.clear()

# ---------------------------------------------------------------------------
# Buses and options
# ---------------------------------------------------------------------------

func _ensure_buses() -> void:
	# The fidelity ladder lives on "World": everything but UI passes through it.
	# Created first, because a bus may only send to a bus left of it.
	var wi := _bus("World", "Master")
	if AudioServer.get_bus_effect_count(wi) == 0:
		var crush := AudioEffectDistortion.new()
		crush.mode = AudioEffectDistortion.MODE_LOFI
		AudioServer.add_bus_effect(wi, crush)                       # 0: bit crush
		AudioServer.add_bus_effect(wi, AudioEffectLowPassFilter.new())  # 1: band limit
		AudioServer.add_bus_effect(wi, AudioEffectStereoEnhance.new())  # 2: width
		var verb := AudioEffectReverb.new()
		verb.dry = 1.0
		AudioServer.add_bus_effect(wi, verb)                         # 3: tail
	for b in BUSES:
		_bus(b, "Master" if b == "UI" else "World")
	if AudioServer.get_bus_effect_count(0) == 0:
		var mono := AudioEffectStereoEnhance.new()
		mono.pan_pullout = 0.0
		AudioServer.add_bus_effect(0, mono)
		AudioServer.add_bus_effect(0, AudioEffectLimiter.new())
	for b in ["SFX", "Stingers", "UI"]:
		var i := AudioServer.get_bus_index(b)
		if AudioServer.get_bus_effect_count(i) == 0:
			var shelf := AudioEffectHighShelfFilter.new()
			shelf.cutoff_hz = 6000.0
			shelf.gain = 0.5
			AudioServer.add_bus_effect(i, shelf)
			var lim := AudioEffectLimiter.new()
			lim.threshold_db = -10.0
			lim.ceiling_db = -4.0
			AudioServer.add_bus_effect(i, lim)

## Find or create a bus that sends to `send`. Returns its index.
func _bus(bus_name: String, send := "Music") -> int:
	var i := AudioServer.get_bus_index(bus_name)
	if i == -1:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, send)
	return i

## Read data/tuning.json "audio" and set bus volumes and option effects.
## Call again after changing settings.
func apply_options() -> void:
	AudioServer.set_bus_volume_db(0, Tuning.f("audio.master_db", 0.0))
	var reduced := bool(Tuning.v("audio.reduced_intensity", false))
	for b in BUSES:
		var i := AudioServer.get_bus_index(b)
		var v := Tuning.f("audio.%s_db" % b.to_lower(), 0.0)
		if reduced:
			v += Tuning.f("audio.reduced_intensity_%s_db" % b.to_lower(), 0.0)
		AudioServer.set_bus_volume_db(i, v)
	AudioServer.set_bus_effect_enabled(0, 0, bool(Tuning.v("audio.mono", false)))
	for b in ["SFX", "Stingers", "UI"]:
		var i := AudioServer.get_bus_index(b)
		AudioServer.set_bus_effect_enabled(i, 0, bool(Tuning.v("audio.reduce_high_freq", false)))
		AudioServer.set_bus_effect_enabled(i, 1, reduced)

## The rung for a realm config: its "fidelity" over the global default.
func fidelity_for(rc: Dictionary) -> Dictionary:
	var f: Dictionary = config.get("global", {}).get("fidelity_default", {}).duplicate()
	f.merge(rc.get("fidelity", {}), true)
	var out := {}
	var neutral := {"crush": 0.0, "lowpass_hz": 20000.0, "width": 1.0, "reverb": 0.0, "room": 0.5}
	for k in FID_KEYS:
		out[k] = float(f.get(k, neutral[k]))
	return out

## Move the World bus to rung `f` over `fade` seconds (0 = now). The first
## life starts on its rung; later lives cross-fade across the rebirth.
func set_fidelity(f: Dictionary, fade: float) -> void:
	if fidelity.is_empty() or fade <= 0.0:
		_fid_t = 1.0
		_apply_fidelity(f)
		return
	_fid_from = fidelity.duplicate()
	_fid_to = f.duplicate()
	_fid_dur = fade
	_fid_t = 0.0

func _apply_fidelity(f: Dictionary) -> void:
	fidelity = f.duplicate()
	var wi := AudioServer.get_bus_index("World")
	if wi < 0 or AudioServer.get_bus_effect_count(wi) < 4:
		return
	var crush := AudioServer.get_bus_effect(wi, 0) as AudioEffectDistortion
	crush.drive = clampf(float(f["crush"]), 0.0, 1.0)
	AudioServer.set_bus_effect_enabled(wi, 0, crush.drive > 0.01)
	var lpf := AudioServer.get_bus_effect(wi, 1) as AudioEffectLowPassFilter
	lpf.cutoff_hz = float(f["lowpass_hz"])
	AudioServer.set_bus_effect_enabled(wi, 1, lpf.cutoff_hz < 19000.0)
	var width := AudioServer.get_bus_effect(wi, 2) as AudioEffectStereoEnhance
	width.pan_pullout = float(f["width"])
	AudioServer.set_bus_effect_enabled(wi, 2, absf(width.pan_pullout - 1.0) > 0.01)
	var verb := AudioServer.get_bus_effect(wi, 3) as AudioEffectReverb
	verb.wet = clampf(float(f["reverb"]), 0.0, 1.0)
	verb.room_size = clampf(float(f["room"]), 0.0, 1.0)
	AudioServer.set_bus_effect_enabled(wi, 3, verb.wet > 0.01)

func _music_base_db() -> float:
	var v := Tuning.f("audio.music_db", 0.0)
	if bool(Tuning.v("audio.reduced_intensity", false)):
		v += Tuning.f("audio.reduced_intensity_music_db", 0.0)
	return v

# ---------------------------------------------------------------------------
# Streams
# ---------------------------------------------------------------------------

func stream(asset: String) -> AudioStream:
	if _streams.has(asset):
		return _streams[asset]
	var s: AudioStream = null
	var m: Dictionary = manifest.get(asset, {})
	var files: Array = [String(m["file"])] if m.has("file") else [asset + ".ogg", asset + ".wav"]
	for f in files:
		var path: String = AUDIO_DIR + String(f)
		if ResourceLoader.exists(path):
			s = load(path)
			break
	if s and bool(m.get("loop", false)):
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		elif s is AudioStreamWAV:
			var wav := s as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(m.get("frames", 0))
	_streams[asset] = s
	return s

func _length(asset: String) -> float:
	return float(manifest.get(asset, {}).get("seconds", 1.0))

# ---------------------------------------------------------------------------
# Lives
# ---------------------------------------------------------------------------

## Attach to a world (Main calls this through life_presented; tests call it).
func begin_life(world: World) -> void:
	_end_life_audio()
	w = world
	rng.seed = hash([world.life_seed, "audio"])
	machine = MusicMachine.from_config(config, world.realm_id)
	realm_cfg = machine.cfg
	set_fidelity(fidelity_for(realm_cfg), float(config.get("global", {}).get("fidelity_fade", 4.0)))
	params = {}
	_silenced = false
	_pulse_bpm_fixed = -1.0
	_whisper_db = 0.0
	_whisper_level_db = 0.0
	_layers_db = 0.0
	_space = _make_space()
	# Stems: every loop starts now, silent, so sync groups are sample-locked
	# and a state change is only ever a volume change.
	var started: Array = []
	var stem_cfg: Dictionary = realm_cfg.get("stems", {})
	for k in stem_cfg.keys():
		var sc: Dictionary = stem_cfg[k]
		var st := Stem.new()
		st.key = k
		st.sync = String(sc.get("sync", ""))
		var p := AudioStreamPlayer.new()
		var bus := "%s.%s" % [String(w.realm_id), k]
		_bus(bus, String(sc.get("bus", "Music")))
		p.bus = bus
		p.stream = stream(String(sc.get("asset", "")))
		p.pitch_scale = float(sc.get("pitch", 1.0))
		p.volume_db = -80.0
		add_child(p)
		st.player = p
		stems[k] = st
		started.append(p)
	for p in started:
		if p.stream:
			p.play()
	machine.bar_seconds = _bar_seconds()
	_steps = String(realm_cfg.get("steps", ""))
	var body := _body()
	var cmds := machine.start()
	if body != "" and realm_cfg.get("bodies", {}).has(body):
		var b: Dictionary = realm_cfg["bodies"][body]
		_steps = String(b.get("steps", _steps))
		cmds.append_array(machine.enter(String(b.get("state", "")), -1.0, {}))
	var delay: float = float(realm_cfg.get("start_delay", 0.0))
	_hold_until = _clock + delay
	for c in cmds:
		if delay > 0.0:
			_scheduled.append({"at": _clock + delay, "cmd": c})
		else:
			_apply(c)
	_setup_whispers()
	_setup_landmarks()
	_setup_layers()
	for e in w.entities:
		_maybe_entity_loop(e)
	# replay what the realm said while its world was being built
	_buffering = false
	var held := _buffer.duplicate()
	_buffer.clear()
	for ev in held:
		_dispatch(ev[0], ev[1], Time.get_ticks_usec())

## The animal body of this life, if the realm has one (realms/animals.gd "body").
func _body() -> String:
	if w == null or w.realm == null:
		return ""
	var b = w.realm.get("body")
	return String(b) if b != null else ""

func _bar_seconds() -> float:
	for k in stems:
		var st: Stem = stems[k]
		if st.sync != "":
			var m: Dictionary = manifest.get(String(realm_cfg["stems"][k].get("asset", "")), {})
			if m.has("bpm"):
				return 60.0 / float(m["bpm"]) * float(m.get("beats_per_bar", 4))
	return 0.0

func _make_space() -> Node3D:
	var parent: Node = self
	if main and main.get("pipeline") and main.pipeline.viewport:
		var vp: SubViewport = main.pipeline.viewport
		vp.audio_listener_enable_3d = true
		parent = vp
	var n := Node3D.new()
	n.name = "AudioSpace"
	parent.add_child(n)
	return n

func _end_life_audio() -> void:
	var fade := Tuning.f("audio.realm_fade_out", 1.5)
	for k in stems:
		var st: Stem = stems[k]
		st.set_target(-80.0, fade)
		_old.append(st)
	stems.clear()
	_scheduled.clear()
	for p in _pool3d:
		p.queue_free()
	_pool3d.clear()
	for x in _whispers + _landmarks:
		(x["player"] as Node).queue_free()
	for id in _ent_loops:
		(_ent_loops[id]["player"] as Node).queue_free()
	for l in _layers:
		var lp: AudioStreamPlayer = l["player"]
		var tw := lp.create_tween()
		tw.tween_property(lp, "volume_db", -80.0, fade)
		tw.tween_callback(lp.queue_free)
	_whispers.clear()
	_landmarks.clear()
	_ent_loops.clear()
	_layers.clear()
	if _space:
		_space.queue_free()
		_space = null
	w = null

# ---------------------------------------------------------------------------
# Events
# ---------------------------------------------------------------------------

func _on_event(name: StringName, data: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	# A new World emits life_started, spawned, its realm's setup events and
	# music cues while it is being built, before Main presents it. Hold
	# those back and replay them to the new life's machine.
	if name == &"life_started":
		_buffering = true
		_buffer.clear()
	if name == &"life_presented":
		if main and main.get("world"):
			begin_life(main.world)
	elif _buffering:
		_buffer.append([name, data])
		return
	_dispatch(name, data, t0)

func _dispatch(name: StringName, data: Dictionary, t0: int) -> void:
	if w == null or machine == null:
		return
	var g: Dictionary = config.get("global", {})
	match name:
		&"cue":
			var cs: Dictionary = g.get("cue_sounds", {})
			if cs.has(String(data.get("name", ""))):
				_play_spec(cs[String(data["name"])], data)
			return
		&"spawned":
			var e := w.entity(int(data.get("id", -1)))
			if e:
				_maybe_entity_loop(e)
		&"despawned":
			var id := int(data.get("id", -1))
			if _ent_loops.has(id):
				(_ent_loops[id]["player"] as Node).queue_free()
				_ent_loops.erase(id)
		&"entered_chunk":
			if bool(data.get("landmark", false)):
				_discover(String(data.get("slot", "")))
		&"whispers":
			_on_whispers(data)
		&"sfx":
			var sname := String(data.get("name", ""))
			var names: Dictionary = g.get("sfx_names", {})
			if names.has(sname):
				_play_spec(names[sname], data)
			elif stream(sname) != null:
				_play_spec({"asset": sname}, data)
			elif not _warned.has(sname):
				_warned[sname] = true
				push_warning("audio: no sound for sfx '%s' (add it to data/audio.json sfx_names)" % sname)
	var cmds := machine.handle(name, data)
	for c in cmds:
		_apply(c)
	if not cmds.is_empty() and not last_cut.is_empty() and last_cut.get("pending", false):
		last_cut["event"] = String(name)
		last_cut["event_usec"] = t0
		last_cut["handled_usec"] = Time.get_ticks_usec()
		last_cut["pending"] = false
		if log_cuts:
			print("[audio] cut on '%s' -> state %s: applied %d us after the event, physics frame %d, process frame %d, next mix in %.1f ms, output latency %.1f ms" % [
				name, machine.state, last_cut["handled_usec"] - t0, Engine.get_physics_frames(), Engine.get_process_frames(),
				AudioServer.get_time_to_next_mix() * 1000.0, AudioServer.get_output_latency() * 1000.0])

## Play an asset spec {asset, bus?, gain_db?, pitch?, at?} for a payload; with
## no "at", a payload "pos" or entity "id" places it in the world.
func _play_spec(spec: Dictionary, data: Dictionary) -> void:
	if String(spec.get("asset", "")) == "":
		return
	var c := spec.duplicate()
	c["op"] = "play"
	c["data"] = data
	if not c.has("bus"):
		c["bus"] = "SFX"
	if not c.has("at"):
		if data.get("pos") is Vector2:
			c["at"] = "pos"
			c.erase("bus")
	_apply(c)

## Ghosts: Bus whispers {level 0..1, positions?}. Level scales every
## emitter; positions (floor markers) replace the emitter set.
func _on_whispers(data: Dictionary) -> void:
	var lv := float(data.get("level", 1.0))
	_whisper_level_db = linear_to_db(lv) if lv > 0.001 else -80.0
	if data.has("positions") and (data["positions"] as Array).size() > 0 and not _whisper_cfg.is_empty():
		for x in _whispers:
			(x["player"] as Node).queue_free()
		_whispers.clear()
		var cells: Array = []
		for p in data["positions"]:
			var c := _wall_beside(w.level.grid.cell_of(p))
			if c != Vector2i(-1, -1) and not cells.has(c):
				cells.append(c)
		_make_whispers(cells)
	for x in _whispers:
		var p: AudioStreamPlayer3D = x["player"]
		if p.playing:
			p.create_tween().tween_property(p, "volume_db", _whisper_gain(), 1.0)

func _whisper_gain() -> float:
	var g := _whisper_db + _whisper_level_db
	return g if g > -79.0 else -80.0

## Feed an internal event (audio_still / audio_moving) to the machine only.
func _internal(name: StringName, data: Dictionary) -> void:
	if machine:
		for c in machine.handle(name, data):
			_apply(c)

func _apply(c: Dictionary) -> void:
	match String(c.get("op", "")):
		"state":
			_apply_state(c)
		"play":
			var delay: float = float(c.get("delay", 0.0))
			if delay > 0.0:
				var c2 := c.duplicate()
				c2.erase("delay")
				_scheduled.append({"at": _clock + delay, "cmd": c2})
			else:
				_play(c)
		"cue":
			Bus.emit(&"cue", {"name": c.get("name", ""), "text": c.get("text", "")})
		"param":
			params[String(c["name"])] = float(c["value"])
		"silence":
			_silence(float(c.get("fade", 0.2)))
		"echoes":
			_echoes()

func _apply_state(c: Dictionary) -> void:
	if _clock < _hold_until:
		_scheduled.append({"at": _hold_until, "cmd": c})
		return
	var fade: float = float(c.get("fade", 1.0))
	var fades: Dictionary = c.get("fades", {})
	var cut := false
	for k in c["gains"]:
		if not stems.has(k):
			continue
		var st: Stem = stems[k]
		var f: float = float(fades.get(k, fade))
		if f <= CUT_FADE and st.gain > 0.0 and float(c["gains"][k]) <= -79.0:
			cut = true
		st.set_target(float(c["gains"][k]), f)
	if c.has("layers"):
		_layers_db = float(c["layers"])
		for l in _layers:
			var lp: AudioStreamPlayer = l["player"]
			if _layers_db <= -79.0 and lp.playing:
				var tw := lp.create_tween()
				tw.tween_property(lp, "volume_db", -80.0, fade)
				tw.tween_callback(lp.stop)
	if c.has("whispers"):
		_whisper_db = float(c["whispers"])
		for x in _whispers:
			var p: AudioStreamPlayer3D = x["player"]
			var tw := p.create_tween()
			tw.tween_property(p, "volume_db", _whisper_gain(), maxf(fade, 0.3))
	if c.has("pulse_bpm"):
		_pulse_bpm_fixed = float(c["pulse_bpm"])
	if cut:
		last_cut = {"pending": true, "state": c["state"], "physics_frame": Engine.get_physics_frames(),
			"process_frame": Engine.get_process_frames(), "time_to_next_mix": AudioServer.get_time_to_next_mix(),
			"output_latency": AudioServer.get_output_latency(), "mix_rate": AudioServer.get_mix_rate()}

func _silence(fade: float) -> void:
	_silenced = true
	_scheduled.clear()
	for k in stems:
		(stems[k] as Stem).set_target(-80.0, fade)
	_whisper_db = -80.0
	_layers_db = -80.0
	for x in _whispers + _landmarks:
		var p: AudioStreamPlayer3D = x["player"]
		p.create_tween().tween_property(p, "volume_db", -80.0, maxf(fade, 0.05))

# ---------------------------------------------------------------------------
# One-shots
# ---------------------------------------------------------------------------

## Per-realm swaps ("weapons become flowers") and "prefix_*" picks one at random.
func _resolve_asset(asset: String) -> String:
	var swap: Dictionary = realm_cfg.get("swap", {})
	if swap.has(asset):
		asset = String(swap[asset])
	if asset.ends_with("*"):
		var pre := asset.trim_suffix("*")
		var opts: Array = manifest.keys().filter(func(k): return String(k).begins_with(pre))
		opts.sort()
		if opts.size() > 0:
			return String(opts[rng.randi_range(0, opts.size() - 1)])
	return asset

func _play(c: Dictionary) -> Node:
	var asset := _resolve_asset(String(c.get("asset", "")))
	var s := stream(asset)
	if s == null:
		return null
	var pitch := 1.0
	var pv = c.get("pitch", 1.0)
	if pv is String:
		if pv == "home":
			pitch = float(realm_cfg.get("home_pitch", 1.0))
		elif pv == "bat":
			pitch = Tuning.f("audio.bat_click_pitch", 1.0)
	else:
		pitch = float(pv)
	var gain: float = float(c.get("gain_db", 0.0))
	var bus := String(c.get("bus", ""))
	if bus == "Stingers":
		_duck_until = _clock + minf(_length(asset), 3.0)
	var at := String(c.get("at", ""))
	var pos = _position(at, c.get("data", {})) if at != "" else null
	if pos != null and _space:
		var p3 := _free3d()
		p3.stream = s
		p3.position = Vector3(pos.x, 1.2, pos.y)
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.volume_db = gain
		p3.pitch_scale = pitch
		p3.bus = bus if bus != "" else "Positional"
		p3.play()
		return p3
	var p := _free2d()
	p.stream = s
	p.volume_db = gain
	p.pitch_scale = pitch
	p.bus = bus if bus != "" else ("SFX" if at != "" else "Music")
	p.play()
	return p

func _position(at: String, data: Dictionary):
	if w == null:
		return null
	match at:
		"pos":
			var v = data.get("pos")
			return v if v is Vector2 else null
		"entity":
			var e := w.entity(int(data.get("id", -1)))
			return e.pos if e else null
		"cell":
			var cv = data.get("cell")
			return w.level.grid.center(cv) if cv is Vector2i else null
	return null

func _free2d() -> AudioStreamPlayer:
	for p in _pool2d:
		if not p.playing:
			return p
	var n := AudioStreamPlayer.new()
	add_child(n)
	if _pool2d.size() < 24:
		_pool2d.append(n)
	else:
		n.finished.connect(n.queue_free)
	return n

func _free3d() -> AudioStreamPlayer3D:
	for p in _pool3d:
		if not p.playing:
			return p
	var n := AudioStreamPlayer3D.new()
	n.unit_size = 3.0
	n.max_distance = 30.0
	n.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	n.attenuation_filter_cutoff_hz = 20500.0
	_space.add_child(n)
	if _pool3d.size() < 16:
		_pool3d.append(n)
	else:
		n.finished.connect(n.queue_free)
	return n

## Bat: echoes from raycasts at the moment of the click (audio.md 2.11):
## delay 2d/343, gain ~ (1/d)^2, panned to the hit point.
func _echoes() -> void:
	if w == null or _space == null:
		return
	var pitch := Tuning.f("audio.bat_click_pitch", 1.0)
	for deg in [-50.0, -20.0, 0.0, 20.0, 50.0]:
		var dir := Vector2.from_angle(w.player.yaw + deg_to_rad(deg))
		var hit := w.level.grid.cast(w.player.pos, dir, 20.0)
		if not hit.get("hit", false):
			continue
		var d: float = maxf(float(hit["dist"]), 0.5)
		var g := clampf(pow(1.5 / d, 2.0), 0.02, 0.6)
		var p := w.player.pos + dir * d
		_scheduled.append({"at": _clock + 2.0 * d / 343.0, "cmd": {"op": "echo", "pos": p, "gain": g, "pitch": pitch}})

# ---------------------------------------------------------------------------
# Positional emitters
# ---------------------------------------------------------------------------

func _emitter(asset: String, pos: Vector2, height: float, unit: float, maxd: float, loop: bool) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(asset) if loop else null
	p.position = Vector3(pos.x, height, pos.y)
	p.unit_size = unit
	p.max_distance = maxd
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	p.bus = "Positional"
	_space.add_child(p)
	return p

func _setup_whispers() -> void:
	_whispers.clear()
	_whisper_cfg = realm_cfg.get("whispers", {})
	if _whisper_cfg.is_empty():
		return
	var g := w.level.grid
	var cells: Array = []
	for m in w.level.markers(String(_whisper_cfg.get("marker", "w"))):
		var wc := _wall_beside(g.cell_of(m))
		if wc != Vector2i(-1, -1):
			cells.append(wc)
	if cells.is_empty():
		var cand: Array = []
		for y in range(g.height):
			for x in range(g.width):
				var c := Vector2i(x, y)
				if g.get_cell(c) == Grid.WALL and _wall_faces_floor(c):
					cand.append(c)
		var n := mini(int(_whisper_cfg.get("auto", 0)), cand.size())
		for i in range(n):
			cells.append(cand.pop_at(rng.randi_range(0, cand.size() - 1)))
	_make_whispers(cells)

func _make_whispers(cells: Array) -> void:
	var g := w.level.grid
	for c in cells:
		var p := _emitter("", g.center(c), float(_whisper_cfg.get("height", 1.3)),
			float(_whisper_cfg.get("unit_size", 1.5)), float(_whisper_cfg.get("max_distance", 11.0)), false)
		p.attenuation_filter_cutoff_hz = float(_whisper_cfg.get("cutoff", 2500.0))
		p.attenuation_filter_db = float(_whisper_cfg.get("filter_db", -22.0))
		_whispers.append({"player": p, "next": _clock + rng.randf_range(0.5, 4.0), "cell": c, "last": -1})

func _wall_faces_floor(c: Vector2i) -> bool:
	var g := w.level.grid
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if g.in_bounds(c + d) and g.get_cell(c + d) == Grid.FLOOR:
			return true
	return false

## The wall cell next to a floor marker (whispers live inside the wall).
func _wall_beside(c: Vector2i) -> Vector2i:
	var g := w.level.grid
	if g.get_cell(c) == Grid.WALL:
		return c
	for r in range(1, 4):
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if g.in_bounds(c + d * r) and g.get_cell(c + d * r) == Grid.WALL:
				return c + d * r
	return Vector2i(-1, -1)

func _setup_landmarks() -> void:
	_landmarks.clear()
	var lcfg: Dictionary = config.get("global", {}).get("landmarks", {})
	var sounds: Dictionary = lcfg.get("sounds", {})
	var lib := Level.library()
	for s in w.level.slots:
		if not s["landmark"]:
			continue
		var chunk: Dictionary = lib.get(String(s["chunk"]), {})
		var snd := String(chunk.get("sound", ""))
		if snd == "":
			continue
		var spec: Dictionary = sounds.get(snd, {})
		var asset := String(spec.get("asset", "lm_" + snd))
		if stream(asset) == null:
			asset = "lm_" + snd.split("_")[0]
		if stream(asset) == null:
			push_warning("audio: no loop for landmark sound '%s', using lm_drone" % snd)
			asset = "lm_drone"
		var centre := Vector2.ZERO
		var count := 0
		for c in s["cells"]:
			if not w.level.grid.blocks(c):
				centre += w.level.grid.center(c)
				count += 1
		if count == 0:
			continue
		var p := _emitter(asset, centre / count, float(lcfg.get("height", 1.2)),
			float(lcfg.get("unit_size", 3.0)), float(lcfg.get("max_distance", 20.0)), true)
		p.volume_db = float(lcfg.get("undiscovered_db", -10.0))
		if p.stream:
			p.play(rng.randf_range(0.0, _length(asset)))
		_landmarks.append({"player": p, "slot": String(s["id"]), "sound": snd,
			"caption": String(spec.get("caption", snd)), "found": false})

func _discover(slot_id: String) -> void:
	var lcfg: Dictionary = config.get("global", {}).get("landmarks", {})
	for l in _landmarks:
		if l["slot"] == slot_id and not l["found"]:
			l["found"] = true
			var p: AudioStreamPlayer3D = l["player"]
			if not _silenced:
				p.create_tween().tween_property(p, "volume_db", 0.0, float(lcfg.get("discover_fade", 2.0)))
			Bus.emit(&"cue", {"name": "landmark_" + String(l["sound"]), "text": String(l["caption"])})

func _maybe_entity_loop(e: Entity) -> void:
	if _ent_loops.has(e.id) or _space == null:
		return
	for spec in config.get("global", {}).get("entities", []):
		var d := {"kind": String(e.kind), "archetype": String(e.archetype)}
		if not MusicMachine._payload_matches(spec.get("match", {}), d, false):
			continue
		if spec.has("body") and String(_body()) != String(spec["body"]):
			continue
		var p := _emitter(String(spec["asset"]), e.pos, 1.0, float(spec.get("unit_size", 2.0)),
			float(spec.get("max_distance", 20.0)), true)
		if p.stream:
			p.play()
		_ent_loops[e.id] = {"player": p, "spec": spec}
		if spec.has("cue") and not _cued_once.has(String(spec["cue"]["name"])):
			_cued_once[String(spec["cue"]["name"])] = true
			Bus.emit(&"cue", {"name": spec["cue"]["name"], "text": spec["cue"]["text"]})
		return

func _setup_layers() -> void:
	_layers.clear()
	var lc: Dictionary = realm_cfg.get("layers", {})
	if lc.is_empty():
		return
	var bus := "%s.layers" % String(w.realm_id)
	var i := _bus(bus, "Music")
	if AudioServer.get_bus_effect_count(i) == 0:
		AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
	for item in lc.get("items", []):
		var p := AudioStreamPlayer.new()
		p.bus = bus
		p.stream = stream(String(item["asset"]))
		add_child(p)
		var gap: Array = item.get("gap", [0.0, 20.0])
		_layers.append({"player": p, "item": item, "next": _clock + rng.randf_range(0.0, float(gap[1]))})

# ---------------------------------------------------------------------------
# Per frame
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	if _fid_t < 1.0:
		_fid_t = minf(1.0, _fid_t + delta / maxf(_fid_dur, 0.001))
		var e := _fid_t * _fid_t * (3.0 - 2.0 * _fid_t)
		var f := {}
		for k in FID_KEYS:
			var a: float = float(_fid_from[k])
			var b: float = float(_fid_to[k])
			# the cutoff moves in octaves, everything else linearly
			f[k] = a * pow(b / a, e) if k == "lowpass_hz" else lerpf(a, b, e)
		_apply_fidelity(f)
	for st in stems.values():
		(st as Stem).step(delta)
	for st in _old.duplicate():
		(st as Stem).step(delta)
		if (st as Stem).gain <= 0.0:
			(st as Stem).player.queue_free()
			_old.erase(st)
	# stingers duck the music by duck_db, release over duck_release
	var target := 1.0 if _clock < _duck_until else 0.0
	_duck = move_toward(_duck, target, delta * (20.0 if target > _duck else 1.0 / Tuning.f("audio.duck_release", 1.5)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), _music_base_db() + Tuning.f("audio.duck_db", -6.0) * _duck)
	for s in _scheduled.duplicate():
		if _clock >= float(s["at"]):
			_scheduled.erase(s)
			var c: Dictionary = s["cmd"]
			if c["op"] == "echo":
				_play_echo(c)
			else:
				_apply(c)
	if machine == null or w == null:
		return
	_sync_music_time()
	for c in machine.update(delta):
		_apply(c)
	_param_gains()
	_update_stillness(delta)
	_update_steps(delta)
	_update_whispers()
	_update_entity_loops()
	_update_pulse()
	_update_layers()

func _physics_process(_dt: float) -> void:
	if _probe_frame >= 0 and Engine.get_physics_frames() == _probe_frame:
		print("[audio] probe: emitting music/cut at physics frame %d (t = %.4f s)" % [_probe_frame, _probe_frame / 60.0])
		Bus.emit(&"music", {"state": "cut"})

func _sync_music_time() -> void:
	for k in stems:
		var st: Stem = stems[k]
		if st.sync != "" and st.player.playing:
			machine.music_time = st.player.get_playback_position()
			return

func _param_gains() -> void:
	for pg in realm_cfg.get("param_gain", []):
		var st: Stem = stems.get(String(pg["stem"]))
		if st == null:
			continue
		var v := clampf(float(params.get(String(pg["param"]), 0.0)), 0.0, 1.0)
		var r: Array = pg["db"]
		st.extra_db = lerpf(float(r[0]), float(r[1]), v)
		st.apply()

func _update_stillness(delta: float) -> void:
	var moving := w.player.vel.length() > Tuning.f("stance.hold_max_speed", 0.6)
	if moving:
		if not _was_moving and _still >= 0.5:
			_internal(&"audio_moving", {})
		_still = 0.0
		_still_reported = 0
	else:
		_still += delta
		if int(_still) > _still_reported:
			_still_reported = int(_still)
			_internal(&"audio_still", {"seconds": float(_still_reported)})
	_was_moving = moving

func _update_steps(delta: float) -> void:
	if _steps == "" or not w.player.alive:
		return
	var sc: Dictionary = config.get("global", {}).get("steps", {})
	var v := w.player.vel.length()
	if v < float(sc.get("min_speed", 0.8)):
		_step_dist = minf(_step_dist, float(sc.get("stride", 1.6)) * 0.5)
		return
	_step_dist += v * delta
	if _step_dist >= float(sc.get("stride", 1.6)):
		_step_dist = 0.0
		var n := rng.randi_range(1, 3)
		if n == _last_step:
			n = n % 3 + 1
		_last_step = n
		var p := _play({"asset": "%s_%d" % [_steps, n], "bus": "SFX", "gain_db": float(sc.get("gain_db", 0.0))})
		if p:
			(p as AudioStreamPlayer).pitch_scale = rng.randf_range(0.94, 1.06)

func _update_whispers() -> void:
	if _whispers.is_empty():
		return
	var assets: Array = _whisper_cfg.get("assets", [])
	var gap: Array = _whisper_cfg.get("gap", [1.0, 6.0])
	var near: float = float(_whisper_cfg.get("near", 2.0))
	for x in _whispers:
		var p: AudioStreamPlayer3D = x["player"]
		var pos := Vector2(p.position.x, p.position.z)
		var d := w.player.pos.distance_to(pos)
		# ear to the wall: the through-wall low-pass opens up close by
		var t := clampf((d - near) / (near * 2.0), 0.0, 1.0)
		p.attenuation_filter_cutoff_hz = lerpf(float(_whisper_cfg.get("cutoff_near", 8000.0)), float(_whisper_cfg.get("cutoff", 2500.0)), t)
		if p.playing or _clock < float(x["next"]) or _whisper_gain() <= -79.0 or assets.is_empty():
			continue
		var i := rng.randi_range(0, assets.size() - 1)
		if i == int(x["last"]):
			i = (i + 1) % assets.size()
		x["last"] = i
		var a := String(assets[i])
		p.stream = stream(a)
		p.volume_db = _whisper_gain()
		if p.stream:
			p.play()
		x["next"] = _clock + _length(a) + rng.randf_range(float(gap[0]), float(gap[1]))
		if d < float(_whisper_cfg.get("max_distance", 11.0)) * 0.6 and _clock - _whisper_cue_at > 8.0:
			_whisper_cue_at = _clock
			var cue: Dictionary = _whisper_cfg.get("cue", {"name": "whisper", "text": "whispering"})
			Bus.emit(&"cue", {"name": cue["name"], "text": "%s, %s" % [cue["text"], _direction(pos)]})

func _direction(p: Vector2) -> String:
	var a := rad_to_deg(w.player.angle_to(p))
	if absf(a) < 35.0:
		return "ahead"
	if absf(a) > 135.0:
		return "behind"
	return "right" if a > 0.0 else "left"

func _update_entity_loops() -> void:
	for id in _ent_loops.keys():
		var e := w.entity(id)
		var l: Dictionary = _ent_loops[id]
		var p: AudioStreamPlayer3D = l["player"]
		if e == null or not e.alive:
			p.queue_free()
			_ent_loops.erase(id)
			continue
		p.position = Vector3(e.pos.x, 1.0, e.pos.y)
		var d := w.player.pos.distance_to(e.pos)
		var spec: Dictionary = l["spec"]
		if spec.has("pitch_by_distance"):
			var r: Array = spec["pitch_by_distance"]
			p.pitch_scale = lerpf(float(r[1]), float(r[3]), clampf((float(r[0]) - d) / (float(r[0]) - float(r[2])), 0.0, 1.0))
		if spec.has("gain_by_distance"):
			var r: Array = spec["gain_by_distance"]
			p.volume_db = lerpf(float(r[1]), float(r[3]), clampf((float(r[0]) - d) / (float(r[0]) - float(r[2])), 0.0, 1.0))

func _update_pulse() -> void:
	var pc: Dictionary = realm_cfg.get("pulse", {})
	if pc.is_empty() or _silenced:
		return
	var fear: float
	if params.has(String(pc.get("param", "fear"))):
		fear = float(params[String(pc.get("param", "fear"))])
	else:
		var r: float = float(pc.get("fear_radius", 12.0))
		var nearest := r
		for e in w.entities:
			if e.alive and e.kind == &"pursuer":
				nearest = minf(nearest, w.player.pos.distance_to(e.pos))
		fear = 1.0 - nearest / r
	var bpm_r: Array = pc.get("bpm", [50.0, 120.0])
	var gain_r: Array = pc.get("gain_db", [-14.0, -4.0])
	var bpm := _pulse_bpm_fixed if _pulse_bpm_fixed > 0.0 else lerpf(float(bpm_r[0]), float(bpm_r[1]), clampf(fear, 0.0, 1.0))
	if _pulse_bpm_fixed <= 0.0 and fear < float(pc.get("min", 0.05)):
		_pulse_next = _clock
		return
	if _clock >= _pulse_next:
		_pulse_next = _clock + 60.0 / bpm
		_play({"asset": String(pc.get("asset", "animals_heart")), "bus": "Music",
			"gain_db": lerpf(float(gain_r[0]), float(gain_r[1]), clampf(fear, 0.0, 1.0))})

func _update_layers() -> void:
	if _layers.is_empty():
		return
	var lc: Dictionary = realm_cfg.get("layers", {})
	# "param" may name several parameters; the strongest one drives decay
	var pnames: Array = lc.get("param", "decay") if lc.get("param", "decay") is Array else [lc.get("param", "decay")]
	var decay := 0.0
	for pn in pnames:
		decay = maxf(decay, clampf(float(params.get(String(pn), 0.0)), 0.0, 1.0))
	var cut: Array = lc.get("cutoff", [12000.0, 1500.0])
	var bi := AudioServer.get_bus_index("%s.layers" % String(w.realm_id))
	if bi >= 0 and AudioServer.get_bus_effect_count(bi) > 0:
		var lpf := AudioServer.get_bus_effect(bi, 0) as AudioEffectLowPassFilter
		lpf.cutoff_hz = float(cut[0]) * pow(float(cut[1]) / float(cut[0]), decay)
	for l in _layers:
		var p: AudioStreamPlayer = l["player"]
		var item: Dictionary = l["item"]
		var dropped := decay >= float(item.get("drop_at", 1.1))
		if p.playing and dropped and not l.get("dropping", false):
			l["dropping"] = true
			var tw := p.create_tween()
			tw.tween_property(p, "volume_db", -80.0, 3.0)
			tw.tween_callback(p.stop)
		if p.playing or dropped or _layers_db <= -79.0 or _clock < float(l["next"]) or p.stream == null:
			continue
		l["dropping"] = false
		var pitches: Array = item.get("pitch", [1.0])
		var cents := float(lc.get("detune_cents", 25.0)) * decay * rng.randf_range(-1.0, 1.0)
		p.pitch_scale = float(pitches[rng.randi_range(0, pitches.size() - 1)]) * pow(2.0, cents / 1200.0)
		p.volume_db = float(item.get("gain_db", 0.0)) + _layers_db
		p.play()
		var gap: Array = item.get("gap", [0.0, 20.0])
		l["next"] = _clock + _length(String(item["asset"])) / p.pitch_scale + rng.randf_range(float(gap[0]), float(gap[1]))

func _play_echo(c: Dictionary) -> void:
	if _space == null:
		return
	var p := _free3d()
	p.stream = stream("bat_echo")
	if p.stream == null:
		return
	var pos: Vector2 = c["pos"]
	p.position = Vector3(pos.x, 1.2, pos.y)
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	p.volume_db = linear_to_db(float(c["gain"]))
	p.pitch_scale = float(c["pitch"])
	p.bus = "SFX"
	p.play()

## Debug lines for the F1 overlay or logs.
func debug_lines() -> Array:
	if machine == null:
		return []
	var out := ["audio: %s / %s  t %.1f  bar %.2f" % [String(machine.realm), machine.state, machine.music_time, machine.bar_seconds]]
	for k in stems:
		var st: Stem = stems[k]
		out.append("  %s %.0f dB" % [k, st.player.volume_db])
	return out
