extends SceneTree
var vp: SubViewport
var n := 0
func _init() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(8, 8)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(10, 10)
	mi.mesh = q
	mi.position = Vector3(0, 0, -2)
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded; uniform float v = 0.5; void fragment(){ ALBEDO = vec3(v, 0.25, 0.75); }"
	m.shader = sh
	mi.material_override = m
	vp.add_child(mi)
func _process(_d: float) -> bool:
	n += 1
	if n == 5:
		var img := vp.get_texture().get_image()
		print("fmt ", img.get_format(), " px ", img.get_pixel(4, 4))
		quit()
	return false
