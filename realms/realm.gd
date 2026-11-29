class_name Realm
extends RefCounted
## Base for realm scripts. A realm is data (data/realms/<id>.json: render and
## movement profile, level, spawn table, karma weights, hint stages) plus
## this script's trap logic and exit condition. Keep engine code out of here.
##
## Subscribe to Bus events in setup(); World.teardown() clears them.

var w: World
var data: Dictionary
var context: Dictionary

func setup() -> void:
	pass

func tick(_dt: float, _inp: InputFrame) -> void:
	pass

func teardown() -> void:
	pass

## Lines for the debug overlay.
func debug_lines() -> Array:
	return []

## Spawn one entity per marker of `ch`, built by `factory(pos) -> Entity`.
func spawn_at_markers(ch: String, factory: Callable, limit := 999) -> Array:
	var out := []
	for p in w.level.markers(ch):
		if out.size() >= limit:
			break
		out.append(w.spawn(factory.call(p)))
	return out

func exit_to(next_realm: StringName = &"", extra: Dictionary = {}) -> void:
	var info := {"cause": "exit"}
	if next_realm != &"":
		info["next"] = next_realm
	info.merge(extra)
	w.end_life(info)
