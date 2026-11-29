class_name Sentence
extends RefCounted
## The karmic sentence: a second, passive way out of every realm.
## A birth lasts as long as the karma that caused it. The term is set on entry
## from the realm's driving value (hell: aversion, ghosts: craving...) and runs
## down on its own, so a player can serve it doing nothing at all and leave.
## Acts that feed the realm's poison extend it; acts against it shorten it.
## When it runs out the life ends with cause "expired" (on to the bardo).
##
## Terms live in data/sentences.json by realm; a realm JSON "sentence" entry
## overrides (false disables, e.g. a realm whose own clock is the term).

var w: World
var enabled := false
var key := ""
var term := 0.0
var remaining := 0.0
var cfg: Dictionary = {}
var _last_value := 0.0
var _karma: Karma

func _init(world: World) -> void:
	w = world
	var table: Dictionary = JsonUtil.load_dict("res://data/sentences.json").get("realms", {})
	var c = w.data.get("sentence", table.get(String(w.realm_id), null))
	if not (c is Dictionary):
		return
	cfg = c
	_karma = w.context.get("karma", Game.karma)
	key = String(cfg.get("key", ""))
	var v := _karma.blended(key) if key != "" else 0.0
	term = float(cfg.get("base", 90.0)) + float(cfg.get("per_value", 240.0)) * v
	term += float(w.context.get("entry", {}).get("sentence_bonus", 0.0))
	term = clampf(term, float(cfg.get("min", 20.0)), float(cfg.get("max", 600.0)))
	remaining = term
	_last_value = _karma.fast.get(key, 0.0) if key != "" else 0.0
	enabled = true
	Bus.emit(&"sentence_set", {"realm": w.realm_id, "key": key, "term": term})

func tick(dt: float) -> void:
	if not enabled or w.ended:
		return
	remaining -= dt
	if key != "":
		var v: float = _karma.fast.get(key, 0.0)
		var d := v - _last_value
		_last_value = v
		if d > 0.0:
			remaining += d * float(cfg.get("feed", 600.0))      # seconds per 1.0 of the value
		elif d < 0.0:
			remaining += d * float(cfg.get("relief", 300.0))
	remaining = minf(remaining, float(cfg.get("max", 600.0)))
	if remaining <= 0.0:
		enabled = false
		Bus.emit(&"sentence_served", {"realm": w.realm_id, "term": term, "served": w.time})
		var msg := String(cfg.get("message", ""))
		if msg != "":
			Bus.emit(&"hud_message", {"text": msg, "seconds": 4.0})
		w.end_life({"cause": "expired", "exit": "sentence"})

func fraction_left() -> float:
	return remaining / term if enabled and term > 0.0 else 0.0

func debug_lines() -> Array:
	if not enabled:
		return []
	return ["sentence: %s %.0f / %.0f s left" % [key, remaining, term]]
