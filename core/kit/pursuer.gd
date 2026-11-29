class_name Pursuer
extends Entity
## Approaches on a weaving path, strikes when close, dissolves under Hold.
## Reskinned as demon, hunter, predator, asura soldier, Mara's army.
## The realm decides whether a strike lands (usually from the stance
## majority) by subscribing to "strike"; this class only asks.
##
## state keys: dissolving (0..1), cooldown

var speed := 2.6
var weave_amp := 1.1          ## metres of lateral sway
var weave_hz := 0.45
var strike_range := 1.4
var strike_interval := 1.1
var hold_to_dissolve := 0.8   ## seconds of Hold; <= 0 disables
var dissolve_time := 0.6
var damage := 12.0
var repath_every := 0.5
var _path: Array[Vector2i] = []
var _repath := 0.0
var _phase := 0.0

func _init() -> void:
	super()
	kind = &"pursuer"
	archetype = &"demon"
	sprite = &"demon"

func spawned(w: World) -> void:
	_phase = w.rng.randf() * TAU
	state["cooldown"] = 0.5
	state["dissolving"] = 0.0

func tick(w: World, dt: float) -> void:
	if state["dissolving"] > 0.0:
		state["dissolving"] += dt / dissolve_time
		alpha = clampf(1.0 - state["dissolving"], 0.0, 1.0)
		if state["dissolving"] >= 1.0:
			Bus.emit(&"dissolved", {"id": id, "kind": kind, "archetype": archetype, "realm": w.realm_id})
			kill()
		return
	if hold_to_dissolve > 0.0 and w.stance.current(id) == StanceClassifier.HOLD \
			and w.stance.held_for(id, w.time) >= hold_to_dissolve:
		dissolve(w)
		return
	var g: Grid = w.level.grid
	var to_p: Vector2 = w.player.pos - pos
	var d := to_p.length()
	state["cooldown"] = maxf(0.0, state["cooldown"] - dt)
	if d <= strike_range:
		vel = Vector2.ZERO
		if state["cooldown"] <= 0.0:
			state["cooldown"] = strike_interval
			Bus.emit(&"strike", {"id": id, "kind": kind, "archetype": archetype, "damage": damage, "realm": w.realm_id})
		return
	var target: Vector2 = w.player.pos
	if not g.line_of_sight(pos, w.player.pos):
		_repath -= dt
		if _repath <= 0.0 or _path.is_empty():
			_repath = repath_every
			_path = g.path(g.cell_of(pos), g.cell_of(w.player.pos))
			if _path.size() > 0:
				_path.pop_front()
		if _path.size() > 0:
			target = g.center(_path[0])
			if pos.distance_to(target) < 0.4:
				_path.pop_front()
	var dir := (target - pos).normalized()
	_phase += dt * weave_hz * TAU
	var side := Vector2(-dir.y, dir.x) * cos(_phase) * weave_amp * weave_hz * TAU
	vel = dir * speed + side
	pos = g.move_circle(pos, vel * dt, radius)

func dissolve(w: World) -> void:
	if state["dissolving"] > 0.0:
		return
	state["dissolving"] = 0.001
	salient = true
	Bus.emit(&"dissolving", {"id": id, "kind": kind, "archetype": archetype, "realm": w.realm_id})

func is_dissolving() -> bool:
	return state.get("dissolving", 0.0) > 0.0

func hit(w: World, amount: float) -> void:
	if is_dissolving():
		return
	hp -= amount
	if hp <= 0.0:
		Bus.emit(&"killed", {"id": id, "kind": kind, "archetype": archetype, "pos": pos, "realm": w.realm_id})
		kill()
