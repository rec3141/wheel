class_name StanceClassifier
extends RefCounted
## The Gap, measured. For every salient entity, label what the player is
## doing toward it, judged over a sliding window. Emits "stance" events on
## change. Realms ask current(), held_for() and majority() when resolving
## blows; the karma vector, recorder and directors listen to the events.
##
## Forgiving by default: Retreat and Charge must persist for `debounce`
## before they register, and majority() breaks ties in the player's favour.

const ATTACK := &"attack"
const CHARGE := &"charge"
const RETREAT := &"retreat"
const PURSUE := &"pursue"
const HOLD := &"hold"
const IGNORE := &"ignore"
const TEND := &"tend"
const ABSENT := &"absent"
const ALL := [ATTACK, CHARGE, RETREAT, PURSUE, HOLD, IGNORE, TEND, ABSENT]
## Lower index = kinder reading. Used to break majority ties.
const KINDNESS := [TEND, HOLD, ABSENT, IGNORE, PURSUE, RETREAT, CHARGE, ATTACK]

var last_input_time := 0.0
var _rec: Dictionary = {}     ## entity id -> record
var _probes: Array = []

func _record(id: int) -> Dictionary:
	if not _rec.has(id):
		_rec[id] = {"samples": [], "stance": IGNORE, "since": 0.0,
			"cand": IGNORE, "cand_since": 0.0, "hist": []}
	return _rec[id]

func update(w: World, inp: InputFrame) -> void:
	var now: float = w.time
	var p: PlayerState = w.player
	var win := Tuning.f("stance.window", 0.75)
	var dz := Tuning.f("player.deadzone", 0.22)
	if inp.any_input(dz):
		last_input_time = now
	var idle := now - last_input_time
	var absent := idle >= Tuning.f("stance.absent_after", 5.0)
	var fire_cone := deg_to_rad(Tuning.f("perception.fire_cone_deg", 20.0))
	var reach := Tuning.f("perception.interact_range", 2.4)
	var alive_ids := {}
	for e in w.entities:
		if not e.alive or not e.salient or not w.perception.info.has(e.id):
			continue
		alive_ids[e.id] = true
		var pi: Dictionary = w.perception.info[e.id]
		var r := _record(e.id)
		var to_e: Vector2 = (e.pos - p.pos)
		var toward := p.vel.dot(to_e.normalized()) if to_e.length() > 1e-3 else 0.0
		var s := {"t": now, "dist": pi["dist"], "ang": absf(pi["angle"]), "gaze": pi["in_gaze"],
			"view": pi["in_view"], "toward": toward, "speed": p.vel.length(),
			"fire": inp.action and pi["los"] and absf(pi["angle"]) <= fire_cone,
			"tend": inp.interact and e.needs_help and pi["dist"] <= reach and pi["los"]}
		var samples: Array = r["samples"]
		samples.append(s)
		while samples.size() > 0 and now - samples[0]["t"] > win:
			samples.pop_front()
		var raw := ABSENT if absent else _classify(e, samples, idle)
		var slow := raw == RETREAT or raw == CHARGE
		if raw != r["cand"]:
			r["cand"] = raw
			r["cand_since"] = now
		var settled: bool = (not slow) or now - r["cand_since"] >= Tuning.f("stance.debounce", 0.3) - 1e-6
		if settled and r["cand"] != r["stance"]:
			var prev: StringName = r["stance"]
			r["stance"] = r["cand"]
			r["since"] = now
			var slot: Dictionary = w.level.slot_at_cell(w.level.grid.cell_of(p.pos))
			Bus.emit(&"stance", {"id": e.id, "kind": e.kind, "archetype": e.archetype,
				"stance": r["stance"], "prev": prev, "realm": w.realm_id,
				"chunk": slot.get("chunk", ""), "dist": pi["dist"]})
		var hist: Array = r["hist"]
		hist.append([now, r["stance"]])
		while hist.size() > 0 and now - hist[0][0] > 2.0:
			hist.pop_front()
	for k in _rec.keys():
		if not alive_ids.has(k):
			_rec.erase(k)
	_tick_probes(w)

func _classify(e: Entity, samples: Array, idle: float) -> StringName:
	var n := samples.size()
	var last: Dictionary = samples[n - 1]
	var toward := 0.0
	var speed := 0.0
	var fired := false
	var tended := false
	for s in samples:
		toward += s["toward"]
		speed += s["speed"]
		fired = fired or s["fire"]
		tended = tended or s["tend"]
	toward /= n
	speed /= n
	if fired:
		return ATTACK
	if tended:
		return TEND
	var ang: float = last["ang"]
	if e.lures:
		if toward > Tuning.f("stance.pursue_speed", 1.0) and ang < PI * 0.5:
			return PURSUE
	elif toward > Tuning.f("stance.charge_speed", 2.5) and ang < deg_to_rad(Tuning.f("stance.charge_cone_deg", 45.0)):
		return CHARGE
	var rs := Tuning.f("stance.retreat_speed", 1.0)
	if last["dist"] <= Tuning.f("stance.retreat_radius", 12.0):
		if toward < -rs:
			return RETREAT
		if speed > rs and ang > deg_to_rad(Tuning.f("stance.retreat_facing_away_deg", 110.0)):
			return RETREAT
	if last["gaze"] and speed < Tuning.f("stance.hold_max_speed", 0.6) and idle <= Tuning.f("stance.hold_input_window", 0.7):
		return HOLD
	return IGNORE

func current(id: int) -> StringName:
	return _rec[id]["stance"] if _rec.has(id) else IGNORE

## Seconds the current stance toward `id` has lasted.
func held_for(id: int, now: float) -> float:
	return now - _rec[id]["since"] if _rec.has(id) else 0.0

## Most common stance over the last `seconds`; ties go to the kinder one.
func majority(id: int, now: float, seconds := -1.0) -> StringName:
	if seconds < 0.0:
		seconds = Tuning.f("stance.majority_window", 1.0)
	if not _rec.has(id):
		return IGNORE
	var counts := {}
	for h in _rec[id]["hist"]:
		if now - h[0] <= seconds:
			counts[h[1]] = counts.get(h[1], 0) + 1
	var best: StringName = IGNORE
	var best_n := -1
	for st in KINDNESS:
		if counts.get(st, 0) > best_n:
			best_n = counts.get(st, 0)
			best = st
	return best

## Fraction of the last `seconds` spent in `stance` toward `id`.
func fraction(id: int, stance: StringName, now: float, seconds: float) -> float:
	if not _rec.has(id):
		return 0.0
	var n := 0
	var k := 0
	for h in _rec[id]["hist"]:
		if now - h[0] <= seconds:
			n += 1
			if h[1] == stance:
				k += 1
	return float(k) / n if n > 0 else 0.0

func is_absent(now: float) -> bool:
	return now - last_input_time >= Tuning.f("stance.absent_after", 5.0)

## Perturbation beat: the context changes mid-stance. Within `duration`, a
## switch into one of `responsive` emits "responsive"; otherwise "rigid".
func open_probe(w: World, entity_id: int, responsive: Array, duration: float, label: String) -> void:
	_probes.append({"id": entity_id, "ok": responsive, "until": w.time + duration,
		"label": label, "start": current(entity_id)})
	Bus.emit(&"probe_opened", {"id": entity_id, "label": label, "realm": w.realm_id})

func _tick_probes(w: World) -> void:
	for pr in _probes.duplicate():
		var st := current(pr["id"])
		if st != pr["start"] and pr["ok"].has(st):
			Bus.emit(&"responsive", {"id": pr["id"], "label": pr["label"], "stance": st, "realm": w.realm_id})
			_probes.erase(pr)
		elif w.time >= pr["until"]:
			Bus.emit(&"rigid", {"id": pr["id"], "label": pr["label"], "stance": st, "realm": w.realm_id})
			_probes.erase(pr)
