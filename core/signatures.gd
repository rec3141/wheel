class_name Signatures
extends RefCounted
## Five hand-written habit detectors. Each keeps a few parameters and a
## count; nothing replays raw input. Fed every tick from World.tick_hooks
## (on_tick) and from the bus through Game (on_event).
##
##  panic_spray   yaw offsets and timing of a burst fired with nothing in gaze
##  fire_cadence  (the weapon-cycle tic; there is one gun) shot interval,
##                burst length and how much the interval deviates
##  favourite_lure  lure archetype with the longest total dwell
##  corner_peek   timing of strafe-out / strafe-back pairs
##  favourite_route  most repeated three-chunk sequence
##
## Playback: frames(name) turns a signature back into InputFrames and
## behaviour(name) into parameters, both exaggerated by recorder.exaggerate,
## so a rival, a pursuer or an echo can perform it.

const NAMES := ["panic_spray", "fire_cadence", "favourite_lure", "corner_peek", "favourite_route"]

var data: Dictionary = {}
## live detector state (not saved)
var _burst: Array = []          ## [[t, yaw]] shots of the current burst
var _burst_blind := false       ## nothing was in gaze at the first shot
var _last_shot := -1e9
var _held_since := -1e9
var _strafe_sign := 0
var _strafe_start := 0.0
var _last_strafe: Array = []    ## [sign, start, end] of the last finished strafe
var _route: Array = []
var _w: WeakRef = null

func _init() -> void:
	clear()

func clear() -> void:
	data = {
		"panic_spray": {"count": 0, "offsets": [], "times": [], "shots": 0.0, "sweep": 0.0},
		"fire_cadence": {"count": 0, "interval": 0.0, "length": 0.0, "deviation": 0.0},
		"favourite_lure": {"count": 0, "dwell": {}, "archetype": ""},
		"corner_peek": {"count": 0, "out": 0.0, "pause": 0.0, "back": 0.0, "side": 0.0},
		"favourite_route": {"count": 0, "routes": {}, "route": []},
	}
	_reset_live()

func _reset_live() -> void:
	_burst.clear()
	_last_shot = -1e9
	_held_since = -1e9
	_strafe_sign = 0
	_last_strafe.clear()
	_route.clear()

func has(name: String) -> bool:
	return int(data.get(name, {}).get("count", 0)) > 0

func count(name: String) -> int:
	return int(data.get(name, {}).get("count", 0))

# --- feeding -------------------------------------------------------------

func on_tick(w: World, inp: InputFrame) -> void:
	var cur: World = _w.get_ref() if _w != null else null
	if cur != w:
		_w = weakref(w)
		_reset_live()
	var now := w.time
	_fire(w, inp, now)
	_peek(w, inp, now)
	_dwell(w)

func on_event(name: StringName, d: Dictionary) -> void:
	match name:
		&"life_started":
			_reset_live()
		&"entered_chunk":
			_route.append(String(d.get("chunk", "")))
			var n := Tuning.i("signatures.route_len", 3)
			if _route.size() >= n:
				var seq := "|".join(_route.slice(_route.size() - n))
				var fr: Dictionary = data["favourite_route"]
				var routes: Dictionary = fr["routes"]
				routes[seq] = int(routes.get(seq, 0)) + 1
				_trim(routes, Tuning.i("signatures.route_keep", 40))
				var best := ""
				for k in routes:
					if best == "" or int(routes[k]) > int(routes[best]):
						best = k
				fr["route"] = Array(best.split("|"))
				fr["count"] = int(routes[best])

static func _trim(dict: Dictionary, keep: int) -> void:
	while dict.size() > keep:
		var low = null
		for k in dict:
			if low == null or int(dict[k]) < int(dict[low]):
				low = k
		dict.erase(low)

func _nothing_in_gaze(w: World) -> bool:
	for id in w.perception.info:
		if w.perception.info[id]["in_gaze"]:
			return false
	return true

func _fire(w: World, inp: InputFrame, now: float) -> void:
	var shot := inp.action_pressed
	var auto := Tuning.f("signatures.auto_fire_interval", 0.12)
	if inp.action and not inp.action_pressed:
		if now - _last_shot >= auto - 1e-6 and now - _held_since >= auto - 1e-6:
			shot = true
	if inp.action_pressed:
		_held_since = now
	if shot:
		if _burst.size() > 0 and now - _last_shot > Tuning.f("signatures.burst_gap", 0.4):
			_end_burst()
		if _burst.is_empty():
			_burst_blind = _nothing_in_gaze(w)
		_burst.append([now, w.player.yaw])
		_last_shot = now
	elif _burst.size() > 0 and now - _last_shot > Tuning.f("signatures.burst_gap", 0.4):
		_end_burst()

func _end_burst() -> void:
	var b := _burst.duplicate()
	_burst.clear()
	if b.size() < 2:
		return
	# fire cadence: every burst
	var iv := []
	for i in range(1, b.size()):
		iv.append(b[i][0] - b[i - 1][0])
	var mean := 0.0
	for x in iv:
		mean += x
	mean /= iv.size()
	var dev := 0.0
	for x in iv:
		dev += (x - mean) * (x - mean)
	dev = sqrt(dev / iv.size())
	var fc: Dictionary = data["fire_cadence"]
	var a := _blend(int(fc["count"]))
	fc["interval"] = lerpf(float(fc["interval"]), mean, a)
	fc["length"] = lerpf(float(fc["length"]), float(b.size()), a)
	fc["deviation"] = lerpf(float(fc["deviation"]), dev, a)
	fc["count"] = int(fc["count"]) + 1
	# panic spray: blind bursts only
	if not _burst_blind or b.size() < Tuning.i("signatures.spray_min_shots", 3):
		return
	var ps: Dictionary = data["panic_spray"]
	var offs := []
	var times := []
	var lo := 0.0
	var hi := 0.0
	for s in b:
		var o := wrapf(float(s[1]) - float(b[0][1]), -PI, PI)
		offs.append(snappedf(o, 0.0001))
		times.append(snappedf(float(s[0]) - float(b[0][0]), 0.0001))
		lo = minf(lo, o)
		hi = maxf(hi, o)
	var a2 := _blend(int(ps["count"]))
	ps["offsets"] = offs        # the latest burst is the template
	ps["times"] = times
	ps["shots"] = lerpf(float(ps["shots"]), float(b.size()), a2)
	ps["sweep"] = lerpf(float(ps["sweep"]), hi - lo, a2)
	ps["count"] = int(ps["count"]) + 1

## Running-mean weight: early samples count fully, later ones settle.
static func _blend(n: int) -> float:
	return maxf(1.0 / float(n + 1), Tuning.f("signatures.blend_floor", 0.2))

func _peek(w: World, inp: InputFrame, now: float) -> void:
	var th := Tuning.f("signatures.strafe_threshold", 0.5)
	var s := 0
	if absf(inp.move.x) >= th and absf(inp.move.x) > absf(inp.move.y):
		s = 1 if inp.move.x > 0.0 else -1
	if s == _strafe_sign:
		return
	if _strafe_sign != 0:
		var seg := [_strafe_sign, _strafe_start, now]
		if _last_strafe.size() > 0 and int(_last_strafe[0]) == -_strafe_sign:
			var out_d: float = _last_strafe[2] - _last_strafe[1]
			var pause: float = _strafe_start - _last_strafe[2]
			var back_d: float = now - _strafe_start
			var mx := Tuning.f("signatures.peek_max_segment", 1.2)
			if out_d <= mx and back_d <= mx and pause <= Tuning.f("signatures.peek_max_pause", 1.0):
				var cp: Dictionary = data["corner_peek"]
				var a := _blend(int(cp["count"]))
				cp["out"] = lerpf(float(cp["out"]), out_d, a)
				cp["pause"] = lerpf(float(cp["pause"]), pause, a)
				cp["back"] = lerpf(float(cp["back"]), back_d, a)
				cp["side"] = lerpf(float(cp["side"]), float(_last_strafe[0]), a)
				cp["count"] = int(cp["count"]) + 1
				seg = []   # a pair consumes both segments
		_last_strafe = seg
	_strafe_sign = s
	_strafe_start = now

func _dwell(w: World) -> void:
	var fl: Dictionary = data["favourite_lure"]
	var dw: Dictionary = fl["dwell"]
	for e in w.entities:
		if not e.alive or e.kind != &"lure":
			continue
		var pi: Dictionary = w.perception.info.get(e.id, {})
		if not pi.get("in_gaze", false):
			continue
		var k := String(e.archetype)
		if float(pi.get("dwell", 0.0)) <= w.dt + 1e-6:
			fl["count"] = int(fl["count"]) + 1     # a new dwell episode
		dw[k] = float(dw.get(k, 0.0)) + w.dt
		if fl["archetype"] == "" or dw[k] > float(dw.get(fl["archetype"], 0.0)):
			fl["archetype"] = k

# --- playback ------------------------------------------------------------

static func exaggeration() -> float:
	return Tuning.f("recorder.exaggerate", 1.25)

## Behaviour parameters, exaggerated. Empty dictionary if never observed and
## no default makes sense.
func behaviour(name: String) -> Dictionary:
	var e := exaggeration()
	var d: Dictionary = data.get(name, {})
	match name:
		"panic_spray":
			var offs: Array = d.get("offsets", [])
			var times: Array = d.get("times", [])
			if offs.is_empty():
				offs = Tuning.v("signatures.default_spray_offsets", [0.0, 0.08, -0.05, 0.14, -0.1])
				times = []
				for i in range(offs.size()):
					times.append(i * Tuning.f("signatures.auto_fire_interval", 0.12))
			var o2 := []
			for o in offs:
				o2.append(float(o) * e)
			return {"offsets": o2, "times": times.duplicate(), "observed": has(name)}
		"fire_cadence":
			var iv := float(d.get("interval", 0.0))
			if iv <= 0.0:
				iv = Tuning.f("signatures.auto_fire_interval", 0.12)
			var ln := maxf(1.0, float(d.get("length", 0.0)))
			# faster and longer: the habit, louder
			return {"interval": iv / e, "length": maxi(1, roundi(ln * e)),
				"deviation": float(d.get("deviation", 0.0)) * e, "observed": has(name)}
		"favourite_lure":
			return {"archetype": d.get("archetype", ""), "dwell": d.get("dwell", {}).duplicate(), "observed": has(name)}
		"corner_peek":
			return {"out": float(d.get("out", 0.0)) * e, "pause": float(d.get("pause", 0.0)),
				"back": float(d.get("back", 0.0)) * e, "side": signf(float(d.get("side", 1.0))) if float(d.get("side", 0.0)) != 0.0 else 1.0,
				"observed": has(name)}
		"favourite_route":
			return {"route": d.get("route", []).duplicate(), "observed": has(name)}
	return {}

## A signature as InputFrames at `hz` (default the sim rate), exaggerated.
## panic_spray: look deltas that sweep through the offsets, firing on each.
## corner_peek: strafe out, pause, strafe back.
## fire_cadence: one burst at the habitual cadence, no look.
func frames(name: String, hz := 60.0) -> Array:
	var out: Array = []
	var dt := 1.0 / hz
	match name:
		"panic_spray":
			var b := behaviour(name)
			var offs: Array = b["offsets"]
			var times: Array = b["times"]
			if offs.is_empty():
				return out
			var total := float(times[times.size() - 1]) + dt
			var n := maxi(1, ceili(total / dt))
			var yaw := 0.0
			var k := 0
			for i in range(n):
				var t := i * dt
				var f := InputFrame.new()
				# advance to the latest shot at or before t
				var fire := false
				while k < times.size() and float(times[k]) <= t + dt * 0.5:
					fire = true
					var target := float(offs[k])
					f.look += target - yaw
					yaw = target
					k += 1
				f.action = fire
				f.action_pressed = fire
				out.append(f)
		"corner_peek":
			var b := behaviour(name)
			if float(b["out"]) <= 0.0:
				return out
			var side: float = b["side"]
			for i in range(maxi(1, roundi(float(b["out"]) * hz))):
				out.append(InputFrame.make(Vector2(side, 0)))
			for i in range(roundi(float(b["pause"]) * hz)):
				out.append(InputFrame.new())
			for i in range(maxi(1, roundi(float(b["back"]) * hz))):
				out.append(InputFrame.make(Vector2(-side, 0)))
		"fire_cadence":
			var b := behaviour(name)
			var step := maxi(1, roundi(float(b["interval"]) * hz))
			for s in range(int(b["length"])):
				for i in range(step):
					var f := InputFrame.new()
					f.action = i == 0
					f.action_pressed = i == 0
					out.append(f)
	return out

func to_dict() -> Dictionary:
	return data.duplicate(true)

func from_dict(d: Dictionary) -> void:
	clear()
	for k in d:
		if data.has(k) and d[k] is Dictionary:
			data[k].merge(d[k], true)

func debug_lines() -> Array:
	var parts := []
	for n in NAMES:
		parts.append("%s %d" % [n, count(n)])
	return ["signatures: " + "  ".join(parts)]
