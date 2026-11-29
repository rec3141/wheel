class_name PlayerState
extends RefCounted
## Player kinematics. Yaw-only look. yaw = 0 faces +x; increasing yaw turns
## right (toward +z). Positions are metres on the grid plane.

var pos := Vector2.ZERO
var yaw := 0.0
var vel := Vector2.ZERO       ## metres/second, actual (after collision)
var hp := 100.0
var max_hp := 100.0
var radius := 0.3
var alive := true
## Realm movement profile; realms and animal bodies change these.
var walk_speed := 4.0
var sprint_speed := 6.5
var speed_scale := 1.0
## Extra steering added to movement each tick (moth's pull toward light).
var steer := Vector2.ZERO
var input_locked := false

func _init() -> void:
	walk_speed = Tuning.f("player.walk_speed", 4.0)
	sprint_speed = Tuning.f("player.sprint_speed", 6.5)
	radius = Tuning.f("player.radius", 0.3)
	max_hp = Tuning.f("player.max_hp", 100.0)
	hp = max_hp

func forward() -> Vector2:
	return Vector2(cos(yaw), sin(yaw))

func right() -> Vector2:
	return Vector2(-sin(yaw), cos(yaw))

## Signed angle from the crosshair to world point p, radians (+ = right).
func angle_to(p: Vector2) -> float:
	var d := p - pos
	return wrapf(atan2(d.y, d.x) - yaw, -PI, PI)

func apply(inp: InputFrame, grid: Grid, dt: float) -> void:
	if not alive:
		vel = Vector2.ZERO
		return
	var mv := inp.move if not input_locked else Vector2.ZERO
	var dz := Tuning.f("player.deadzone", 0.22)
	if mv.length() < dz:
		mv = Vector2.ZERO
	if not input_locked:
		yaw = wrapf(yaw + inp.look, -PI, PI)
	var spd := (sprint_speed if inp.sprint else walk_speed) * speed_scale
	var want := (forward() * mv.y + right() * mv.x) * spd + steer
	var before := pos
	pos = grid.move_circle(pos, want * dt, radius)
	vel = (pos - before) / dt

func damage(amount: float) -> void:
	if not alive:
		return
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0:
		alive = false

func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
