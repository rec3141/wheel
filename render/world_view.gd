class_name WorldView
extends Node3D
## Draws a World. Reads it only. One mesh per level slot (rebuilt when the
## Pig swaps it or a door changes), one billboard per entity, one camera.

var w: World
var profile: Dictionary
var camera: Camera3D
var _slot_mesh: Dictionary = {}     ## slot index -> MeshInstance3D
var _sprites: Dictionary = {}       ## entity id -> MeshInstance3D
var _mats: Dictionary = {}          ## "wall" | "floor" | "ceil" | "door" -> ShaderMaterial
var _shimmer: Dictionary = {}       ## slot index -> ShaderMaterial set (swapped slots)
const WORLD_SHADER := preload("res://render/world.gdshader")
const BILLBOARD_SHADER := preload("res://render/billboard.gdshader")
var eye_height := 1.15
var wall_h := 2.4

func setup(world: World) -> void:
	w = world
	profile = w.data.get("profile", {})
	wall_h = Tuning.f("grid.wall_height", 2.4)
	eye_height = float(profile.get("eye_height", 1.15))
	for c in get_children():
		c.queue_free()
	_slot_mesh.clear()
	_sprites.clear()
	camera = Camera3D.new()
	camera.fov = float(profile.get("fov_deg", 75.0)) * 0.75  # vertical fov for 16:9
	camera.near = 0.05
	camera.far = 200.0
	add_child(camera)
	camera.current = true
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = _fog_color()
	env.environment = e
	add_child(env)
	var set_name := String(profile.get("textures", "grey"))
	for part in ["wall", "floor", "ceil", "door"]:
		_mats[part] = _make_mat(Assets.surface(set_name, part))
	for s in w.level.slots:
		_build_slot(s)
	Bus.subscribe(&"chunk_swapped", _on_swap)
	Bus.subscribe(&"door_changed", _on_door)
	sync(0.0)

func teardown() -> void:
	Bus.clear_owner(self)

func _fog_color() -> Color:
	return Color(String(profile.get("fog", {}).get("color", "#000000")))

func _make_mat(t: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WORLD_SHADER
	m.set_shader_parameter("albedo", t)
	_apply_fog(m)
	return m

func _apply_fog(m: ShaderMaterial) -> void:
	var fog: Dictionary = profile.get("fog", {})
	m.set_shader_parameter("fog_color", _fog_color())
	m.set_shader_parameter("fog_start", float(fog.get("start", 4.0)))
	m.set_shader_parameter("fog_end", float(fog.get("end", 30.0)))
	m.set_shader_parameter("light", float(profile.get("light", 1.0)))

func _build_slot(s: Dictionary) -> void:
	if _slot_mesh.has(s["index"]):
		_slot_mesh[s["index"]].queue_free()
	var g := w.level.grid
	var cs := g.cell_size
	var tools := {}
	for part in ["wall", "floor", "ceil", "door"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[part] = st
	var counts := {"wall": 0, "floor": 0, "ceil": 0, "door": 0}
	for c in s["cells"]:
		if g.blocks(c):
			continue
		var x0: float = c.x * cs
		var z0: float = c.y * cs
		_quad(tools["floor"], Vector3(x0, 0, z0), Vector3(x0 + cs, 0, z0), Vector3(x0 + cs, 0, z0 + cs), Vector3(x0, 0, z0 + cs), Vector2(1, 1))
		_quad(tools["ceil"], Vector3(x0, wall_h, z0 + cs), Vector3(x0 + cs, wall_h, z0 + cs), Vector3(x0 + cs, wall_h, z0), Vector3(x0, wall_h, z0), Vector2(1, 1))
		counts["floor"] += 1
		counts["ceil"] += 1
		# wall faces toward each blocking neighbour, facing into this cell
		var faces := [
			[Vector2i(0, -1), Vector3(x0 + cs, 0, z0), Vector3(x0, 0, z0)],
			[Vector2i(0, 1), Vector3(x0, 0, z0 + cs), Vector3(x0 + cs, 0, z0 + cs)],
			[Vector2i(-1, 0), Vector3(x0, 0, z0), Vector3(x0, 0, z0 + cs)],
			[Vector2i(1, 0), Vector3(x0 + cs, 0, z0 + cs), Vector3(x0 + cs, 0, z0)],
		]
		for f in faces:
			var n: Vector2i = c + f[0]
			if g.blocks(n):
				var part := "door" if g.get_cell(n) == Grid.DOOR else "wall"
				var a: Vector3 = f[1]
				var b: Vector3 = f[2]
				_quad(tools[part], a + Vector3(0, wall_h, 0), b + Vector3(0, wall_h, 0), b, a, Vector2(1, wall_h / cs))
				counts[part] += 1
	var mesh := ArrayMesh.new()
	for part in ["wall", "floor", "ceil", "door"]:
		if counts[part] == 0:
			continue
		tools[part].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mats[part])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	_slot_mesh[s["index"]] = mi

## Quad a-b-c-d (clockwise seen from the front); uv_scale repeats the texture.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv_scale: Vector2) -> void:
	var uvs := [Vector2(0, 0), Vector2(uv_scale.x, 0), Vector2(uv_scale.x, uv_scale.y), Vector2(0, uv_scale.y)]
	var vs := [a, b, c, d]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[i])
		st.add_vertex(vs[i])

func _on_swap(d: Dictionary) -> void:
	var s: Dictionary = w.level.slots[d["index"]]
	_build_slot(s)

func _on_door(_d: Dictionary) -> void:
	for s in w.level.slots:
		_build_slot(s)

func _sprite_node(e: Entity) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = BILLBOARD_SHADER
	_apply_fog(m)
	mi.material_override = m
	mi.extra_cull_margin = 4.0
	add_child(mi)
	return mi

func sync(_delta: float) -> void:
	if w == null:
		return
	var p := w.player
	camera.position = Vector3(p.pos.x, eye_height, p.pos.y)
	camera.rotation = Vector3(0, -p.yaw - PI * 0.5, 0)
	var live := {}
	for e in w.entities:
		if not e.alive:
			continue
		live[e.id] = true
		var mi: MeshInstance3D = _sprites.get(e.id)
		if mi == null:
			mi = _sprite_node(e)
			_sprites[e.id] = mi
		mi.visible = not e.hidden
		var tex := Assets.sprite(String(e.sprite), e.sprite_level)
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter("albedo", tex)
		m.set_shader_parameter("tint", e.tint)
		m.set_shader_parameter("alpha", e.alpha)
		m.set_shader_parameter("glow", float(e.state.get("glow", 0.0)))
		var aspect := float(tex.get_width()) / maxf(1.0, tex.get_height())
		var h: float = 1.6 * e.scale
		m.set_shader_parameter("size", Vector2(h * aspect, h))
		mi.position = Vector3(e.pos.x, e.height, e.pos.y)
	for id in _sprites.keys():
		if not live.has(id):
			_sprites[id].queue_free()
			_sprites.erase(id)
	# TODO(render): seam shimmer on slots swapped within pig.telegraph_seconds
	# (world.gdshader has a `shimmer` uniform; needs per-slot materials).
