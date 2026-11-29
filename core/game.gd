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
var echoes := EchoStore.new()          ## echo clips (core/echo.gd), survive deaths
var signatures := Signatures.new()     ## habit detectors (core/signatures.gd)
var ledger: Array = []                ## append-only witness entries
var gates: Dictionary = {}            ## "human": bool, ...
var last_route: Dictionary = {}       ## last Router.roll result
var route_log: Array = []             ## "why this realm" lines
var frustration: Dictionary = {}      ## realm -> {lives, since_novel_lives}
## How the previous life ended ({realm, cause, exit, ...}); becomes the next
## life's context.entry so realms can vary how you arrive.
var last_end: Dictionary = {}
var flags: Dictionary = {}            ## free-form persistent flags for realms
var _karma_default: Dictionary = {}
var _realm_karma: Dictionary = {}
var _last_t := 0.0
## Save: only the current realm and the karma vector survive quitting (plus
## the run seed and life number, so the life resumes with the same seed).
## Everything else lives in memory across lives within a session.
## Main sets autosave; tests point save_path elsewhere.
var save_path := SAVE_PATH
var autosave := false
## In-memory stores that persist across lives (echo clips, signatures...):
## key -> {"save": Callable() -> Variant, "load": Callable(value)}. The loader
## is called with null on a new run (reset). Not written to the save file.
var persist: Dictionary = {}
var _checkpoint: Dictionary = {}       ## {realm, karma...} at the start of the current life
## Current realm flags from its JSON: "practice" (no karma at all) and
## "interlude" (bardo, practices: not a life for the slow average or frustration).
var practice := false
var interlude := false
var _novel_this_life := 0
## Consecutive retries of the current life (reset when a life is let go).
var retry_tries := 0

func _ready() -> void:
	_karma_default = JsonUtil.load_dict("res://data/karma.json").get("default", {})
	Bus.subscribe_all(_on_any)
	# Echoes and signatures see every tick's input. They live in memory for
	# the session (survive deaths, not written to the save file).
	World.tick_hooks.append(_on_tick_input)

func _on_tick_input(w: World, inp: InputFrame) -> void:
	echoes.on_tick(w, inp)
	signatures.on_tick(w, inp)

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
	echoes.clear()
	signatures.clear()
	last_route = {}
	_checkpoint = {}
	retry_tries = 0
	last_end = {}
	for k in persist:
		persist[k]["load"].call(null)

func start_realm() -> StringName:
	return StringName(JsonUtil.load_dict("res://data/game.json").get("start_realm", "hell"))

func life_seed() -> int:
	return hash([run_seed, life]) & 0x7fffffff

## Context handed to a new World for `id`.
func begin_life(id: StringName) -> Dictionary:
	# Checkpoint before anything changes: quitting mid-life resumes here, same seed.
	_checkpoint = _snapshot(id)
	if autosave:
		save()
	realm_id = id
	life += 1
	realm_visits[id] = realm_visits.get(id, 0) + 1
	var rd := JsonUtil.load_dict("res://data/realms/%s.json" % id)
	var variant := _pick_variant(id)   # Weaver variant drawn within the realm, {} = authored
	if not variant.is_empty():
		rd = variant["realm_data"]
	_realm_karma = rd.get("karma", {})
	practice = bool(rd.get("practice", false))
	interlude = practice or bool(rd.get("interlude", false))
	_novel_this_life = 0
	recorder.start_life()
	_last_t = 0.0
	var fr: Dictionary = frustration.get(id, {"level": 0})
	var ctx := {"life": life, "visit": realm_visits[id], "gates": gates.duplicate(),
		"frustration": fr.get("level", 0), "flags": flags, "karma": karma,
		"entry": {"from": String(last_end.get("realm", "")), "cause": String(last_end.get("cause", "")),
			"exit": String(last_end.get("exit", "")), "route": String(last_route.get("why", ""))}}
	if not variant.is_empty():
		ctx["realm_data"] = rd
		ctx["realm_script"] = "res://realms/generated.gd"
		ctx["variant"] = variant["id"]
		Bus.emit(&"weaver_variant", {"realm": String(id), "variant": variant["id"], "life": life})
	return ctx

## Weaver hook (weaver/weaver.gd sets it): func(realm: String) -> Array of
## {id, realm_data} variants eligible for a birth in that realm. The router
## picks the realm; Router.pick_variant may then draw a variant within it.
var variant_source: Callable = Callable()

func _pick_variant(id: StringName) -> Dictionary:
	if not variant_source.is_valid():
		return {}
	var cands: Array = variant_source.call(String(id))
	var r := RandomNumberGenerator.new()
	r.seed = life_seed() ^ 0x7a71
	return Router.pick_variant(cands, r, int(realm_visits.get(id, 1)) - 1,
		Tuning.f("weaver.variant_chance", 0.5), Tuning.i("weaver.variant_min_visits", 1))

## Decide what follows a finished life. Returns the next realm id, or &"" when
## the game is over.
func after_life(info: Dictionary) -> StringName:
	last_end = info.duplicate()
	retry_tries = 0
	var id: StringName = info.get("realm", realm_id)
	if not interlude:
		karma.end_life()
		note_life_result(id, _novel_this_life > 0)
	if info.has("next"):
		return StringName(info["next"])
	if info.get("cause", "") == "finale":
		return &""
	if id == &"bardo":
		return route_now(null)
	return &"bardo"

## Retry: after a death (cause "death" only, not "expired" or an exit, and
## never in the bardo or a practice) the player may return to the same life
## instead of letting go, for merit. The cost grows with each consecutive
## try: retry.base_cost times the Fibonacci number for this try
## (1, 1, 2, 3, 5, 8, 13...: the second try costs the same as the first, a small mercy).
func retry_cost() -> float:
	return Tuning.f("retry.base_cost", 1.0) * fib(retry_tries + 1)

static func fib(n: int) -> int:
	var a := 0
	var b := 1
	for _i in range(n):
		var t := a + b
		a = b
		b = t
	return a

## The choices to show after a life ends: ["return", "let_go"] when a retry
## is possible and affordable, ["let_go"] after a death without the merit,
## [] when there is no choice to make (not a death).
func retry_options(info: Dictionary) -> Array:
	if String(info.get("cause", "")) != "death" or interlude or info.has("next"):
		return []
	if karma.merit + 1e-6 >= retry_cost():
		return ["return", "let_go"]
	return ["let_go"]

## Return to the same life: same realm, same seed (resume semantics). Spends
## the merit, emits `retry`, and pushes the "retry" karma rows (the default
## row, then the realm's own), so repeated tries sink karma and lengthen
## karmic sentences. Ledger entries already written stay written. Returns
## the realm to start, or &"" if the retry is not allowed.
func retry(info: Dictionary) -> StringName:
	if not retry_options(info).has("return"):
		return &""
	var cost := retry_cost()
	karma.spend_merit(cost)
	retry_tries += 1
	var id: StringName = info.get("realm", realm_id)
	last_end = info.duplicate()
	last_end["retry"] = retry_tries
	for row in [_karma_default.get("retry", null), _realm_karma.get("retry", null)]:
		if row is Dictionary:
			for kk in row:
				karma.push(kk, float(row[kk]))
	Bus.emit(&"retry", {"realm": id, "tries": retry_tries, "cost": cost})
	# Resume semantics: begin_life will reproduce this life's number and seed.
	life -= 1
	realm_visits[id] = maxi(0, int(realm_visits.get(id, 1)) - 1)
	return id

## Roll the next birth. Bardo calls this when its interval ends.
func route_now(rng) -> StringName:
	var r: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.seed = life_seed() ^ 0x5eed
	var earned := Router.human_gate_earned(karma)
	var gate := bool(gates.get("human", false)) or earned
	if earned and not bool(gates.get("human", false)):
		# Opening the gate always writes a witness entry (the finale's ledger
		# can then never be empty).
		Bus.emit(&"ledger_write", {"kind": "first", "text": "the way to a human birth opened", "realm": realm_id})
	last_route = Router.roll(karma, gate, r)
	gates.erase("human")
	var line := "life %d -> %s" % [life + 1, last_route["why"]]
	route_log.append(line)
	print("[route] ", line)
	Bus.emit(&"routed", {"realm": last_route["realm"], "why": last_route["why"], "odds": last_route["odds"]})
	return StringName(last_route["realm"])

func _on_any(name: StringName, d: Dictionary) -> void:
	recorder.on_event(name, d, life)
	echoes.on_event(name, d, ledger)   # before the ledger append: stamps d.clip
	signatures.on_event(name, d)
	if practice:
		return   # practices are unscored: nothing reaches the karma vector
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
			fr["stale"] = 0
			frustration[realm_id] = fr
			_novel_this_life += 1
	if name != &"retry":   # Game.retry applies its rows itself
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

## Frustration level 0..3 for a realm (lives since the log last showed a new
## event type there). Directors and realms map it to hint stages.
func frustration_level(id: StringName) -> int:
	return int(frustration.get(id, {}).get("level", 0))

## Register an in-memory store (see `persist`); its loader resets it on a new run.
func register_persist(key: String, saver: Callable, loader: Callable) -> void:
	persist[key] = {"save": saver, "load": loader}

func _snapshot(resume: StringName) -> Dictionary:
	return {"version": 2, "realm": String(resume), "run_seed": run_seed, "life": life,
		"karma": karma.to_dict()}

## Write the checkpoint taken at the start of the current life: the realm and
## the karma vector as they were then (a quit mid-life resumes at its start,
## same seed).
func save() -> void:
	var data := _checkpoint if not _checkpoint.is_empty() else _snapshot(realm_id)
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "", true, true))

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func clear_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

## Restore a saved run: a new session with the saved karma vector. Returns the
## realm to resume (pass it to begin_life, which reproduces the same life
## number and seed), or &"" if there is none.
func load_save() -> StringName:
	if not has_save():
		return &""
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (d is Dictionary) or String(d.get("realm", "")) == "":
		return &""
	new_run(int(d.get("run_seed", 0)))
	life = int(d.get("life", 0))
	karma.from_dict(d.get("karma", {}))
	return StringName(d["realm"])
