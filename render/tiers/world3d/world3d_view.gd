class_name World3DView
extends WorldView
## The free-3D view tier (docs/FIDELITY.md, rungs 5-6). A realm whose profile
## has "tier": "world3d" is drawn by this view instead of the grid billboard
## view; Pipeline picks it. The simulation is unchanged: the grid stays the
## walkable blueprint (collision, stances, exits), and the 3D world is composed
## around it by the realm's scene builder (data/scenes/<realm>.json "builder").
##
## Reads the world only. Per frame:
##  - camera at the player (eye height, yaw; the sim has no pitch), or a named
##    hero camera from the spec (--camera <name>, tools/shot.sh);
##  - entities get 3D stand-ins (actors/*.gd, chosen by archetype, then kind,
##    then "*"), placed and animated from entity state;
##  - decay = 1 - realm.merit (W3DDecay) eases toward the clock and becomes
##    sign strengths the builder turns into render states;
##  - shared uniforms (time, motion, light, decay) go to every material.
## Quality presets and the Compatibility fallback: W3DEnv. Reduced motion
## scales every motion uniform (Pipeline.motion_scale); the safety limiter
## runs after this view in Pipeline, as for every tier.
##
## Tools (after -- on the command line): --camera <name>, --decay <0..1>,
## --quality <low|medium|high|ultra>, --melt <0..1> (preview the melt on the
## 3D parts), --stats (print the budget sheet).

const SCENE_DIR := "res://data/scenes/"

var spec: Dictionary = {}
var q: Dictionary = {}               ## resolved quality preset
var compat := false
var mats: W3DMats
var builder                          ## the realm's scene builder (RefCounted)
var origin := Vector3.ZERO           ## composition origin (see the spec's _doc)
var court_min := Vector2.ZERO        ## bounding box of the open cells (world x, z)
var court_max := Vector2.ZERO
var actors: Dictionary = {}          ## entity id -> Node3D (W3DActor)
var decay := 0.0                     ## eased, 0 fresh .. 1 the fall
var signs: Dictionary = {}           ## sign id -> 0..1
var melt := 0.0
var melt_stage := 0
var light_value := 1.0               ## the realm's `light` event value
var time := 0.0
var motion := 1.0
var env_node: WorldEnvironment
var cam_name := ""
var forced_decay := -1.0
var forced_melt := -1.0
var _vp_old: Dictionary = {}
var _melt_target := 0.0
var _stats_at := -1.0

static func load_spec(realm_id: StringName) -> Dictionary:
	# tools: --spec <path> loads another scene spec (look-dev variants)
	var a := OS.get_cmdline_user_args()
	var i := a.find("--spec")
	if i >= 0 and i + 1 < a.size() and FileAccess.file_exists(a[i + 1]):
		return JsonUtil.load_dict(a[i + 1])
	return JsonUtil.load_dict(SCENE_DIR + String(realm_id) + ".json")

func setup(world: World) -> void:
	w = world
	profile = w.data.get("profile", {})
	for c in get_children():
		remove_child(c)
		c.queue_free()
	actors.clear()
	spec = load_spec(w.realm_id)
	compat = W3DEnv.is_compat()
	q = W3DEnv.preset(W3DEnv.preset_name(), compat)
	mats = W3DMats.new()
	eye_height = float(profile.get("eye_height", spec.get("eye_height", 1.2)))
	motion = Pipeline.motion_scale()
	decay = W3DDecay.of_world(w)
	melt = 0.0
	_melt_target = 0.0
	melt_stage = 0
	light_value = 1.0
	time = 0.0
	_read_tool_args()
	if forced_decay >= 0.0:
		decay = forced_decay
	signs = W3DDecay.state(decay, spec.get("decay", {}).get("signs", []))
	_find_court()
	camera = Camera3D.new()
	camera.fov = float(profile.get("fov_deg", 75.0)) * 0.75
	camera.near = 0.05
	camera.far = float(spec.get("far", 4000.0))
	camera.attributes = W3DEnv.camera_attributes(spec, q)
	add_child(camera)
	camera.current = true
	var bpath := String(spec.get("builder", ""))
	builder = load(bpath).new() if bpath != "" and ResourceLoader.exists(bpath) else null
	var sky_mat: Material = null
	if builder:
		builder.build(self)
		sky_mat = builder.sky_material()
	if sky_mat == null:
		var ps := ProceduralSkyMaterial.new()
		sky_mat = ps
	env_node = WorldEnvironment.new()
	env_node.environment = W3DEnv.build(spec, q, sky_mat)
	add_child(env_node)
	if is_inside_tree():
		_vp_old = W3DEnv.apply_viewport(get_viewport(), q)
	Bus.subscribe(&"light", _on_light)
	sync(0.0)

func teardown() -> void:
	Bus.clear_owner(self)
	if is_inside_tree() and not _vp_old.is_empty():
		W3DEnv.restore_viewport(get_viewport(), _vp_old)
		_vp_old = {}

func _read_tool_args() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(a.size() - 1):
		match a[i]:
			"--camera":
				cam_name = a[i + 1]
			"--decay":
				forced_decay = clampf(float(a[i + 1]), 0.0, 1.0)
			"--melt":
				forced_melt = clampf(float(a[i + 1]), 0.0, 1.0)
			"--stats":
				_stats_at = maxf(0.05, float(a[i + 1]))

## Bounding box of the walkable cells and the composition origin.
func _find_court() -> void:
	var g := w.level.grid
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for y in range(g.height):
		for x in range(g.width):
			if not g.blocks(Vector2i(x, y)):
				lo = lo.min(Vector2(x, y) * g.cell_size)
				hi = hi.max(Vector2(x + 1, y + 1) * g.cell_size)
	if lo.x == INF:
		lo = Vector2.ZERO
		hi = Vector2.ONE * g.cell_size
	court_min = lo
	court_max = hi
	var c := (lo + hi) * 0.5
	origin = Vector3(c.x, 0.0, w.player.pos.y)

## Composition coordinates (spec) -> world.
func at(rel) -> Vector3:
	if rel is Array:
		return origin + Vector3(float(rel[0]), float(rel[1]), float(rel[2]))
	return origin + (rel as Vector3)

func _on_light(d: Dictionary) -> void:
	light_value = float(d.get("value", 1.0))

## The melt: the pipeline's feedback post does the smear; the 3D parts warp
## and brighten into gold ribbons (bodies from stage 2, everything at 3).
func set_melt(amount: float, stage: int) -> void:
	_melt_target = clampf(amount, 0.0, 1.0)
	melt_stage = stage

func sync(delta: float) -> void:
	if w == null:
		return
	time += delta
	motion = Pipeline.motion_scale()
	# decay eases toward the merit clock
	var target := W3DDecay.of_world(w, forced_decay)
	var ease_s := maxf(0.01, Tuning.f("world3d.decay_ease_seconds", 2.0))
	decay = target if forced_decay >= 0.0 or delta <= 0.0 else move_toward(decay, target, delta / ease_s)
	signs = W3DDecay.state(decay, spec.get("decay", {}).get("signs", []))
	melt = forced_melt if forced_melt >= 0.0 else move_toward(melt, _melt_target, delta / maxf(0.01, Tuning.f("render.melt_ease_seconds", 1.0)))
	_place_camera()
	_sync_actors(delta)
	if builder:
		builder.update(self, delta)
	mats.set_all("time_s", time)
	mats.set_all("motion", motion)
	if _stats_at > 0.0 and time >= _stats_at:
		_stats_at = -1.0
		var st := stats()
		st["draw_calls"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		st["primitives_drawn"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		st["objects_drawn"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		st["video_mem_mb"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576
		if builder and builder.parts.has("airavata_counts"):
			st["airavata"] = builder.parts["airavata_counts"]
		print("[world3d stats] ", JSON.stringify(st))

func _place_camera() -> void:
	var p := w.player
	if cam_name != "" and spec.get("cameras", {}).has(cam_name):
		var c: Dictionary = spec["cameras"][cam_name]
		var pos: Vector3
		if String(c.get("at", "")) == "player":
			var off: Array = c.get("offset", [0, eye_height, 0])
			pos = Vector3(p.pos.x + float(off[0]), float(off[1]), p.pos.y + float(off[2]))
		else:
			pos = at(c.get("pos", [0, eye_height, 0]))
		camera.position = pos
		camera.fov = float(c.get("fov", camera.fov))
		var look := at(c.get("look", [100, eye_height, 0]))
		if String(c.get("at", "")) == "player":
			look = pos + (at(c.get("look", [100, eye_height, 0])) - Vector3(origin.x, 0, origin.z)).normalized() * 100.0
		camera.look_at(look, Vector3.UP)
		return
	camera.position = Vector3(p.pos.x, eye_height, p.pos.y)
	camera.rotation = Vector3(0, -p.yaw - PI * 0.5, 0)

func _actor_script(e: Entity) -> Script:
	var table: Dictionary = spec.get("actors", {})
	var path := String(table.get(String(e.archetype), table.get(String(e.kind), table.get("*", ""))))
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path)

func _sync_actors(delta: float) -> void:
	var live := {}
	for e in w.entities:
		if not e.alive:
			continue
		live[e.id] = true
		var a: Node3D = actors.get(e.id)
		if a == null:
			var s := _actor_script(e)
			if s == null:
				continue
			a = s.new()
			add_child(a)
			a.call("setup", self, e)
			actors[e.id] = a
		a.call("sync", self, e, delta)
	for id in actors.keys():
		if not live.has(id):
			actors[id].queue_free()
			actors.erase(id)

## Budget sheet: draw-call-ish node counts, triangles, instances, particles.
func stats() -> Dictionary:
	var out := {"meshes": 0, "multimeshes": 0, "instances": 0, "triangles": 0, "particles": 0, "lights": 0, "fog_volumes": 0}
	_count(self, out)
	out["preset"] = q.get("name", "")
	out["compat"] = compat
	return out

func _count(n: Node, out: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out["meshes"] += 1
		out["triangles"] += MeshKit.tris((n as MeshInstance3D).mesh)
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
		var mm := (n as MultiMeshInstance3D).multimesh
		out["multimeshes"] += 1
		out["instances"] += mm.instance_count
		out["triangles"] += MeshKit.tris(mm.mesh) * mm.instance_count
	elif n is GPUParticles3D:
		out["particles"] += (n as GPUParticles3D).amount
	elif n is Light3D:
		out["lights"] += 1
	elif n is FogVolume:
		out["fog_volumes"] += 1
	for c in n.get_children():
		_count(c, out)
