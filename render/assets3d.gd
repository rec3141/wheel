class_name Assets3D
extends RefCounted
## 3D assets by id: PBR materials, HDRI skies, glTF models and AI-generated models,
## fetched by tools/assets3d/fetch.py from res://assets3d.lock.json (docs/ASSETS3D.md).
## Every call degrades gracefully: when files are missing (fresh clone, no fetch, web tier
## without the asset) you get a plain fallback built from the lock's `fallback` colour, so the
## game and tests run without the fetch. Fallbacks carry meta "assets3d_fallback" = true.
##
## Layout (gitignored; only the lock is committed):
##   assets3d/materials/<id>/albedo|normal|arm|roughness|metallic|ao|opacity|height.jpg
##   assets3d/hdri/<id>/sky.hdr
##   assets3d/models/<id>/*.gltf|*.glb (+ .bin, textures/)
##   assets3d/generated/<id>/model.glb + meta.json
##
## Use:
##   mesh.material_override = Assets3D.material("marble_polished", {"triplanar": true})
##   world_env.environment = Assets3D.environment("sky_golden")
##   add_child(Assets3D.model("some_model"))
##   add_child(Assets3D.generated("jewel_tree_01"))

const LOCK_PATH := "res://assets3d.lock.json"
const LICENCE := "CC0-1.0"
const SOURCES := ["polyhaven", "ambientcg", "quaternius", "url", "generated", "procedural"]
const KIND_DIR := {"material": "materials", "hdri": "hdri", "model": "models", "generated": "generated"}
const MAPS := ["albedo", "normal", "arm", "roughness", "metallic", "ao", "opacity", "height"]
const EXTS := ["jpg", "png", "webp"]

static var root := "res://assets3d"
static var lock_path := LOCK_PATH
static var _lock: Dictionary = {}
static var _lock_loaded := false
static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}

## Point the loader somewhere else (tests) and drop every cache.
static func reset(new_root := "res://assets3d", new_lock := LOCK_PATH) -> void:
	root = new_root
	lock_path = new_lock
	_lock = {}
	_lock_loaded = false
	_tex_cache.clear()
	_mat_cache.clear()

# ------------------------------------------------------------------ lock

## Validate a parsed lock. Returns {"assets": {id: entry}, "errors": [String]}; entries that are
## not CC0 (or lack licence evidence, or have an unknown source/kind) are dropped with an error.
static func parse_lock(data) -> Dictionary:
	var out := {"assets": {}, "errors": []}
	if not (data is Dictionary) or int(data.get("version", 0)) != 1 or not (data.get("assets") is Dictionary):
		out["errors"].append("lock: not a version 1 lock with an assets object")
		return out
	var assets: Dictionary = data["assets"]
	for id in assets:
		var e = assets[id]
		var errs: Array = []
		if not (e is Dictionary):
			errs.append("not an object")
		else:
			if str(e.get("licence", "")) != LICENCE:
				errs.append("licence %s refused (only %s)" % [str(e.get("licence", "none")), LICENCE])
			if str(e.get("licence_seen", "")).strip_edges() == "":
				errs.append("licence_seen missing")
			if not SOURCES.has(str(e.get("source", ""))):
				errs.append("unknown source %s" % str(e.get("source", "")))
			if not KIND_DIR.has(str(e.get("kind", ""))):
				errs.append("unknown kind %s" % str(e.get("kind", "")))
		if errs.is_empty():
			out["assets"][String(id)] = e
		else:
			for m in errs:
				out["errors"].append("asset %s: %s" % [id, m])
	return out

static func lock() -> Dictionary:
	if not _lock_loaded:
		_lock_loaded = true
		_lock = {"assets": {}, "errors": []}
		if FileAccess.file_exists(lock_path):
			var f := FileAccess.open(lock_path, FileAccess.READ)
			_lock = parse_lock(JSON.parse_string(f.get_as_text()))
			for m in _lock["errors"]:
				push_warning("[assets3d] " + str(m))
	return _lock

static func entry(id: String) -> Dictionary:
	var assets: Dictionary = lock()["assets"]
	var e = assets.get(id, {})
	return e if e is Dictionary else {}

static func ids(kind := "") -> Array:
	var out: Array = []
	var assets: Dictionary = lock()["assets"]
	for id in assets:
		if kind == "" or str(assets[id].get("kind", "")) == kind:
			out.append(id)
	out.sort()
	return out

static func dir_of(id: String, kind := "") -> String:
	var k := kind if kind != "" else str(entry(id).get("kind", "material"))
	return "%s/%s/%s" % [root, KIND_DIR.get(k, "materials"), id]

## True when the asset's files are present (fetched and imported, or at least fetched).
static func available(id: String) -> bool:
	var e := entry(id)
	match str(e.get("kind", "")):
		"material":
			return str(e.get("source", "")) == "procedural" or _map(dir_of(id, "material"), "albedo") != "" \
				or _map(dir_of(id, "material"), "normal") != ""
		"hdri":
			return _exists(dir_of(id, "hdri") + "/sky.hdr")
		"model", "generated":
			return _find_model(dir_of(id), "") != ""
	return false

# ------------------------------------------------------------------ textures

static func _exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)

static func _map(dir: String, name: String) -> String:
	for ext in EXTS:
		var p := "%s/%s.%s" % [dir, name, ext]
		if _exists(p):
			return p
	return ""

## Imported texture if Godot has imported it; else decoded straight from the file (fetched but
## not yet imported: run `godot --headless --path . --import`); else null.
static func texture(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_REUSE) as Texture2D
	if t == null and FileAccess.file_exists(path):
		push_warning("[assets3d] %s is not imported yet; run godot --headless --path . --import" % path)
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			if not img.is_compressed():
				img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
	_tex_cache[path] = t
	return t

# ------------------------------------------------------------------ materials

## A PBR material by lock id. opts (all optional, merged over the lock's `params`):
##   triplanar: bool, world_triplanar: bool (scale from tile_m), triplanar_sharpness: float,
##   uv_scale: float or [x, y, z], tint: "#rrggbb" or Color, normal_strength, roughness,
##   metallic (multipliers of the maps), ao: bool, height: bool + height_scale (parallax),
##   glass: bool + alpha, water: bool, unshaded: bool, cull: "back"|"disabled".
## Materials are cached per (id, opts) and shared: duplicate() before changing one.
static func material(id: String, opts := {}) -> BaseMaterial3D:
	var key := id + var_to_str(opts)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var e := entry(id)
	var p: Dictionary = (e.get("params", {}) as Dictionary).duplicate()
	p.merge(opts, true)
	var m: BaseMaterial3D = null
	if str(e.get("source", "")) == "procedural":
		m = _procedural(id, e, p)
	else:
		m = _pbr(id, p)
	if m == null:
		m = fallback_material(id, p)
	_mat_cache[key] = m
	return m

static func _pbr(id: String, p: Dictionary) -> BaseMaterial3D:
	var d := dir_of(id, "material")
	var albedo := texture(_map(d, "albedo"))
	var normal := texture(_map(d, "normal"))
	var arm := texture(_map(d, "arm"))
	if albedo == null and normal == null and arm == null:
		return null
	var m: BaseMaterial3D
	if arm != null:
		var orm := ORMMaterial3D.new()
		orm.orm_texture = arm   # R = ambient occlusion, G = roughness, B = metallic
		m = orm
	else:
		var s := StandardMaterial3D.new()
		var rough := texture(_map(d, "roughness"))
		var metal := texture(_map(d, "metallic"))
		var ao := texture(_map(d, "ao"))
		if rough != null:
			s.roughness_texture = rough
			s.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		if metal != null:
			s.metallic_texture = metal
			s.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		s.metallic = 1.0 if metal != null else 0.0   # a multiplier of the map when there is one
		s.roughness = 1.0 if rough != null else _fb(p, id, "roughness", 0.7)
		if ao != null and bool(p.get("ao", true)):
			s.ao_enabled = true
			s.ao_texture = ao
			s.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m = s
	if arm != null:
		m.metallic = 1.0   # the B channel decides; metallic and roughness multiply the map
		m.roughness = 1.0
	if p.has("roughness"):
		m.roughness = float(p["roughness"])
	if p.has("metallic"):
		m.metallic = float(p["metallic"])
	if albedo != null and not bool(p.get("glass", false)):
		m.albedo_texture = albedo
	if normal != null:
		m.normal_enabled = true
		m.normal_texture = normal
		m.normal_scale = float(p.get("normal_strength", Tuning.f("assets3d.normal_strength", 1.0)))
	if bool(p.get("height", false)):
		var h := texture(_map(d, "height"))
		if h != null:
			m.heightmap_enabled = true
			m.heightmap_texture = h
			m.heightmap_scale = float(p.get("height_scale", Tuning.f("assets3d.height_scale", 2.0)))
	var opacity := texture(_map(d, "opacity"))
	if opacity != null and bool(p.get("cutout", false)):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR   # needs alpha in albedo; see docs
	if bool(p.get("glass", false)):
		_make_glass(m, id, p)
	_common(m, p)
	return m

static func _make_glass(m: BaseMaterial3D, id: String, p: Dictionary) -> void:
	var c := _color(p.get("tint", _fb_albedo(id, Color(0.9, 0.95, 0.97))))
	c.a = float(p.get("alpha", Tuning.f("assets3d.glass_alpha", 0.15)))
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.0
	m.metallic_specular = 0.5
	m.roughness = float(p.get("roughness", Tuning.f("assets3d.glass_roughness", 0.15)))
	m.normal_scale = float(p.get("normal_strength", Tuning.f("assets3d.glass_normal_strength", 0.15)))
	m.refraction_enabled = true   # Forward+ only; ignored on Compatibility
	m.refraction_scale = Tuning.f("assets3d.glass_refraction", 0.02)

static func _common(m: BaseMaterial3D, p: Dictionary) -> void:
	if p.has("tint") and not bool(p.get("glass", false)):
		m.albedo_color = _color(p["tint"])
	if bool(p.get("triplanar", false)) or bool(p.get("world_triplanar", false)):
		m.uv1_triplanar = true
		m.uv1_world_triplanar = bool(p.get("world_triplanar", false))
		m.uv1_triplanar_sharpness = float(p.get("triplanar_sharpness", 1.0))
		if m.uv1_world_triplanar and p.has("tile_m") and not p.has("uv_scale"):
			m.uv1_scale = Vector3.ONE / maxf(float(p["tile_m"]), 0.01)
	if p.has("uv_scale"):
		var s = p["uv_scale"]
		m.uv1_scale = Vector3(float(s[0]), float(s[1]), float(s[2])) if s is Array else Vector3.ONE * float(s)
	if bool(p.get("unshaded", false)):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if str(p.get("cull", "back")) == "disabled":
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

## Built at runtime from noise (no files): currently `water` (rippled, refractive surface).
static func _procedural(id: String, e: Dictionary, p: Dictionary) -> BaseMaterial3D:
	if not bool(p.get("water", false)):
		return null
	var key := "proc_water_normal"
	var nt: Texture2D = _tex_cache.get(key)
	if nt == null:
		nt = _noise_normal(Tuning.f("assets3d.water_noise_frequency", 0.02), 1)
		_tex_cache[key] = nt
	var m := StandardMaterial3D.new()
	var c := _color(p.get("tint", _fb_albedo(id, Color(0.11, 0.29, 0.33))))
	c.a = float(p.get("alpha", Tuning.f("assets3d.water_alpha", 0.85)))
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.0
	m.metallic_specular = 0.5
	m.roughness = float(p.get("roughness", _fb(p, id, "roughness", 0.03)))
	m.normal_enabled = true
	m.normal_texture = nt
	m.normal_scale = float(p.get("normal_strength", Tuning.f("assets3d.water_normal_strength", 0.6)))
	m.refraction_enabled = true
	m.refraction_scale = Tuning.f("assets3d.water_refraction", 0.03)
	_common(m, p)
	m.set_meta("assets3d_procedural", "water")
	return m

static func _noise_normal(freq: float, seed_value: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	var size := int(Tuning.f("assets3d.water_noise_size", 512))
	t.width = size
	t.height = size
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = Tuning.f("assets3d.water_bump", 6.0)
	t.generate_mipmaps = true
	t.noise = n
	return t

## Plain stand-in from the lock's `fallback` (albedo, roughness, metallic) or neutral grey.
static func fallback_material(id: String, p := {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = _color(p.get("tint", _fb_albedo(id, Color(0.6, 0.6, 0.6))))
	m.roughness = _fb(p, id, "roughness", 0.7)
	m.metallic = _fb(p, id, "metallic", 0.0)
	if bool(p.get("glass", false)):
		m.albedo_color.a = float(p.get("alpha", Tuning.f("assets3d.glass_alpha", 0.15)))
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.set_meta("assets3d_fallback", true)
	m.resource_name = "fallback:" + id
	return m

static func is_fallback(r: Object) -> bool:
	return r != null and r.has_meta("assets3d_fallback")

static func _fb(p: Dictionary, id: String, key: String, default: float) -> float:
	if p.has(key):
		return float(p[key])
	var fb: Dictionary = entry(id).get("fallback", {})
	return float(fb.get(key, default))

static func _fb_albedo(id: String, default: Color) -> Color:
	var fb: Dictionary = entry(id).get("fallback", {})
	return _color(fb.get("albedo", default))

static func _color(v) -> Color:
	if v is Color:
		return v
	if v is String and Color.html_is_valid(v):
		return Color.html(v)
	if v is Array and v.size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]), float(v[3]) if v.size() > 3 else 1.0)
	return Color(0.6, 0.6, 0.6)

# ------------------------------------------------------------------ skies

## Sky from an HDRI id (PanoramaSkyMaterial); procedural fallback when missing.
## opts (over the lock's params): energy (float), radiance_size (Sky.RADIANCE_SIZE_*).
static func sky(id: String, opts := {}) -> Sky:
	opts = _sky_params(id, opts)
	var s := Sky.new()
	s.radiance_size = int(opts.get("radiance_size", Sky.RADIANCE_SIZE_256))
	var t := texture(dir_of(id, "hdri") + "/sky.hdr")
	var energy := float(opts.get("energy", Tuning.f("assets3d.sky_energy", 1.0)))
	if t != null:
		var pm := PanoramaSkyMaterial.new()
		pm.panorama = t
		pm.energy_multiplier = energy
		s.sky_material = pm
	else:
		var ps := ProceduralSkyMaterial.new()
		var fb: Dictionary = entry(id).get("fallback", {})
		ps.sky_top_color = _color(fb.get("sky_top", Color(0.33, 0.5, 0.75)))
		ps.sky_horizon_color = _color(fb.get("sky_horizon", Color(0.72, 0.76, 0.8)))
		ps.ground_horizon_color = ps.sky_horizon_color
		ps.ground_bottom_color = _color(fb.get("ground", Color(0.25, 0.24, 0.22)))
		ps.energy_multiplier = energy
		s.sky_material = ps
		s.set_meta("assets3d_fallback", true)
	return s

## The lock's params for a sky (e.g. a per-HDRI exposure) with opts on top.
static func _sky_params(id: String, opts: Dictionary) -> Dictionary:
	var p: Dictionary = (entry(id).get("params", {}) as Dictionary).duplicate()
	p.merge(opts, true)
	return p

## Environment lit by an HDRI: sky background, ambient and reflections from the sky, filmic
## tonemap. opts (over the lock's params, e.g. a per-HDRI exposure): energy, exposure,
## ambient_energy, tonemap ("filmic"|"aces"|"linear"), sky_yaw_deg (turns the sky about +Y).
static func environment(id: String, opts := {}) -> Environment:
	opts = _sky_params(id, opts)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky(id, opts)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(opts.get("ambient_energy", 1.0))
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var tm := {"linear": Environment.TONE_MAPPER_LINEAR, "filmic": Environment.TONE_MAPPER_FILMIC,
		"aces": Environment.TONE_MAPPER_ACES}
	env.tonemap_mode = tm.get(str(opts.get("tonemap", "filmic")), Environment.TONE_MAPPER_FILMIC)
	env.tonemap_exposure = float(opts.get("exposure", Tuning.f("assets3d.exposure", 1.0)))
	env.sky_rotation = Vector3(0.0, deg_to_rad(float(opts.get("sky_yaw_deg", 0.0))), 0.0)
	if env.sky.has_meta("assets3d_fallback"):
		env.set_meta("assets3d_fallback", true)
	return env

## Direction towards the sun of an HDRI (found by fetch.py, lock params.sun), turned by the
## same sky_yaw_deg given to environment(). Vector3.ZERO when the sky has no distinct sun.
static func sun_direction(id: String, sky_yaw_deg := 0.0) -> Vector3:
	var p := _sky_params(id, {})
	var sun = p.get("sun")
	if not (sun is Dictionary) or not (sun.get("dir") is Array):
		return Vector3.ZERO
	var d: Array = sun["dir"]
	# Environment.sky_rotation turns the visible sky by +yaw about +Y (the shader samples with its inverse)
	return Basis(Vector3.UP, deg_to_rad(sky_yaw_deg)) * Vector3(float(d[0]), float(d[1]), float(d[2])).normalized()

## A DirectionalLight3D aligned with the HDRI's sun (for shadows; the sky still lights the
## scene). Null when the sky has no distinct sun. opts: sky_yaw_deg, energy, shadows (bool).
static func sun_light(id: String, opts := {}) -> DirectionalLight3D:
	var d := sun_direction(id, float(opts.get("sky_yaw_deg", 0.0)))
	if d == Vector3.ZERO:
		return null
	var l := DirectionalLight3D.new()
	l.name = "Sun"
	var up := Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD
	l.basis = Basis.looking_at(-d, up)
	l.light_energy = float(opts.get("energy", Tuning.f("assets3d.sun_energy", 1.0)))
	l.shadow_enabled = bool(opts.get("shadows", true))
	return l

# ------------------------------------------------------------------ models

static func _find_model(dir: String, part: String) -> String:
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	var names: Array = []
	for f in DirAccess.get_files_at(dir):
		var n := String(f).trim_suffix(".remap").trim_suffix(".import")
		if (n.ends_with(".glb") or n.ends_with(".gltf")) and not names.has(n):
			names.append(n)
	names.sort()
	for n in names:
		if part == "" or String(n).get_basename() == part or String(n).contains(part):
			return dir + "/" + n
	return ""

static func _load_scene(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var ps := ResourceLoader.load(path, "PackedScene") as PackedScene
		if ps != null:
			return ps.instantiate() as Node3D
	if FileAccess.file_exists(path):   # fetched but not imported: load glTF at runtime
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(path, state) == OK:
			return doc.generate_scene(state) as Node3D
	return null

## A glTF/GLB model by id (`part` picks one file of a multi-model pack by name).
## Missing: a placeholder box with the fallback material (meta assets3d_fallback).
static func model(id: String, part := "") -> Node3D:
	var path := _find_model(dir_of(id), part)
	var n: Node3D = _load_scene(path) if path != "" else null
	if n == null:
		return placeholder(id)
	n.name = id if part == "" else part
	return n

## An AI-generated model (assets3d/generated/<id>/model.glb), normalised by its meta (up axis,
## yaw, scale, pivot) and checked against the triangle and texture budgets. The model sits
## under a wrapper Node3D named <id>; problems are listed in meta "assets3d_problems".
static func generated(id: String) -> Node3D:
	var meta := generated_meta(id)
	var dir := dir_of(id, "generated")
	var path := _find_model(dir, "model")
	var inner: Node3D = _load_scene(path) if path != "" else null
	if inner == null:
		var size = (meta.get("normalise", {}) as Dictionary).get("size_m", [1.0, 1.0, 1.0])
		return placeholder(id, Vector3(float(size[0]), float(size[1]), float(size[2])))
	var wrap := Node3D.new()
	wrap.name = id
	wrap.add_child(inner)
	var nm: Dictionary = meta.get("normalise", {})
	if nm.is_empty():
		nm = normalise(inner, meta)
	inner.transform = normal_transform(nm)
	var problems := validate_model(inner, int(meta.get("tri_budget", Tuning.f("assets3d.tri_budget", 50000))),
		int(meta.get("max_texture", Tuning.f("assets3d.max_texture", 2048))))
	if not problems.is_empty():
		push_warning("[assets3d] %s: %s" % [id, "; ".join(problems)])
	wrap.set_meta("assets3d_problems", problems)
	wrap.set_meta("assets3d_meta", meta)
	return wrap

static func generated_meta(id: String) -> Dictionary:
	var e := entry(id)
	if e.has("meta"):
		return e["meta"]
	var p := dir_of(id, "generated") + "/meta.json"
	if FileAccess.file_exists(p):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
		if parsed is Dictionary:
			return parsed
	return {}

## Transform for a normalise dict {rotation_deg [x,y,z], yaw_deg, scale, offset [x,y,z]}.
static func normal_transform(nm: Dictionary) -> Transform3D:
	var r = nm.get("rotation_deg", [0, 0, 0])
	var b := Basis.from_euler(Vector3(deg_to_rad(float(r[0])), deg_to_rad(float(r[1])), deg_to_rad(float(r[2]))))
	b = Basis(Vector3.UP, deg_to_rad(float(nm.get("yaw_deg", 0.0)))) * b
	b = b.scaled(Vector3.ONE * float(nm.get("scale", 1.0)))
	var o = nm.get("offset", [0, 0, 0])
	return Transform3D(b, Vector3(float(o[0]), float(o[1]), float(o[2])))

const UP_ROT := {"+y": [0, 0, 0], "-y": [180, 0, 0], "+z": [-90, 0, 0], "-z": [90, 0, 0],
	"+x": [0, 0, 90], "-x": [0, 0, -90]}

## Same rules as tools/assets3d/glb.py normalise(), computed from the loaded meshes (used when
## a model was dropped in without running `fetch.py generated`).
static func normalise(node: Node3D, meta: Dictionary) -> Dictionary:
	var rot: Array = UP_ROT.get(str(meta.get("up_axis", "+y")).to_lower(), [0, 0, 0])
	var nm := {"rotation_deg": rot, "yaw_deg": float(meta.get("yaw_deg", 0.0)), "scale": 1.0, "offset": [0, 0, 0]}
	var box := mesh_aabb(node, normal_transform(nm))
	var s := float(meta.get("unit_scale", 1.0))
	if meta.has("target_height_m") and box.size.y > 0.0:
		s = float(meta["target_height_m"]) / box.size.y
	var c := box.get_center()
	var off := Vector3.ZERO
	match str(meta.get("pivot", "bottom_center")):
		"bottom_center":
			off = Vector3(-c.x, -box.position.y, -c.z) * s
		"center":
			off = -c * s
	nm["scale"] = s
	nm["offset"] = [off.x, off.y, off.z]
	nm["size_m"] = [box.size.x * s, box.size.y * s, box.size.z * s]
	return nm

## AABB of every MeshInstance3D under node, in node space with `xf` applied on top.
static func mesh_aabb(node: Node3D, xf := Transform3D.IDENTITY) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [[node, xf]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var t: Transform3D = item[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var b: AABB = t * (n as MeshInstance3D).mesh.get_aabb()
			out = b if first else out.merge(b)
			first = false
		for c in n.get_children():
			if c is Node3D:
				stack.append([c, t * (c as Node3D).transform])
	return out

## Budget check on a loaded model: triangle count, texture sizes, materials whose texture
## slots are missing. Returns a list of problems (empty = fine).
static func validate_model(node: Node, tri_budget: int, max_texture: int) -> Array:
	var problems: Array = []
	var tris := 0
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null:
			continue
		var mi := n as MeshInstance3D
		var mesh := mi.mesh
		var prim := mesh as PrimitiveMesh
		for s in range(1 if prim != null else mesh.get_surface_count()):
			var arr := prim.get_mesh_arrays() if prim != null else mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			var verts = arr[Mesh.ARRAY_VERTEX]
			tris += (idx.size() if idx != null and idx.size() > 0 else (verts.size() if verts != null else 0)) / 3
			var mat: Material = mi.material_override
			if mat == null:
				mat = prim.material if prim != null else mesh.surface_get_material(s)
			if mat is BaseMaterial3D:
				var bm := mat as BaseMaterial3D
				for slot in [bm.albedo_texture, bm.normal_texture, bm.roughness_texture, bm.metallic_texture, bm.emission_texture]:
					if slot != null and maxi(slot.get_width(), slot.get_height()) > max_texture:
						problems.append("texture %dx%d over %d" % [slot.get_width(), slot.get_height(), max_texture])
				if bm.normal_enabled and bm.normal_texture == null:
					problems.append("material %s: normal map enabled but missing" % bm.resource_name)
	if tris > tri_budget:
		problems.append("%d triangles over budget %d" % [tris, tri_budget])
	if tris == 0:
		problems.append("no triangles")
	return problems

## Box stand-in for a missing model.
static func placeholder(id: String, size := Vector3.ONE) -> Node3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = fallback_material(id)
	mi.mesh = box
	mi.position.y = size.y * 0.5
	var wrap := Node3D.new()
	wrap.name = id
	wrap.add_child(mi)
	wrap.set_meta("assets3d_fallback", true)
	return wrap
