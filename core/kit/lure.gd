class_name Lure
extends Entity
## Drifts around an anchor, sharpens with dwell (sprite_level 0..3, the last
## being plain wall), recedes under Pursue.

var anchor := Vector2.ZERO
var drift_amp := 0.5
var drift_hz := 0.2
var recede_speed := 3.0
var dwell_levels := [0.0, 1.0, 2.5, 4.0]   ## seconds of gaze per sharpen step
var max_recede := 12.0
var _phase := 0.0
var _receded := 0.0

func _init() -> void:
	super()
	kind = &"lure"
	archetype = &"figure"
	sprite = &"lure"
	lures = true

func spawned(w: World) -> void:
	anchor = pos
	_phase = w.rng.randf() * TAU

func tick(w: World, dt: float) -> void:
	_phase += dt * drift_hz * TAU
	var st: StringName = w.stance.current(id)
	if st == StanceClassifier.PURSUE and _receded < max_recede:
		var away: Vector2 = (pos - w.player.pos).normalized()
		var before := anchor
		anchor = w.level.grid.move_circle(anchor, away * recede_speed * dt, radius)
		_receded += before.distance_to(anchor)
	var off := Vector2(cos(_phase), sin(_phase * 1.3)) * drift_amp
	pos = w.level.grid.move_circle(pos, (anchor + off) - pos, radius)
	var gaze: float = w.perception.info.get(id, {}).get("gaze_time", 0.0)
	var lvl := 0
	for i in range(dwell_levels.size()):
		if gaze >= dwell_levels[i]:
			lvl = i
	sprite_level = lvl
