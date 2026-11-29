class_name W3DActor
extends Node3D
## Base for 3D stand-ins of entities on the free-3D tier. The view creates one
## per live entity (by archetype, then kind, then "*" in the scene spec's
## "actors" table), calls setup once and sync every frame. Actors read the
## entity only (pos, vel, height, scale, tint, alpha, hidden, sprite,
## sprite_level, state) and never write to it.

var e: Entity
var view

func setup(v, ent: Entity) -> void:
	view = v
	e = ent

func sync(_v, ent: Entity, _dt: float) -> void:
	visible = not ent.hidden and ent.alpha > 0.01
	position = Vector3(ent.pos.x, ent.height, ent.pos.y)

## No cast shadows on anything in the god realm except as decay.
static func no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		no_shadow(c)
