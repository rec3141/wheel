class_name Pickup
extends Entity
## Something lying in the world that the player takes by walking over it
## (a healing potion...). Emits "picked_up"; heals if `heal` > 0. Realms
## that give pickups other meanings (hungry ghosts) listen for the event.

var heal := 0.0
var reach := 0.8

func _init() -> void:
	super()
	kind = &"pickup"
	archetype = &"health"
	sprite = &"potion_health"
	salient = true
	scale = 0.45

func tick(w: World, _dt: float) -> void:
	if w.player.alive and w.player.pos.distance_to(pos) <= reach:
		if heal > 0.0:
			w.player.heal(heal)
		Bus.emit(&"picked_up", {"id": id, "kind": kind, "archetype": archetype, "heal": heal, "realm": w.realm_id, "source": state.get("source", "")})
		kill()
