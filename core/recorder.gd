class_name Recorder
extends RefCounted
## Semantic log: every meaningful bus event with time, realm and payload.
## A few kilobytes per life; with consent it is also the playtest export.
## Also detects repeated chunk routes (feeds the repetition value).
## Echo clips and signatures extend this (see core/echo.gd, core/signatures.gd).

const SKIP := [&"second", &"trust_spent"]
## Logged but never "novel": the Weaver's own bookkeeping must not count as
## the player discovering something (it would lower frustration).
const QUIET := [&"weaver_applied", &"weaver_dropped", &"weaver_variant", &"weaver_request"]

var life_log: Array = []           ## this life
var all_logs: Array = []           ## previous lives (trimmed)
var event_types_seen: Dictionary = {}  ## "name" or "stance:x:kind" -> first life index
var _route: Array = []
var _route_counts: Dictionary = {}

func start_life() -> void:
	if life_log.size() > 0:
		all_logs.append(life_log)
		if all_logs.size() > 50:
			all_logs.pop_front()
	life_log = []
	_route.clear()
	_route_counts.clear()

func on_event(name: StringName, d: Dictionary, life: int) -> void:
	if SKIP.has(name):
		return
	life_log.append([d.get("t", 0.0), String(name), d.duplicate()])
	var key := String(name)
	if name == &"stance":
		key = "stance:%s:%s" % [d["stance"], d.get("kind", "")]
	if not event_types_seen.has(key) and not QUIET.has(name):
		event_types_seen[key] = life
		Bus.emit(&"novel_event", {"key": key})
	if name == &"entered_chunk":
		_route.append(d["chunk"])
		if _route.size() >= 3:
			var seq := "|".join(_route.slice(_route.size() - 3))
			_route_counts[seq] = _route_counts.get(seq, 0) + 1
			if _route_counts[seq] == 3:
				Bus.emit(&"route_repeat", {"route": seq, "realm": d.get("realm", "")})

func export_text() -> String:
	var lines := []
	for e in life_log:
		lines.append("%.2f\t%s\t%s" % [e[0], e[1], JSON.stringify(e[2])])
	return "\n".join(lines)
