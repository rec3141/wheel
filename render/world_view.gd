class_name WorldView
extends Node3D
## Draws a World. Reads it only. One mesh per level slot (rebuilt when the
## Pig swaps it or a door changes), one billboard per entity, one camera.
##
## Profile-driven extras (see render/pipeline.gd for the profile keys):
##  - "echo" in post: every surface writes depth + class (bat).
##  - "scent" in post: ribbons along entity.state.trail (dog).
##  - dynamic_lights: entities with state.light > 0 light nearby surfaces (moth).
##  - seam shimmer on slots the Pig swapped within pig.telegraph_seconds,
##    using per-slot material copies.
##  - set_melt(): walls, then shapes, fade (god realm).
## Entity view hints read here: sprite, sprite_level, tint, alpha, scale,
## height, hidden, state.glow, state.mark (bat outline colour),
## state.light (lamp intensity), state.trail / state.scent (dog).

var w: World
var profile: Dictionary
var camera: Camera3D
var _slot_mesh: Dictionary = {}     ## slot index -> MeshInstance3D
var _sprites: Dictionary = {}       ## entity id -> MeshInstance3D
var _mats: Dictionary = {}          ## "wall" | "floor" | "ceil" | "door" -> ShaderMaterial
var _shimmer: Dictionary = {}       ## slot index -> {part -> ShaderMaterial} (swapped slots)
const WORLD_SHADER := preload("res://render/world.gdshader")
const BILLBOARD_SHADER := preload("res://render/billboard.gdshader")
const SCENT_SHADER := preload("res://render/scent.gdshader")
var eye_height := 1.15
var wall_h := 2.4
var _echo := false
var _scent: MeshInstance3D
var _scent_mesh: ImmediateMesh
var _scent_mat: ShaderMaterial
var _lights := false
var _time := 0.0
var _wall_fade := 0.0
var _shape_fade := 0.0
var _wall_fade_target := 0.0
var _shape_fade_target := 0.0
var _light_mul := 1.0

func setup(world: World) -> void:
	w = world
	profile = w.data.get("profile", {})
	wall_h = Tuning.f("grid.wall_height", 2.4)
	eye_height = float(profile.get("eye_height", 1.15))
	for c in get_children():
		c.queue_free()
	_slot_mesh.clear()
	_sprites.clear()
	_shimmer.clear()
	var post: Array = profile.get("post", [])
	_echo = post.has("echo")
	_lights = bool(profile.get("dynamic_lights", false))
	_wall_fade = 0.0
	_shape_fade = 0.0
	_wall_fade_target = 0.0
	_shape_fade_target = 0.0
	_light_mul = 1.0
	camera = Camera3D.new()
	camera.fov = float(profile.get("fov_deg", 75.0)) * 0.75  # vertical fov for 16:9
	camera.near = 0.05
	camera.far = 200.0
	add_child(camera)
	camera.current = true
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK if _echo else _fog_color()
	env.environment = e
	add_child(env)
	var set_name := String(profile.get("textures", "grey"))
	for part in ["wall", "floor", "ceil", "door"]:
		_mats[part] = _make_mat(Assets.surface(set_name, part))
		if _echo and part == "door":
			_mats[part].set_shader_parameter("cls", 5.0)
	_scent = null
	if post.has("scent"):
		_scent_mesh = ImmediateMesh.new()
		_scent = MeshInstance3D.new()
		_scent.mesh = _scent_mesh
		_scent.extra_cull_margin = 16384.0
		_scent_mat = ShaderMaterial.new()
		_scent_mat.shader = SCENT_SHADER
		_scent_mat.set_shader_parameter("strength", Tuning.f("render.scent_strength", 1.0))
		add_child(_scent)
	for s in w.level.slots:
		_build_slot(s)
	Bus.subscribe(&"chunk_swapped", _on_swap)
	Bus.subscribe(&"door_changed", _on_door)
	Bus.subscribe(&"level_changed", _on_level_changed)
	Bus.subscribe(&"light", _on_light)
	sync(0.0)

func teardown() -> void:
	Bus.clear_owner(self)

func _fog_color() -> Color:
	return Color(String(profile.get("fog", {}).get("color", "#000000")))

## Higher realms sample their art smoothly (mipmapped, anisotropic) instead of
## nearest-neighbour: profile "filter": "smooth". Part of the resolution ladder.
func smooth() -> bool:
	return String(profile.get("filter", "")) == "smooth"

static var _smooth_shaders: Dictionary = {}

static func smooth_variant(base: Shader) -> Shader:
	if not _smooth_shaders.has(base.resource_path):
		var s := Shader.new()
		s.code = base.code.replace("filter_nearest,", "filter_linear_mipmap_anisotropic,").replace("filter_nearest;", "filter_linear_mipmap_anisotropic;")
		_smooth_shaders[base.resource_path] = s
	return _smooth_shaders[base.resource_path]

## In smooth (high) realms prefer a painted `<name>_hd` sprite when one exists,
## so borrowed sprites (the finale's army) climb the ladder too.
func _sprite_tex(name: String, level: int) -> Texture2D:
	if smooth() and level == 0 and Assets.tex("res://assets/sprites/%s_hd.png" % name) != null:
		return Assets.tex("res://assets/sprites/%s_hd.png" % name)
	return Assets.sprite(name, level)

func _tex(t: Texture2D) -> Texture2D:
	return Assets.mipmapped(t) if smooth() else t

func _make_mat(t: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = smooth_variant(WORLD_SHADER) if smooth() else WORLD_SHADER
	m.set_shader_parameter("albedo", _tex(t))
	_apply_fog(m)
	return m

func _apply_fog(m: ShaderMaterial) -> void:
	var fog: Dictionary = profile.get("fog", {})
	m.set_shader_parameter("fog_color", _fog_color())
	m.set_shader_parameter("fog_start", float(fog.get("start", 4.0)))
	m.set_shader_parameter("fog_end", float(fog.get("end", 30.0)))
	m.set_shader_parameter("light", float(profile.get("light", 1.0)) * _light_mul)
	m.set_shader_parameter("mode", 1 if _echo else 0)
	m.set_shader_parameter("lamp_reach", Tuning.f("render.lamp_reach", 6.0))
	m.set_shader_parameter("lamp_gain", Tuning.f("render.lamp_gain", 0.5))
	var fc = profile.get("post_params", {}).get("melt_fade_color", null)
	if fc != null:
		m.set_shader_parameter("fade_color", Color(String(fc)))

## Materials for one slot: the shared ones, or this slot's shimmer copies
## while the Pig's telegraph lasts.
func _slot_mats(s: Dictionary) -> Dictionary:
	var idx: int = s["index"]
	var age: float = w.time - float(s.get("swapped_at", -1e9))
	if age > Tuning.f("pig.telegraph_seconds", 20.0) or _echo:
		_shimmer.erase(idx)
		return _mats
	if not _shimmer.has(idx):
		var copy := {}
		var o := w.level.origin(s)
		var cs := w.level.grid.cell_size
		var n := w.level.chunk_n
		var rect := Vector4(o.x * cs, o.y * cs, (o.x + n) * cs, (o.y + n) * cs)
		for part in _mats:
			var m: ShaderMaterial = _mats[part].duplicate()
			m.set_shader_parameter("slot_rect", rect)
			copy[part] = m
		_shimmer[idx] = copy
	return _shimmer[idx]

func _build_slot(s: Dictionary) -> void:
	if _slot_mesh.has(s["index"]):
		_slot_mesh[s["index"]].queue_free()
	var mats := _slot_mats(s)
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
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[part])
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
	_shimmer.erase(s["index"])
	_build_slot(s)

## A realm opened or closed cells in place (the Preta stretching corridor).
func _on_level_changed(d: Dictionary) -> void:
	for i in d.get("slots", []):
		if int(i) >= 0 and int(i) < w.level.slots.size():
			_build_slot(w.level.slots[int(i)])

func _on_door(_d: Dictionary) -> void:
	for s in w.level.slots:
		_build_slot(s)

## A realm dims or brightens its light: {value} multiplies profile.light.
func _on_light(d: Dictionary) -> void:
	_light_mul = float(d.get("value", 1.0))
	var l := float(profile.get("light", 1.0)) * _light_mul
	for part in _mats:
		_mats[part].set_shader_parameter("light", l)
	for idx in _shimmer:
		for part in _shimmer[idx]:
			_shimmer[idx][part].set_shader_parameter("light", l)
	for id in _sprites:
		_sprites[id].material_override.set_shader_parameter("light", l)

## God realm: walls fade from stage 2, shapes from stage 3, easing in.
func set_melt(amount: float, stage: int) -> void:
	_wall_fade_target = clampf(amount, 0.0, 1.0) if stage >= 2 else 0.0
	_shape_fade_target = clampf(amount, 0.0, 1.0) if stage >= 3 else 0.0

func _sprite_node(_e: Entity) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = smooth_variant(BILLBOARD_SHADER) if smooth() else BILLBOARD_SHADER
	_apply_fog(m)
	mi.material_override = m
	mi.extra_cull_margin = 4.0
	add_child(mi)
	return mi

func sync(delta: float) -> void:
	if w == null:
		return
	_time += delta
	var motion := Pipeline.motion_scale()
	var p := w.player
	camera.position = Vector3(p.pos.x, eye_height, p.pos.y)
	camera.rotation = Vector3(0, -p.yaw - PI * 0.5, 0)
	var fade_s := maxf(0.01, Tuning.f("render.melt_fade_seconds", 4.0))
	_wall_fade = move_toward(_wall_fade, _wall_fade_target, delta / fade_s)
	_shape_fade = move_toward(_shape_fade, _shape_fade_target, delta / fade_s)
	var lamps := _lamps() if _lights else []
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
		var tex := _tex(_sprite_tex(String(e.sprite), e.sprite_level))
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter("albedo", tex)
		m.set_shader_parameter("tint", e.tint)
		m.set_shader_parameter("alpha", e.alpha)
		m.set_shader_parameter("glow", float(e.state.get("glow", 0.0)))
		m.set_shader_parameter("mark", float(e.state.get("mark", 0.0)))
		m.set_shader_parameter("fade", _shape_fade)
		if _lights:
			_set_lamps(m, lamps)
		var aspect := float(tex.get_width()) / maxf(1.0, tex.get_height())
		var h: float = 1.6 * e.scale
		m.set_shader_parameter("size", Vector2(h * aspect, h))
		mi.position = Vector3(e.pos.x, e.height, e.pos.y)
	for id in _sprites.keys():
		if not live.has(id):
			_sprites[id].queue_free()
			_sprites.erase(id)
	for part in _mats:
		_mats[part].set_shader_parameter("fade", _wall_fade)
		if _lights:
			_set_lamps(_mats[part], lamps)
	# seam shimmer on recently swapped slots
	var tele := maxf(0.01, Tuning.f("pig.telegraph_seconds", 20.0))
	for idx in _shimmer.keys():
		var s: Dictionary = w.level.slots[idx]
		var age: float = w.time - float(s.get("swapped_at", -1e9))
		if age > tele:
			_build_slot(s)   # back to the shared materials
			continue
		var k := (1.0 - age / tele) * Tuning.f("render.shimmer", 1.0) * motion
		for part in _shimmer[idx]:
			var sm: ShaderMaterial = _shimmer[idx][part]
			sm.set_shader_parameter("shimmer", k)
			sm.set_shader_parameter("time_s", _time)
			sm.set_shader_parameter("fade", _wall_fade)
			if _lights:
				_set_lamps(sm, lamps)
	if _scent:
		_build_scent(motion)

## Up to four light entities nearest the player: [[Vector4 pos + intensity, Color]].
func _lamps() -> Array:
	var near := []
	for e in w.entities:
		if e.alive and float(e.state.get("light", 0.0)) > 0.0:
			near.append([e.pos.distance_squared_to(w.player.pos), e])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var res := []
	for pair in near.slice(0, 4):
		var e: Entity = pair[1]
		res.append([Vector4(e.pos.x, e.height + 1.0, e.pos.y, float(e.state["light"])), e.tint])
	return res

func _set_lamps(m: ShaderMaterial, lamps: Array) -> void:
	var pos := PackedVector4Array()
	var col := PackedColorArray()
	for i in range(4):
		if i < lamps.size():
			pos.append(lamps[i][0])
			col.append(lamps[i][1])
		else:
			pos.append(Vector4.ZERO)
			col.append(Color.BLACK)
	m.set_shader_parameter("lamp_pos", pos)
	m.set_shader_parameter("lamp_col", col)
	m.set_shader_parameter("lamp_count", lamps.size())

## Camera-facing ribbons along each entity's recent path (oldest point first;
## each point is Vector3(x, z, sim time laid)).
func _build_scent(motion: float) -> void:
	_scent_mesh.clear_surfaces()
	_scent_mat.set_shader_parameter("time_s", _time)
	_scent_mat.set_shader_parameter("motion_scale", motion)
	var keep := maxf(0.1, Tuning.f("render.scent_seconds", 20.0))
	var cam := camera.position
	var began := false
	for e in w.entities:
		if not e.alive:
			continue
		var trail: Array = e.state.get("trail", [])
		if trail.size() < 2:
			continue
		var col: Color = e.state.get("scent", Color(0.35, 0.5, 1.0, 0.5))
		var y := float(e.state.get("scent_height", 0.45))
		var width := float(e.state.get("scent_width", 0.35))
		var along := 0.0
		for i in range(trail.size() - 1):
			var a: Vector3 = trail[i]
			var b: Vector3 = trail[i + 1]
			var pa := Vector3(a.x, y, a.y)
			var pb := Vector3(b.x, y, b.y)
			var seg := pb - pa
			var l := seg.length()
			if l < 1e-3:
				continue
			var fa := clampf(1.0 - (w.time - a.z) / keep, 0.0, 1.0)
			var fb := clampf(1.0 - (w.time - b.z) / keep, 0.0, 1.0)
			if fa <= 0.0 and fb <= 0.0:
				along += l
				continue
			var dir := seg / l
			var side_a := dir.cross(cam - pa).normalized() * width * 0.5
			var side_b := dir.cross(cam - pb).normalized() * width * 0.5
			if not began:
				_scent_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _scent_mat)
				began = true
			var ca := Color(col, col.a * fa)
			var cb := Color(col, col.a * fb)
			var v := [[pa - side_a, ca, Vector2(along, 0)], [pa + side_a, ca, Vector2(along, 1)],
				[pb + side_b, cb, Vector2(along + l, 1)], [pb - side_b, cb, Vector2(along + l, 0)]]
			for k in [0, 1, 2, 0, 2, 3]:
				_scent_mesh.surface_set_color(v[k][1])
				_scent_mesh.surface_set_uv(v[k][2])
				_scent_mesh.surface_add_vertex(v[k][0])
			along += l
	if began:
		_scent_mesh.surface_end()
