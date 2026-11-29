extends Node3D
## Temporary material preview (not part of the game): every lock material on a sphere under
## one HDRI. Run through tools/assets3d/preview.sh, which renders each HDRI and builds a sheet.
##   godot --path . --rendering-driver vulkan res://tools/assets3d/preview.tscn -- --hdri sky_clear --out x.png

var out := ""
var frames := 90
var hdri := "sky_clear"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		match args[i]:
			"--hdri": hdri = args[i + 1]
			"--out": out = args[i + 1]
			"--frames": frames = int(args[i + 1])
	var env := WorldEnvironment.new()
	env.environment = Assets3D.environment(hdri)
	add_child(env)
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
	label.position = Vector3(-3.3, 1.55, 0.3)
	add_child(label)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.1, 4.3)
	cam.fov = 55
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
