class_name T
extends RefCounted
## Test helpers: build worlds and drive them with scripted input.

var runner

func check(cond: bool, msg: String) -> void:
	if not cond:
		runner.fail(msg)

func eq(a, b, msg: String) -> void:
	if a != b:
		runner.fail("%s (got %s, want %s)" % [msg, str(a), str(b)])

func world(realm: StringName = &"sandbox", seed_value := 7) -> World:
	var ctx := Game.begin_life(realm)
	return World.new(realm, seed_value, ctx)

## Run `seconds` of sim feeding `f(t) -> InputFrame` (or a fixed InputFrame).
func run(w: World, seconds: float, f) -> void:
	var n := int(round(seconds / w.dt))
	for i in range(n):
		var inp: InputFrame = f.call(w.time) if f is Callable else (f if f != null else InputFrame.new())
		w.tick(inp)

## Small alternating look corrections: a live player holding still.
static func alive_still(t: float) -> InputFrame:
	return InputFrame.make(Vector2.ZERO, 0.002 * (1.0 if int(t * 10) % 2 == 0 else -1.0))

## Aim the player straight at an entity.
static func face(w: World, e: Entity) -> void:
	var d := e.pos - w.player.pos
	w.player.yaw = atan2(d.y, d.x)

## Remove every entity (clean slate for focused tests).
static func clear(w: World) -> void:
	for e in w.entities:
		e.alive = false
	w.entities.clear()

## An open stretch: returns two floor positions `cells` apart in a straight
## line with clear sight, searching the level.
static func open_line(w: World, cells := 4) -> Array:
	var g := w.level.grid
	for y in range(g.height):
		for x in range(g.width - cells):
			var ok := true
			for k in range(cells + 1):
				if g.blocks(Vector2i(x + k, y)):
					ok = false
					break
			if ok:
				return [g.center(Vector2i(x, y)), g.center(Vector2i(x + cells, y))]
	return []
