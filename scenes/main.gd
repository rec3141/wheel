extends Node
## Boots a run and hands lives to World + WorldView. Ticks the sim at 60 Hz
## in _physics_process; draws in _process.
##
## Command line (after --): --realm <id> to start in a realm, --seed <n>.

var pipeline: Pipeline
var hud: Hud
var overlay: DebugOverlay
var reader: InputReader
var world: World
var _over := false

func _ready() -> void:
	reader = InputReader.new()
	add_child(reader)
	pipeline = Pipeline.new()
	add_child(pipeline)
	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Hud.new()
	ui.add_child(hud)
	overlay = DebugOverlay.new()
	ui.add_child(overlay)
	var args := _args()
	# Touch layer: phones in landscape (or --touch 1 to preview on desktop).
	var touch := TouchControls.new()
	touch.visible = DisplayServer.is_touchscreen_available() or args.has("touch")
	touch.overlay_toggled.connect(func(): overlay.visible = not overlay.visible)
	ui.add_child(touch)
	reader.touch = touch
	Game.new_run(int(args.get("seed", -1)))
	start_life(StringName(args.get("realm", Game.start_realm())))
	if args.has("yaw"):
		world.player.yaw = deg_to_rad(float(args["yaw"]))
	# Debug: --spawn a,b,c places those sprites in a row in front of the player.
	if args.has("spawn"):
		var names: PackedStringArray = String(args["spawn"]).split(",")
		for i in range(names.size()):
			var e := Entity.new()
			e.sprite = StringName(names[i])
			e.salient = false
			var off := (float(i) - (names.size() - 1) * 0.5) * 1.6
			e.pos = world.player.pos + world.player.forward() * 4.0 + world.player.right() * off
			world.spawn(e)

func _args() -> Dictionary:
	var out := {}
	var a := OS.get_cmdline_user_args()
	for i in range(a.size() - 1):
		if a[i].begins_with("--"):
			out[a[i].substr(2)] = a[i + 1]
	return out

func start_life(id: StringName) -> void:
	if world:
		pipeline.view.teardown()
		world.teardown()
	var ctx := Game.begin_life(id)
	world = World.new(id, Game.life_seed(), ctx)
	pipeline.apply_profile(world.data.get("profile", {}))
	pipeline.view.setup(world)
	hud.w = world
	overlay.w = world
	Bus.emit(&"life_presented", {"realm": id})

func _physics_process(dt: float) -> void:
	if world == null or _over:
		return
	world.tick(reader.sample(dt))
	if world.ended:
		var next := Game.after_life(world.end_info)
		Game.save()
		if next == &"":
			_over = true
			Bus.emit(&"run_over", {})
			return
		start_life(next)

var _frames := 0

func _process(delta: float) -> void:
	if world:
		pipeline.view.sync(delta)
	_frames += 1
	# Capture for tools/shot.sh: --shot <png> [--frames N] [--yaw deg]
	var a := _args()
	if a.has("shot") and _frames == int(a.get("frames", 30)):
		get_viewport().get_texture().get_image().save_png(a["shot"])
		if a.has("raw"):
			pipeline.viewport.get_texture().get_image().save_png(a["raw"])
			print("pipeline size ", pipeline.size, " screen ", pipeline.screen.size)
		get_tree().quit()
