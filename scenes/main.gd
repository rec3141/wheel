extends Node
## Boots a run and hands lives to World + WorldView. Ticks the sim at 60 Hz
## in _physics_process; draws in _process.
##
## Command line (after --): --realm <id> to start in a realm, --seed <n>.
## Render tools (tools/shot.sh): --profile <name> swaps the realm's render
## profile for a preset (data/render/presets.json, or another realm's id),
## --flag key=value sets Game.flags[key] (e.g. animals_body=bat),
## --tune path=value overrides Tuning (e.g. accessibility.reduced_motion=true),
## --script "look=0.01,move=0:1,20:action,30-90:interact" scripts the input.

var pipeline: Pipeline
var hud: Hud
var overlay: DebugOverlay
var reader: InputReader
var world: World
var _over := false
var _script: InputScript
var retry_prompt: RetryPrompt
var audio: AudioDirector
var dev_menu: DevMenu
var weaver: Weaver
var weaver_settings: WeaverSettings

func _ready() -> void:
	reader = InputReader.new()
	add_child(reader)
	pipeline = Pipeline.new()
	add_child(pipeline)
	audio = AudioDirector.new()   # audio/: listens on the Bus, reads world + pipeline
	audio.main = self
	add_child(audio)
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
	retry_prompt = RetryPrompt.new()
	ui.add_child(retry_prompt)
	retry_prompt.chosen.connect(_on_retry_choice)
	ui.add_child(PauseMenu.new())
	ui.add_child(BodyCard.new())
	dev_menu = DevMenu.new()
	dev_menu.main = self
	dev_menu.enabled = bool(Tuning.v("dev.enabled", false)) if not args.has("dev") else String(args["dev"]) != "0"
	ui.add_child(dev_menu)
	touch.dev_enabled = dev_menu.enabled
	touch.dev_toggled.connect(func(): dev_menu.toggle(); touch.visible = not dev_menu.visible)
	dev_menu.closed.connect(func(): touch.visible = DisplayServer.is_touchscreen_available() or args.has("touch"))
	# The Weaver (weaver/weaver.gd): optional BYOK agent; F9, pause menu W, or touch WEAVER.
	weaver = Weaver.new()
	add_child(weaver)
	weaver_settings = WeaverSettings.new()
	weaver_settings.weaver = weaver
	ui.add_child(weaver_settings)
	touch.weaver_toggled.connect(weaver_settings.toggle)
	if args.has("weaver_ui"):
		if String(args["weaver_ui"]) == "demo":   # screenshots: mock on, one mock request (not saved)
			weaver.settings["enabled"] = true
			weaver.settings["mock"] = true
			weaver.request_author.call_deferred(["hell"])
		weaver_settings.open.call_deferred(not args.has("shot"))
	if args.has("shot") and not args.has("overlay"):
		overlay.visible = false
	if args.has("nohud"):   # tools: clean frames for hero shots (tools/heaven_shots.sh)
		hud.visible = false
	_script = InputScript.parse(String(args.get("script", "")))
	if args.has("tune"):
		for kv in String(args["tune"]).split(","):
			var parts := kv.split("=")
			if parts.size() == 2:
				Tuning.set_override(parts[0], str_to_var(parts[1]))
	# Resume a saved run (at the start of the life it was quit in, same seed)
	# unless a realm or seed was asked for (or --new 1). Screenshots never save.
	Game.autosave = not args.has("shot")
	var first: StringName = &""
	if Game.autosave and not args.has("realm") and not args.has("seed") and not args.has("new"):
		first = Game.load_save()
	if first == &"":
		Game.new_run(int(args.get("seed", -1)))
		first = StringName(args.get("realm", Game.start_realm()))
		if args.has("flag"):
			for kv in String(args["flag"]).split(","):
				var parts := kv.split("=")
				if parts.size() == 2:
					Game.flags[parts[0]] = parts[1]
	start_life(first)
	if args.has("devmenu"):
		dev_menu.open()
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

var _argv := {}
var _argv_ready := false

## Command-line args after --, plus the page's ?key=value query in a web build
## (e.g. https://.../wheel/?realm=gods&dev=1).
func _args() -> Dictionary:
	if _argv_ready:
		return _argv
	_argv_ready = true
	var a := OS.get_cmdline_user_args()
	for i in range(a.size() - 1):
		if a[i].begins_with("--"):
			_argv[a[i].substr(2)] = a[i + 1]
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		if q is String and q.length() > 1:
			for kv in q.substr(1).split("&"):
				var parts: PackedStringArray = kv.split("=")
				if parts.size() == 2:
					_argv[parts[0].uri_decode()] = parts[1].uri_decode()
	return _argv

func start_life(id: StringName) -> void:
	if world:
		pipeline.view.teardown()
		world.teardown()
	var ctx := Game.begin_life(id)
	world = World.new(id, Game.life_seed(), ctx)
	if _args().has("profile"):
		world.data["profile"] = RenderPresets.profile(String(_args()["profile"]), world.data.get("profile", {}))
	pipeline.apply_profile(world.data.get("profile", {}))
	pipeline.view.setup(world)
	hud.w = world
	overlay.w = world
	Bus.emit(&"life_presented", {"realm": id})

func _physics_process(dt: float) -> void:
	if world == null or _over or retry_prompt.visible or dev_menu.visible:
		return
	world.tick(_script.frame(world.tick_count) if _script else reader.sample(dt))
	if world.ended:
		# After a death: return to the same life for merit, or let go.
		if Game.retry_options(world.end_info).has("return") and _script == null:
			retry_prompt.open(Game.retry_options(world.end_info), Game.retry_cost(), Game.karma.merit)
			return
		_continue(Game.after_life(world.end_info))

func _on_retry_choice(option: String) -> void:
	if world == null or not world.ended:
		return
	var again := Game.retry(world.end_info) if option == "return" else &""
	if again != &"":
		start_life(again)
	else:
		_continue(Game.after_life(world.end_info))

func _continue(next: StringName) -> void:
	if next == &"":
		_over = true
		Game.clear_save()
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
