class_name Entity
extends RefCounted
## Anything in the world the player can relate to: a salient. Behaviour
## subclasses live in core/kit/ (Pursuer, Bystander, Lure) and in realm
## scripts. Entities are pure sim; the renderer draws `sprite` as a
## billboard at `pos` and reads `view` hints.

static var _next_id := 1

var id: int
var kind: StringName = &"thing"   ## pursuer | bystander | lure | light | door | echo | pickup | thing
var archetype: StringName = &""   ## finer type for tables: demon, messenger, figure, archway...
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var radius := 0.4
var alive := true
var salient := true               ## included in perception and stance
## True for things that draw the player in and pull away (lures, receding
## archways). Closing on them counts as Pursue rather than Charge.
var lures := false
var needs_help := false           ## Tend applies
var hp := 1.0
var tags: Array = []
var state: Dictionary = {}
## View hints, read by the renderer only.
var sprite: StringName = &"default"
var tint := Color.WHITE
var scale := 1.0
var alpha := 1.0
var sprite_level := 0             ## resolution step (Preta sharpening)
var height := 0.0                 ## metres above floor for the sprite base
var hidden := false               ## not drawn (e.g. bat-only outline)

func _init() -> void:
	id = _next_id
	_next_id += 1

## Called once when added to the world.
func spawned(_w: World) -> void:
	pass

## Called every sim tick.
func tick(_w: World, _dt: float) -> void:
	pass

## A realm or rule decided this entity was struck by the player.
func hit(_w: World, _amount: float) -> void:
	pass

## The player tended this entity (interact while Tend applies).
func tended(_w: World) -> void:
	pass

## Override to make something imperceptible to the current body (the bat
## perceives only what its click revealed, etc.). Default: visible.
func hidden_from_player(_w: World) -> bool:
	return false

func kill() -> void:
	alive = false

func debug_label() -> String:
	return "%s#%d" % [archetype if archetype != &"" else kind, id]
