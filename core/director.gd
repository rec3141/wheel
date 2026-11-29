class_name Director
extends RefCounted
## Changes only what is spawned or emphasised, never the rules.
## Three budgets:
##  - Spatial trust: each slot has 1.0 of unreliability that refills over
##    ~20 s. A Pig swap and a rear hunter spawn each cost 0.7, so both can
##    never hit one corridor at full strength.
##  - Snake: hunters spawn behind the player when they flee (realm opt-in).
##  - Frustration: 0..3 from lives/minutes since a new event type; realms
##    map it to authored hint stages.
## Realms opt in through data: "pig": true, "snake": {...}.

var w: World
var trust: Dictionary = {}       ## slot index -> 0..1
var frustration := 0
var _pig_timer := 0.0
var _snake_cool := 0.0
## Realm sets this to spawn its hunter: func(pos: Vector2) -> Entity
var hunter_factory: Callable = Callable()

func _init(world: World) -> void:
	w = world
	for s in w.level.slots:
		trust[s["index"]] = 1.0
	frustration = int(w.context.get("frustration", 0))
	Bus.subscribe(&"stance", _on_stance)

func tick(dt: float) -> void:
	var refill := dt / maxf(0.01, Tuning.f("director.trust_refill_seconds", 20.0))
	for k in trust:
		trust[k] = minf(1.0, trust[k] + refill)
	_snake_cool = maxf(0.0, _snake_cool - dt)
	if w.data.get("pig", false):
		_pig_timer += dt
		if _pig_timer >= 1.0:
			_pig_timer = 0.0
			_try_pig()

func spend(slot_index: int, cost: float) -> bool:
	if trust.get(slot_index, 0.0) < cost:
		return false
	trust[slot_index] -= cost
	Bus.emit(&"trust_spent", {"slot": slot_index, "cost": cost, "left": trust[slot_index]})
	return true

func slot_has_blocker(slot: Dictionary) -> bool:
	for e in w.entities:
		if not e.alive:
			continue
		if e.kind == &"pursuer" or e.needs_help or e.tags.has("pin"):
			if w.level.slot_at_cell(w.level.grid.cell_of(e.pos)).get("index", -1) == slot["index"]:
				return true
	return false

func _try_pig() -> void:
	var unseen := Tuning.f("pig.unseen_seconds", 8.0)
	var here: int = w.current_slot().get("index", -1)
	var cands := []
	for s in w.level.slots:
		if s["landmark"] or s["index"] == here or slot_has_blocker(s):
			continue
		var ok := true
		for c in s["cells"]:
			if w.perception.unseen_for(c, w.time) < unseen:
				ok = false
				break
		if ok and trust[s["index"]] >= Tuning.f("director.pig_cost", 0.7):
			cands.append(s)
	if cands.is_empty():
		return
	var s: Dictionary = cands[w.rng.randi_range(0, cands.size() - 1)]
	if w.swap_slot(s):
		spend(s["index"], Tuning.f("director.pig_cost", 0.7))

## A non-visible floor cell `min..max` cells behind the player, or null.
func cell_behind(min_cells: int, max_cells: int):
	var g: Grid = w.level.grid
	var back: Vector2 = -w.player.forward()
	for attempt in range(24):
		var dist: float = w.rng.randf_range(min_cells, max_cells) * g.cell_size
		var a: float = w.rng.randf_range(-0.6, 0.6)
		var dir: Vector2 = back.rotated(a)
		var p: Vector2 = w.player.pos + dir * dist
		var c := g.cell_of(p)
		if g.in_bounds(c) and not g.blocks(c) and not w.perception.visible.has(c):
			if g.reachable_set(g.cell_of(w.player.pos)).has(c):
				return g.center(c)
	return null

func _on_stance(d: Dictionary) -> void:
	if not w.data.has("snake") or not hunter_factory.is_valid():
		return
	if d["stance"] != StanceClassifier.RETREAT or _snake_cool > 0.0:
		return
	var p = cell_behind(Tuning.i("director.snake_min_cells", 6), Tuning.i("director.snake_max_cells", 10))
	if p == null:
		return
	var slot: Dictionary = w.level.slot_at_cell(w.level.grid.cell_of(p))
	if slot.is_empty() or not spend(slot["index"], Tuning.f("director.hunter_cost", 0.7)):
		return
	_snake_cool = float(w.data["snake"].get("cooldown", 4.0))
	var e: Entity = hunter_factory.call(p)
	w.spawn(e)
	Bus.emit(&"snake_spawn", {"id": e.id, "realm": w.realm_id})

func debug_lines() -> Array:
	var low := 1.0
	for k in trust:
		low = minf(low, trust[k])
	return ["director: frustration %d  min trust %.2f" % [frustration, low]]
