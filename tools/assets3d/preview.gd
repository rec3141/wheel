extends Node3D
## Temporary material preview (not part of the game): every lock material on a sphere under
## one HDRI. Run through tools/assets3d/preview.sh, which renders each HDRI and builds a sheet.
##   godot --path . --rendering-driver vulkan res://tools/assets3d/preview.tscn -- --hdri sky_clear --out x.png

var out := ""
var frames := 90
var hdri := "sky_clear"
var check_sun := false
## Turn the sky so its sun sits behind the camera, to the right (front-lit spheres).
var sun_az := 150.0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		match args[i]:
			"--hdri": hdri = args[i + 1]
			"--out": out = args[i + 1]
			"--frames": frames = int(args[i + 1])
			"--sun-az": sun_az = float(args[i + 1])
	check_sun = args.has("--check-sun")
	var sun = Assets3D.entry(hdri).get("params", {}).get("sun")
	var yaw := 0.0
	if sun is Dictionary:
		yaw = float(sun["azimuth_deg"]) - sun_az   # Basis(UP, yaw) lowers the azimuth by yaw
	var env := WorldEnvironment.new()
	env.environment = Assets3D.environment(hdri, {"sky_yaw_deg": yaw})
	add_child(env)
	if check_sun:
		_sun_check(yaw)
		return
	var mats := Assets3D.ids("material")
	var cols := 6
	for i in range(mats.size()):
		var id: String = mats[i]
		var x := (i % cols - (cols - 1) * 0.5) * 1.15
		var y := (1 - i / cols) * 1.25 - 0.55
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 96
		s.rings = 48
		mi.mesh = s
		mi.material_override = Assets3D.material(id, {"uv_scale": [2, 1, 1]})
		mi.position = Vector3(x, y, 0)
		mi.rotation_degrees.y = -30
		add_child(mi)
		var l := Label3D.new()
		l.text = id + (" (fallback)" if Assets3D.is_fallback(mi.material_override) else "")
		l.font_size = 22
		l.pixel_size = 0.004
		l.outline_size = 6
		l.position = Vector3(x, y - 0.6, 0.3)
		add_child(l)
	var label := Label3D.new()
	label.text = hdri
	label.font_size = 32
	label.pixel_size = 0.004
	label.outline_size = 8
	label.position = Vector3(-2.75, 1.22, 0.3)
	add_child(label)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.1, 8.3)
	cam.fov = 30
	add_child(cam)
	cam.make_current()

## Alignment check: a chrome sphere shows where the HDRI sun is; the white sphere and its
## shadow show where sun_light() points. They must agree.
func _sun_check(yaw: float) -> void:
	var light := Assets3D.sun_light(hdri, {"sky_yaw_deg": yaw})
	if light != null:
		add_child(light)
	for k in range(2):
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		mi.mesh = s
		var m := StandardMaterial3D.new()
		m.metallic = 1.0 if k == 0 else 0.0
		m.roughness = 0.02 if k == 0 else 1.0
		m.albedo_color = Color(0.5, 0.5, 0.5)
		mi.material_override = m
		mi.position = Vector3(-0.8 + 1.6 * k, 0.5, 0)
		add_child(mi)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.3, 0.3)
	floor_mi.material_override = fm
	add_child(floor_mi)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 3.6)
	cam.rotation_degrees.x = -18
	add_child(cam)
	cam.make_current()

func _process(_d: float) -> void:
	frames -= 1
	if frames == 0:
		var img := get_viewport().get_texture().get_image()
		if out != "":
			img.save_png(out)
			print("saved ", out)
		get_tree().quit()
