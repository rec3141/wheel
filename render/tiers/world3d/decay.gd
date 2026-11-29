class_name W3DDecay
extends RefCounted
## The decay ladder (docs/research/heaven.md §7.2, P33): one scalar drives a
## list of render switches. decay = 1 - merit, where merit is the realm's
## merit clock (1 -> 0). The god realm's sim already runs the clock and emits
## `light` and `garland_wilt`; the view reads realm.merit (rendering reads the
## world) and eases toward it.
##
## A scene spec lists its signs under "decay": {"signs": [{id, at, ramp}]}.
## Each sign's strength is 0 below `at`, rising to 1 over `ramp`.
## The five great signs (Itivuttaka 83, Nala reversed) are flagged "major".

## Sign strengths for a decay value: {id: 0..1}.
static func state(decay: float, signs: Array) -> Dictionary:
	var out := {}
	for s in signs:
		if not (s is Dictionary):
			continue
		var at := float(s.get("at", 0.0))
		var ramp := maxf(0.001, float(s.get("ramp", 0.1)))
		out[String(s.get("id", ""))] = clampf((decay - at) / ramp, 0.0, 1.0)
	return out

## Decay of a world (0 = fresh, 1 = the fall). Realms without a merit clock
## stay at 0. `forced` >= 0 overrides (tools: --decay).
static func of_world(w, forced := -1.0) -> float:
	if forced >= 0.0:
		return clampf(forced, 0.0, 1.0)
	if w == null or w.realm == null:
		return 0.0
	var m = w.realm.get("merit")
	if m == null:
		return 0.0
	return clampf(1.0 - float(m), 0.0, 1.0)

## The major signs of a spec, in order.
static func majors(signs: Array) -> Array:
	return signs.filter(func(s): return s is Dictionary and bool(s.get("major", false))).map(func(s): return String(s["id"]))
