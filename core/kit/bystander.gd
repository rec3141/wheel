class_name Bystander
extends Entity
## Walks a waypoint loop; can enter a needs-help state; completes on Tend.
## Reskinned as messenger, creature in trouble, protected person,
## inhabitant, renunciant.

var waypoints: Array = []      ## Array[Vector2]
var speed := 1.2
var pause := 1.0
var _wp := 0
var _wait := 0.0
var helped := false

func _init() -> void:
	super()
	kind = &"bystander"
	archetype = &"messenger"
	sprite = &"bystander"

func set_need(on: bool) -> void:
	needs_help = on

func tick(w: World, dt: float) -> void:
	if needs_help or waypoints.is_empty():
		vel = Vector2.ZERO
		return
	if _wait > 0.0:
		_wait -= dt
		return
	var target: Vector2 = waypoints[_wp]
	var to := target - pos
	if to.length() < 0.2:
		_wp = (_wp + 1) % waypoints.size()
		_wait = pause
		return
	vel = to.normalized() * speed
	pos = w.level.grid.move_circle(pos, vel * dt, radius)

func tended(w: World) -> void:
	if not needs_help:
		return
	needs_help = false
	helped = true
	Bus.emit(&"helped", {"id": id, "kind": kind, "archetype": archetype, "realm": w.realm_id})
