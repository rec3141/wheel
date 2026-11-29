extends T
## Audio: the music state machine (pure), the director's same-frame cut,
## and data/audio.json against the built assets. Runs headless (dummy driver).

func _cfg() -> Dictionary:
	return JsonUtil.load_dict("res://data/audio.json")

func _manifest() -> Dictionary:
	return JsonUtil.load_dict("res://assets/audio/manifest.json").get("assets", {})

func _state_cmd(cmds: Array) -> Dictionary:
	for c in cmds:
		if c["op"] == "state":
			return c
	return {}

func test_riff_cut_switches_state_immediately() -> void:
	var m := MusicMachine.from_config(_cfg(), &"hell")
	m.bar_seconds = 1.43
	m.music_time = 0.3            # mid-bar: a cut must not wait for the bar line
	m.start()
	eq(m.state, "riff", "hell starts with the riff")
	var cmds := m.handle(&"music", {"cue": "riff_falter", "realm": "hell"})
	eq(m.state, "falter", "first Hold: state changes inside handle()")
	var c := _state_cmd(cmds)
	check(not c.is_empty(), "a state command comes back synchronously")
	check(float(c["gains"]["chug"]) <= -10.0, "only the thin chug layer is left, low")
	for stem in ["riff", "drums"]:
		check(float(c["gains"][stem]) <= -79.0, "%s is silenced" % stem)
		check(float(c["fades"].get(stem, c["fade"])) <= 0.025, "%s fade is 25 ms or less" % stem)
	eq(m.pending_states().size(), 0, "nothing is queued for the next bar")
	cmds = m.handle(&"music", {"cue": "riff_cut", "realm": "hell"})
	eq(m.state, "cut", "the full cut")
	var plays := cmds.filter(func(x): return x["op"] == "play")
	check(plays.size() == 1 and plays[0]["asset"] == "hell_drilbu", "the drilbu rings after the cut")
	check(float(plays[0].get("delay", 0.0)) <= 0.2, "drilbu 150 ms after the cut")

func test_unknown_events_ignored() -> void:
	var m := MusicMachine.from_config(_cfg(), &"hell")
	m.start()
	eq(m.handle(&"no_such_event", {"x": 1}).size(), 0, "unknown event gives no commands")
	eq(m.handle(&"music", {"cue": "not_a_cue"}).size(), 0, "unknown music cue gives no commands")
	eq(m.handle(&"music", {"state": "not_a_state"}).size(), 0, "unknown music state gives no commands")
	eq(m.state, "riff", "state unchanged")
	var d := MusicMachine.from_config(_cfg(), &"no_such_realm")
	eq(d.start().size(), 1, "unknown realm falls back to the default config")
	eq(d.handle(&"stance", {"stance": "hold"}).size(), 0, "default realm ignores stances")

func test_bar_quantize_and_after_timer() -> void:
	var m := MusicMachine.from_config(_cfg(), &"asuras")
	m.bar_seconds = 1.875
	m.music_time = 1.0
	m.start()
	var cmds := m.handle(&"music", {"cue": "asura_skirmish"})
	eq(m.state, "explore", "battle waits for the bar line")
	check(_state_cmd(cmds).is_empty(), "no state command yet")
	check(m.pending_states().has("battle"), "battle queued")
	var got := m.update(0.5)
	eq(m.state, "explore", "still before the bar line")
	got = m.update(0.4)
	eq(m.state, "battle", "battle on the bar line")
	check(not _state_cmd(got).is_empty(), "update returns the state command")
	m.handle(&"surrender", {"id": 3})
	eq(m.state, "surrender", "the surrender drop is immediate")
	var h := MusicMachine.from_config(_cfg(), &"hell")
	h.start()
	h.handle(&"music", {"cue": "riff_cut"})
	h.update(9.9)
	eq(h.state, "cut", "cut holds for 10 s")
	h.update(0.2)
	eq(h.state, "after", "then the after-state")

func test_rules_from_templates_params() -> void:
	var g := MusicMachine.from_config(_cfg(), &"ghosts")
	g.start()
	g.handle(&"side_passage_opened", {})
	eq(g.state, "reveal", "offering reveal")
	g.handle(&"stance", {"stance": "pursue", "kind": "lure"})
	eq(g.state, "reveal", "'from' keeps reveal from falling back to threat")
	var b := MusicMachine.from_config(_cfg(), &"bardo")
	b.start()
	var cmds := b.handle(&"routed", {"realm": "gods", "why": "x"})
	var plays := cmds.filter(func(x): return x["op"] == "play")
	check(plays.size() == 1 and plays[0]["asset"] == "bardo_tone_gods", "{realm} is filled from the payload")
	var gods := MusicMachine.from_config(_cfg(), &"gods")
	gods.start()
	gods.handle(&"light", {"value": 0.25})
	check(is_equal_approx(float(gods.params["decay"]), 1.0), "light 0.25 is full decay")
	gods.handle(&"light", {"value": 1.0})
	check(is_equal_approx(float(gods.params["decay"]), 0.0), "light 1.0 is no decay")
	var s := MusicMachine.from_config(_cfg(), &"sandbox")
	check(s.cfg.get("stems", {}).has("riff"), "sandbox uses hell's stems")
	s.start()
	s.handle(&"stance", {"stance": "hold", "kind": "pursuer", "prev": "ignore"})
	eq(s.state, "falter", "sandbox overrides the rules: a Hold cuts the riff")

func test_music_volume_scales_state() -> void:
	var b := MusicMachine.from_config(_cfg(), &"bardo")
	b.start()
	var c := _state_cmd(b.handle(&"music", {"state": "bardo_fade", "volume": 0.0}))
	eq(b.state, "bardo_fade", "named state")
	c = _state_cmd(b.handle(&"music", {"state": "bardo", "volume": 0.5}))
	check(absf(float(c["gains"]["chord"]) - linear_to_db(0.5)) < 0.01, "volume 0.5 is -6 dB on the state's gains")

func test_director_cuts_on_the_same_frame() -> void:
	var w := world(&"hell", 3)
	var d := AudioDirector.new()
	runner.add_child(d)
	d.begin_life(w)
	d._process(1.0)                     # let the start fades finish
	var riff: AudioDirector.Stem = d.stems["riff"]
	check(riff.player.volume_db > -10.0, "the riff is playing (%.1f dB)" % riff.player.volume_db)
	Bus.emit(&"music", {"cue": "riff_falter", "realm": "hell"})
	check(riff.player.volume_db <= -79.0, "riff volume is down before emit() returns (%.1f dB)" % riff.player.volume_db)
	check((d.stems["drums"] as AudioDirector.Stem).player.volume_db <= -79.0, "drums cut with it")
	check((d.stems["chug"] as AudioDirector.Stem).target < 0.3, "the thin layer heads for -12 dB")
	eq(String(d.last_cut.get("state", "")), "falter", "the cut is logged for latency measurement")
	check(int(d.last_cut.get("handled_usec", 0)) - int(d.last_cut.get("event_usec", 0)) < 20000, "handled within 20 ms of wall time")
	Bus.emit(&"totally_unknown", {})
	eq(d.machine.state, "falter", "unknown events change nothing")
	d.free()
	w.teardown()

func test_director_whispers_and_landmarks() -> void:
	var w := world(&"ghosts", 5)
	var d := AudioDirector.new()
	runner.add_child(d)
	d.begin_life(w)
	check(d._whispers.size() > 0, "whisper emitters placed")
	for x in d._whispers:
		eq(w.level.grid.get_cell(x["cell"]), Grid.WALL, "whisper emitter sits in a wall cell")
	var lm := 0
	for s in w.level.slots:
		if s["landmark"] and String(Level.library().get(String(s["chunk"]), {}).get("sound", "")) != "":
			lm += 1
	eq(d._landmarks.size(), lm, "one loop per landmark with a sound")
	d.free()
	w.teardown()

func test_options_reduced_intensity() -> void:
	var d := AudioDirector.new()
	runner.add_child(d)
	Tuning.set_override("audio.reduced_intensity", true)
	Tuning.set_override("audio.mono", true)
	d.apply_options()
	var sfx := AudioServer.get_bus_index("SFX")
	check(AudioServer.is_bus_effect_enabled(sfx, 1), "SFX limiter on with reduced intensity")
	check(AudioServer.is_bus_effect_enabled(0, 0), "mono downmix on")
	check(d._music_base_db() < -1.0, "music lowered")
	Tuning.clear_overrides()
	d.apply_options()
	check(not AudioServer.is_bus_effect_enabled(sfx, 1), "limiter off again")
	d.free()

## Every asset data/audio.json names exists in the build, and every landmark
## "sound" in the chunk files has a loop.
func test_config_assets_exist() -> void:
	var cfg := _cfg()
	var man := _manifest()
	check(man.size() > 50, "manifest present (run tools/audio/build_all.py)")
	var names: Array = []
	var g: Dictionary = cfg["global"]
	for r in g["rules"]:
		for p in r.get("play", []):
			names.append(p["asset"])
	for k in g["sfx_names"]:
		names.append(g["sfx_names"][k]["asset"])
	for k in g["cue_sounds"]:
		names.append(g["cue_sounds"][k]["asset"])
	for k in g["landmarks"]["sounds"]:
		names.append(g["landmarks"]["sounds"][k]["asset"])
	for e in g["entities"]:
		names.append(e["asset"])
	for realm in cfg["realms"]:
		var rc: Dictionary = cfg["realms"][realm]
		for k in rc.get("stems", {}):
			names.append(rc["stems"][k]["asset"])
		for s in rc.get("states", {}).values():
			for p in s.get("enter", []):
				names.append(p["asset"])
		for r in rc.get("rules", []):
			for p in r.get("play", []):
				names.append(p["asset"])
		for it in rc.get("layers", {}).get("items", []):
			names.append(it["asset"])
		if rc.has("whispers"):
			names.append_array(rc["whispers"]["assets"])
		if rc.has("steps") and String(rc["steps"]) != "":
			for i in [1, 2, 3]:
				names.append("%s_%d" % [rc["steps"], i])
	for n in names:
		var s := String(n)
		if s == "" or s.ends_with("*"):
			continue
		if s.contains("{realm}"):
			for r in ["hell", "ghosts", "animals", "asuras", "gods", "humans"]:
				check(man.has(s.replace("{realm}", r)), "asset %s" % s.replace("{realm}", r))
			continue
		check(man.has(s), "asset %s is built" % s)
	for id in Level.library():
		var snd := String(Level.library()[id].get("sound", ""))
		if snd != "":
			check(g["landmarks"]["sounds"].has(snd), "chunk %s sound '%s' has a loop in audio.json" % [id, snd])

# --- the fidelity ladder --------------------------------------------------

const LADDER := ["hell", "ghosts", "animals", "bardo", "asuras", "humans", "gods", "finale"]

func test_every_realm_has_a_rung() -> void:
	var cfg := _cfg()
	var dir := DirAccess.open("res://data/realms")
	for fn in dir.get_files():
		if String(fn).ends_with(".json"):
			var id := String(fn).get_basename()
			check(MusicMachine.from_config(cfg, StringName(id)).cfg.has("fidelity"), "realm %s has a fidelity entry" % id)

func test_ladder_is_monotonic() -> void:
	var cfg := _cfg()
	var prev: Dictionary = {}
	for r in LADDER:
		var f: Dictionary = cfg["realms"][r]["fidelity"]
		if not prev.is_empty():
			check(float(f["crush"]) <= float(prev["crush"]), "%s crushes no more than the rung below" % r)
			check(float(f["lowpass_hz"]) >= float(prev["lowpass_hz"]), "%s's low-pass opens" % r)
			check(float(f["width"]) >= float(prev["width"]), "%s is no narrower" % r)
		prev = f
	var hell: Dictionary = cfg["realms"]["hell"]["fidelity"]
	var gods: Dictionary = cfg["realms"]["gods"]["fidelity"]
	for pair in [["ghosts", "animals"], ["asuras", "humans"]]:
		eq(cfg["realms"][pair[0]]["fidelity"], cfg["realms"][pair[1]]["fidelity"], "%s and %s share a tier" % pair)
	check(float(hell["crush"]) > 0.5 and float(gods["crush"]) == 0.0, "hell crushed, gods clean")
	check(float(hell["lowpass_hz"]) <= 4000.0 and float(gods["lowpass_hz"]) >= 18000.0, "hell band-limited, gods full band")
	check(float(hell["width"]) == 0.0 and float(gods["width"]) > 1.0, "hell mono, gods wide")
	check(float(gods["reverb"]) > float(hell["reverb"]), "gods have the tail")

func test_ladder_crossfades_and_cut_stays_instant() -> void:
	var d := AudioDirector.new()
	runner.add_child(d)
	var g := world(&"gods", 2)
	d.begin_life(g)
	eq(float(d.fidelity["width"]), 1.6, "first life starts on its rung")
	var wi := AudioServer.get_bus_index("World")
	check(wi >= 0, "World bus exists")
	eq(AudioServer.get_bus_send(AudioServer.get_bus_index("Music")), &"World", "music runs through the ladder")
	eq(AudioServer.get_bus_send(AudioServer.get_bus_index("UI")), &"Master", "UI bypasses it")
	g.teardown()
	var h := world(&"hell", 3)
	d.begin_life(h)
	d._process(2.0)
	var mid: float = float(d.fidelity["crush"])
	check(mid > 0.0 and mid < 0.72, "half way across the rebirth the crush is in between (%.2f)" % mid)
	d._process(3.0)
	check(absf(float(d.fidelity["crush"]) - 0.72) < 0.001, "then hell's rung")
	check(AudioServer.is_bus_effect_enabled(wi, 0), "bit crush on in hell")
	check(not AudioServer.is_bus_effect_enabled(wi, 3), "no reverb tail in hell, so the cut is dry")
	var riff: AudioDirector.Stem = d.stems["riff"]
	check(riff.player.volume_db > -10.0, "riff playing")
	Bus.emit(&"music", {"cue": "riff_falter", "realm": "hell"})
	check(riff.player.volume_db <= -79.0, "the cut is still on the same frame on the crushed rung")
	d.free()
	h.teardown()
