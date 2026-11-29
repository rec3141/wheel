extends Node
## Persistent state across lives, and the flow between them. Main asks Game
## what to play next and builds a World for it; everything that must survive a
## death (karma, ledger, logs, signatures, gates, director state) lives here.

const SAVE_PATH := "user://wheel_save.json"

var run_seed := 0
var life := 0
var realm_id: StringName = &""
var realm_visits: Dictionary = {}     ## realm -> count
var karma := Karma.new()
var recorder := Recorder.new()
var ledger: Array = []                ## append-only witness entries
var gates: Dictionary = {}            ## "human": bool, ...
var last_route: Dictionary = {}       ## last Router.roll result
var route_log: Array = []             ## "why this realm" lines
var frustration: Dictionary = {}      ## realm -> {lives, since_novel_lives}
var flags: Dictionary = {}            ## free-form persistent flags for realms
var _karma_default: Dictionary = {}
var _realm_karma: Dictionary = {}
var _last_t := 0.0

func _ready() -> void:
	_karma_default = JsonUtil.load_dict("res://data/karma.json").get("default", {})
	Bus.subscribe_all(_on_any)

func new_run(seed_value := -1) -> void:
	run_seed = seed_value if seed_value >= 0 else int(Time.get_unix_time_from_system()) & 0x7fffffff
	life = 0
	realm_visits.clear()
	karma = Karma.new()
	recorder = Recorder.new()
	ledger.clear()
	gates.clear()
	route_log.clear()
	frustration.clear()
	flags.clear()

func start_realm() -> StringName:
	return StringName(JsonUtil.load_dict("res://data/game.json").get("start_realm", "hell"))

func life_seed() -> int:
	return hash([run_seed, life]) & 0x7fffffff

## Context handed to a new World for `id`.
func begin_life(id: StringName) -> Dictionary:
	realm_id = id
	life += 1
	realm_visits[id] = realm_visits.get(id, 0) + 1
	_realm_karma = JsonUtil.load_dict("res://data/realms/%s.json" % id).get("karma", {})
	recorder.start_life()
	_last_t = 0.0
	var fr: Dictionary = frustration.get(id, {"level": 0})
	return {"life": life, "visit": realm_visits[id], "gates": gates.duplicate(),
		"frustration": fr.get("level", 0), "flags": flags, "karma": karma}

## Decide what follows a finished life. Returns the next realm id, or &"" when
## the game is over.
func after_life(info: Dictionary) -> StringName:
	karma.end_life()
	var id: StringName = info.get("realm", realm_id)
	if info.has("next"):
		return StringName(info["next"])
	if info.get("cause", "") == "finale":
		return &""
	if id == &"bardo":
		return route_now(null)
	return &"bardo"

## Roll the next birth. Bardo calls this when its interval ends.
func route_now(rng) -> StringName:
	var r: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.seed = life_seed() ^ 0x5eed
	var gate := bool(gates.get("human", false)) or Router.human_gate_earned(karma)
	last_route = Router.roll(karma, gate, r)
	gates.erase("human")
	var line := "life %d -> %s" % [life + 1, last_route["why"]]
	route_log.append(line)
	print("[route] ", line)
	Bus.emit(&"routed", {"realm": last_route["realm"], "why": last_route["why"], "odds": last_route["odds"]})
	return StringName(last_route["realm"])

func _on_any(name: StringName, d: Dictionary) -> void:
	recorder.on_event(name, d, life)
	match name:
		&"second":
			var t: float = d.get("t", _last_t + 1.0)
			karma.decay(t - _last_t)
			_last_t = t
		&"ledger_write":
			var e := d.duplicate()
			e["life"] = life
			ledger.append(e)
		&"open_gate":
			gates[String(d.get("gate", "human"))] = true
		&"novel_event":
			var fr: Dictionary = frustration.get(realm_id, {"level": 0})
			fr["level"] = 0
			frustration[realm_id] = fr
	_apply_karma(name, d)

func _apply_karma(name: StringName, d: Dictionary) -> void:
	var keys: Array = []
	if name == &"stance":
		var st := String(d["stance"])
		keys = ["stance:%s:%s" % [st, d.get("archetype", "")], "stance:%s:%s" % [st, d.get("kind", "")], "stance:" + st]
	else:
		keys = [String(name)]
	for k in keys:
		var row = _realm_karma.get(k, _karma_default.get(k, null))
		if row is Dictionary:
			for kk in row:
				karma.push(kk, float(row[kk]))
			return

## Called when a life ends without discovery, to raise frustration.
func note_life_result(id: StringName, novel: bool) -> void:
	var fr: Dictionary = frustration.get(id, {"level": 0, "stale": 0})
	if novel:
		fr["level"] = 0
		fr["stale"] = 0
	else:
		fr["stale"] = int(fr.get("stale", 0)) + 1
		fr["level"] = mini(3, int(fr["stale"]))
	frustration[id] = fr

func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"run_seed": run_seed, "life": life, "visits": realm_visits,
		"karma": karma.to_dict(), "ledger": ledger, "gates": gates, "frustration": frustration,
		"flags": flags, "route_log": route_log}))
