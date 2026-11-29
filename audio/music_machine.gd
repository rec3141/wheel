class_name MusicMachine
extends RefCounted
## The music state machine for one realm, driven by data/audio.json. Pure
## logic: it never touches nodes or the AudioServer. It turns Bus events into
## commands (Dictionaries) that the AudioDirector applies at once:
##   {op: "state", state, gains {stem: dB}, fade, fades {stem: s}, layers?, whispers?, pulse_bpm?}
##   {op: "play", asset, bus?, gain_db?, delay?, pitch?, at?, data}
##   {op: "cue", name, text}
##   {op: "param", name, value}
##   {op: "silence", fade}
##   {op: "echoes", data}
## handle() returns its commands synchronously, so a transition without
## quantize (the Hell riff cut) is applied on the same frame the event
## arrives. Quantized transitions ("bar") and "after" timers come out of
## update(dt), which the director calls every frame.

const SILENT_DB := -80.0

var realm: StringName
var cfg: Dictionary = {}
var rules: Array = []
var state := ""
var state_time := 0.0
var params: Dictionary = {}
## Seconds into the current sync group's loop; the director keeps this in
## step with the playing stems so "bar" quantization lands on the beat.
var music_time := 0.0
var bar_seconds := 0.0
var _pending: Array = []          ## [{wait, to, fade, data}]
var _fired: Dictionary = {}       ## rule index -> true, for "once"

func _init(realm_id: StringName, realm_cfg: Dictionary, global_cfg: Dictionary = {}) -> void:
	realm = realm_id
	cfg = realm_cfg
	rules = []
	for r in cfg.get("rules", []):
		rules.append(r)
	for r in global_cfg.get("rules", []):
		rules.append(r)

## Build a machine for `realm_id` from the parsed audio.json (follows "use"
## aliases, falls back to "default" for realms with no entry).
static func from_config(all: Dictionary, realm_id: StringName) -> MusicMachine:
	var realms: Dictionary = all.get("realms", {})
	var key := String(realm_id)
	var c: Dictionary = realms.get(key, realms.get("default", {}))
	var hops := 0
	while c.has("use") and hops < 4:
		# an alias takes everything from its base and overrides what it lists
		var base: Dictionary = realms.get(String(c["use"]), {}).duplicate()
		for k in c.keys():
			if k != "use":
				base[k] = c[k]
		c = base
		hops += 1
	return MusicMachine.new(realm_id, c, all.get("global", {}))

func has_state(s: String) -> bool:
	return cfg.get("states", {}).has(s)

func start() -> Array:
	var s := String(cfg.get("start", ""))
	if s == "" or not has_state(s):
		return []
	var fade: float = float(cfg.get("states", {})[s].get("fade", 1.0))
	return enter(s, fade, {})

## Feed one Bus event. Unknown events, or events no rule matches, return [].
func handle(name: StringName, data: Dictionary) -> Array:
	var out: Array = []
	var sname := String(name)
	# Generic driver: Bus "music" {state} / {param, value}.
	if sname == "music":
		if data.has("param") and data.has("value"):
			params[String(data["param"])] = float(data["value"])
			out.append({"op": "param", "name": String(data["param"]), "value": float(data["value"])})
		if data.has("state") and has_state(String(data["state"])):
			var r := String(data.get("realm", ""))
			if r == "" or r == String(realm):
				var to := String(data["state"])
				var cmds := enter(to, float(data.get("fade", -1.0)), data)
				if cmds.is_empty() and data.has("volume"):
					cmds = [_state_cmd(to, float(data.get("fade", -1.0)))]
				if data.has("volume") and not cmds.is_empty():
					# {state, volume} scales the state: volume 0.6 is -4.4 dB, 0 is silence
					var v := float(data["volume"])
					for k in cmds[0]["gains"]:
						cmds[0]["gains"][k] = float(cmds[0]["gains"][k]) + (linear_to_db(v) if v > 0.0 else -80.0)
				out.append_array(cmds)
				return out
	for i in range(rules.size()):
		var rule: Dictionary = rules[i]
		if not _on_matches(rule.get("on", ""), sname):
			continue
		if rule.get("once", false) and _fired.has(i):
			continue
		if not _payload_matches(rule.get("match", {}), data, false):
			continue
		if rule.has("match_not") and _payload_matches(rule["match_not"], data, true):
			continue
		if rule.has("from") and not (rule["from"] as Array).has(state):
			continue
		_fired[i] = true
		out.append_array(_apply_rule(rule, data))
	return out

func _apply_rule(rule: Dictionary, data: Dictionary) -> Array:
	var out: Array = []
	if rule.has("param"):
		var p: Dictionary = rule["param"]
		var v: float = float(data.get(String(p.get("field", "value")), p.get("value", 0.0)))
		if p.has("map"):
			# [in0, out0, in1, out1]: linear map, clamped to the out range
			var m: Array = p["map"]
			var u := clampf(inverse_lerp(float(m[0]), float(m[2]), v), 0.0, 1.0)
			v = lerpf(float(m[1]), float(m[3]), u)
		params[String(p["name"])] = v
		out.append({"op": "param", "name": String(p["name"]), "value": v})
	var op := String(rule.get("op", ""))
	if op == "silence":
		out.append({"op": "silence", "fade": float(rule.get("fade", 0.2))})
	elif op == "echoes":
		out.append({"op": "echoes", "data": data})
	for p in rule.get("play", []):
		out.append(_play_cmd(p, data))
	if rule.has("cue"):
		out.append(_cue_cmd(rule["cue"], data))
	if rule.has("to"):
		var to := fill(String(rule["to"]), data)
		if has_state(to):
			var fade: float = float(rule.get("fade", -1.0))
			if String(rule.get("quantize", "")) == "bar" and bar_seconds > 0.0 and to != state:
				_queue(to, fade, data)
			else:
				out.append_array(enter(to, fade, data))
	return out

func _queue(to: String, fade: float, data: Dictionary) -> void:
	var wait := bar_seconds - fmod(music_time, bar_seconds)
	if wait >= bar_seconds - 0.001:
		wait = 0.0
	for p in _pending:
		if p["to"] == to:
			return
	_pending.append({"wait": wait, "to": to, "fade": fade, "data": data})

## Enter a state now. Re-entering the current state only restarts its
## "after" timer (a fresh threat keeps the threat music going).
func enter(to: String, fade := -1.0, data: Dictionary = {}) -> Array:
	if not has_state(to):
		return []
	_pending = _pending.filter(func(p): return p["to"] != to)
	if to == state:
		state_time = 0.0
		return []
	state = to
	state_time = 0.0
	var s: Dictionary = cfg["states"][to]
	var out: Array = [_state_cmd(to, fade)]
	for p in s.get("enter", []):
		out.append(_play_cmd(p, data))
	if s.has("cue"):
		out.append(_cue_cmd(s["cue"], data))
	return out

func _state_cmd(to: String, fade: float) -> Dictionary:
	var s: Dictionary = cfg["states"][to]
	var f: float = fade if fade >= 0.0 else float(s.get("fade", 1.0))
	var cmd := {"op": "state", "state": to, "gains": {}, "fade": f, "fades": s.get("fades", {}).duplicate()}
	var stems: Dictionary = cfg.get("stems", {})
	for k in stems.keys():
		cmd["gains"][k] = float(s.get("stems", {}).get(k, SILENT_DB))
	for k in ["layers", "whispers", "pulse_bpm"]:
		if s.has(k):
			cmd[k] = float(s[k])
	return cmd

func update(dt: float) -> Array:
	var out: Array = []
	state_time += dt
	music_time += dt
	var due: Array = []
	for p in _pending:
		p["wait"] = float(p["wait"]) - dt
		if p["wait"] <= 0.0:
			due.append(p)
	for p in due:
		_pending.erase(p)
		out.append_array(enter(p["to"], p["fade"], p["data"]))
	if state != "":
		var s: Dictionary = cfg["states"][state]
		if s.has("after"):
			var a: Array = s["after"]
			if state_time >= float(a[0]):
				out.append_array(enter(String(a[1]), -1.0, {}))
	return out

func pending_states() -> Array:
	return _pending.map(func(p): return p["to"])

func _play_cmd(p: Dictionary, data: Dictionary) -> Dictionary:
	var c := p.duplicate()
	c["op"] = "play"
	c["asset"] = fill(String(p.get("asset", "")), data)
	c["data"] = data
	return c

func _cue_cmd(cue: Dictionary, data: Dictionary) -> Dictionary:
	return {"op": "cue", "name": fill(String(cue.get("name", "")), data), "text": fill(String(cue.get("text", "")), data)}

## "{field}" -> payload value.
static func fill(s: String, data: Dictionary) -> String:
	if not s.contains("{"):
		return s
	for k in data.keys():
		s = s.replace("{" + String(k) + "}", str(data[k]))
	return s

static func _on_matches(on, name: String) -> bool:
	if on is Array:
		for o in on:
			if String(o) == name:
				return true
		return false
	return String(on) == name

## all fields must match (any=false), or any field matches (any=true, for match_not).
static func _payload_matches(m: Dictionary, data: Dictionary, any: bool) -> bool:
	if m.is_empty():
		return not any
	for k in m.keys():
		var ok := data.has(k) and _value_matches(m[k], data[k])
		if any and ok:
			return true
		if not any and not ok:
			return false
	return not any

static func _value_matches(want, got) -> bool:
	if want is Array:
		for w in want:
			if _value_matches(w, got):
				return true
		return false
	if want is bool or got is bool:
		return bool(want) == bool(got)
	if (want is float or want is int) and (got is float or got is int):
		return is_equal_approx(float(want), float(got))
	return String(want) == String(got)
