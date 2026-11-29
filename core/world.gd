class_name World
extends RefCounted
## One life. Owns the level, the player, the entities and the per-life
## systems, and advances them at a fixed 60 Hz. Pure simulation: no nodes,
## so tests drive it headless with scripted InputFrames. The renderer
## (render/world_view.gd) only reads it.
##
## Tick order: input -> player -> entities -> perception -> stance ->
## realm -> director. Everything else hears about it on the Bus.

const DT := 1.0 / 60.0
## Called every tick with (world, input) after perception and stance, before
## the realm: echo clips and signatures read the raw input here (Game registers).
static var tick_hooks: Array[Callable] = []

var dt := DT
var time := 0.0
var tick_count := 0
var life_seed := 0
var rng := RandomNumberGenerator.new()
var realm_id: StringName
var data: Dictionary            ## data/realms/<id>.json
var context: Dictionary         ## from Game: visit count, gates, bleed flags...
var realm                       ## Realm subclass instance
var level: Level
var player: PlayerState
var entities: Array = []
var perception := Perception.new()
var stance := StanceClassifier.new()
var director: Director
var sentence: Sentence           ## karmic term: the passive way out (core/sentence.gd)
var supply: Supply               ## karma-weighted spawning: the world answers karma (core/supply.gd)
var fov_scale := 1.0
var ended := false
var end_info: Dictionary = {}
var _slot_index := -1
var _next_second := 1.0

func _init(id: StringName, seed_value: int, ctx: Dictionary = {}) -> void:
	realm_id = id
	life_seed = seed_value
	context = ctx
	rng.seed = seed_value
	# A Weaver variant arrives as validated realm data plus the generic
	# interpreter (Game.begin_life); otherwise the realm's own JSON and script.
	data = ctx["realm_data"] if ctx.get("realm_data") is Dictionary else JsonUtil.load_dict("res://data/realms/%s.json" % id)
	Bus.time_source = func(): return time
	level = Level.new(data.get("level", {}), rng)
	player = PlayerState.new()
	var starts := level.markers("p")
	player.pos = starts[0] if starts.size() > 0 else level.grid.center(level.landmark_cells()[0])
	player.yaw = deg_to_rad(float(data.get("start_yaw_deg", 0.0)))
	var mv: Dictionary = data.get("profile", {}).get("movement", {})
	player.speed_scale = float(mv.get("speed_scale", 1.0))
	fov_scale = float(data.get("profile", {}).get("fov_deg", 75.0)) / Tuning.f("perception.fov_deg", 75.0)
	director = Director.new(self)
	var script_path := String(ctx.get("realm_script", "res://realms/%s.gd" % id))
	realm = (load(script_path) if ResourceLoader.exists(script_path) else load("res://realms/realm.gd")).new()
	realm.w = self
	realm.data = data
	realm.context = context
	Bus.emit(&"life_started", {"realm": realm_id, "seed": life_seed, "life": context.get("life", 0)})
	realm.setup()
	sentence = Sentence.new(self)
	supply = Supply.new(self)

## Remove this life's subscribers from the bus. Call before discarding.
func teardown() -> void:
	if realm:
		realm.teardown()
		Bus.clear_owner(realm)
	Bus.clear_owner(director)
	for e in entities:
		Bus.clear_owner(e)

func spawn(e: Entity) -> Entity:
	entities.append(e)
	e.spawned(self)
	Bus.emit(&"spawned", {"id": e.id, "kind": e.kind, "archetype": e.archetype})
	return e

func entity(id: int) -> Entity:
	for e in entities:
		if e.id == id:
			return e
	return null

func of_kind(kind: StringName) -> Array:
	return entities.filter(func(e): return e.alive and e.kind == kind)

func tick(inp: InputFrame) -> void:
	if ended:
		return
	time += dt
	tick_count += 1
	player.apply(inp, level.grid, dt)
	for e in entities.duplicate():
		if e.alive:
			e.tick(self, dt)
	perception.update(self)
	stance.update(self, inp)
	_track_slot()
	for h in tick_hooks:
		h.call(self, inp)
	if inp.interact_pressed:
		_try_tend()
	realm.tick(dt, inp)
	director.tick(dt)
	sentence.tick(dt)
	supply.tick(dt)
	for e in entities:
		if not e.alive:
			Bus.emit(&"despawned", {"id": e.id, "kind": e.kind, "archetype": e.archetype})
			Bus.clear_owner(e)
	entities = entities.filter(func(e): return e.alive)
	if time >= _next_second:
		_next_second += 1.0
		Bus.emit(&"second", {"realm": realm_id})
	if not player.alive and not ended:
		end_life({"cause": "death"})

func _track_slot() -> void:
	var c := level.grid.cell_of(player.pos)
	var i := level.grid.slot_of[c.y * level.grid.width + c.x] if level.grid.in_bounds(c) else -1
	if i != _slot_index and i >= 0:
		_slot_index = i
		var s: Dictionary = level.slots[i]
		Bus.emit(&"entered_chunk", {"slot": s["id"], "chunk": s["chunk"], "landmark": s["landmark"], "realm": realm_id})

func current_slot() -> Dictionary:
	return level.slots[_slot_index] if _slot_index >= 0 else {}

func _try_tend() -> void:
	var best: Entity = null
	var best_d := INF
	for e in entities:
		if e.alive and e.needs_help and stance.current(e.id) == StanceClassifier.TEND:
			var d := player.pos.distance_to(e.pos)
			if d < best_d:
				best_d = d
				best = e
	if best == null:
		# Tend registers the same tick the press happens.
		var reach := Tuning.f("perception.interact_range", 2.4)
		for e in entities:
			if e.alive and e.needs_help and perception.info.has(e.id):
				var pi: Dictionary = perception.info[e.id]
				if pi["dist"] <= reach and pi["los"] and pi["dist"] < best_d:
					best_d = pi["dist"]
					best = e
	if best:
		best.tended(self)
		Bus.emit(&"tend", {"id": best.id, "kind": best.kind, "archetype": best.archetype, "realm": realm_id})

func damage_player(amount: float, source_id := -1) -> void:
	if not player.alive or amount <= 0.0 or Game.flags.get("dev_god", false):
		return
	player.damage(amount)
	Bus.emit(&"player_hurt", {"amount": amount, "source": source_id, "hp": player.hp, "realm": realm_id})

func set_door(c: Vector2i, open: bool) -> void:
	level.grid.set_door(c, open)
	Bus.emit(&"door_changed", {"cell": c, "open": open})

## The Pig: re-roll a filler slot if every landmark and exit stays reachable.
func swap_slot(slot: Dictionary) -> bool:
	var must := level.landmark_cells()
	for g in level.markers("g"):
		must.append(level.grid.cell_of(g))
	if level.try_swap(slot, level.grid.cell_of(player.pos), must):
		slot["swapped_at"] = time
		Bus.emit(&"chunk_swapped", {"slot": slot["id"], "index": slot["index"], "chunk": slot["chunk"], "realm": realm_id})
		return true
	return false

## Write to the witness ledger (Game keeps it). Append-only.
func witness(kind: String, text: String, extra: Dictionary = {}) -> void:
	var d := {"kind": kind, "text": text, "realm": realm_id}
	d.merge(extra)
	Bus.emit(&"ledger_write", d)

func end_life(info: Dictionary) -> void:
	if ended:
		return
	ended = true
	end_info = info
	end_info["realm"] = realm_id
	end_info["seed"] = life_seed
	end_info["duration"] = time
	Bus.emit(&"life_ended", end_info)
