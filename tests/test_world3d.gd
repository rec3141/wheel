extends T
## The free-3D view tier (render/tiers/world3d): the gods view builds from a
## real gods world on the dummy renderer, entities get 3D stand-ins, the
## decay states follow the merit clock, the quality presets load, the web
## (Compatibility) variant switches the Forward+-only features off, and the
## pipeline picks the view by profile.tier.

func _view(w: World) -> World3DView:
	var v := World3DView.new()
	v.setup(w)
	return v

func _done(v: World3DView, w: World) -> void:
	v.teardown()
	v.free()
	w.teardown()

func test_view_builds_from_gods_world() -> void:
	var w := world(&"gods")
	var v := _view(w)
	check(v.builder != null, "the gods scene spec names a builder")
	check(v.env_node != null and v.env_node.environment != null, "environment built")
	check(v.env_node.environment.background_mode == Environment.BG_SKY, "the sky is the background (and main light)")
	var parts: Dictionary = v.builder.parts
	for k in ["floor", "water", "carpet", "rain", "stair", "airavata", "cloud_sea", "palace"]:
		check(parts.has(k) and parts[k] != null, "built: " + k)
	var tc: Dictionary = v.spec.get("trees", {})
	eq(parts["trees"].size(), int(tc["count"]) * tc["rows"].size(), "rows of seven gem trees")
	var st := v.stats()
	check(st["triangles"] > 50000, "a real scene (%d tris)" % st["triangles"])
	check(st["lights"] >= 3, "lights placed")
	v.sync(1.0 / 60.0)
	_done(v, w)

func test_court_follows_the_blueprint() -> void:
	var w := world(&"gods")
	var v := _view(w)
	var g := w.level.grid
	var open := 0
	for y in range(g.height):
		for x in range(g.width):
			if not g.blocks(Vector2i(x, y)):
				open += 1
	var floor_mesh: Mesh = v.builder.parts["floor"].mesh
	eq(MeshKit.tris(floor_mesh), open * 2, "one lapis tile (two triangles) per walkable cell")
	# the stair leaves the descent cell toward the outside
	var d: Vector3 = v.builder.stair_dir
	var c := g.cell_of(w.realm.descent.pos)
	check(g.blocks(c + Vector2i(int(d.x), int(d.z))), "the stair leaves through the edge, not across the court")
	_done(v, w)

func test_entities_get_stand_ins() -> void:
	var w := world(&"gods")
	var v := _view(w)
	v.sync(1.0 / 60.0)
	var live := w.entities.filter(func(e): return e.alive)
	eq(v.actors.size(), live.size(), "one stand-in per live entity")
	var dancer: Entity = w.realm.dancers[0]
	var a: Node3D = v.actors[dancer.id]
	check(String(a.get_script().resource_path).ends_with("deva.gd"), "dancers are bodies of light")
	check(String(v.actors[w.realm.garland.id].get_script().resource_path).ends_with("garland.gd"), "the garland has its own stand-in")
	# placed and animated from entity state
	run(w, 1.0, null)
	v.sync(1.0)
	check(Vector2(a.position.x, a.position.z).distance_to(dancer.pos) < 0.01, "stand-in follows the dancer")
	check(a.position.y > 0.0, "gods do not touch the ground")
	# a --spawn style entity with no 3D design still shows up
	var e := Entity.new()
	e.sprite = &"demon"
	e.pos = w.player.pos + Vector2(2, 0)
	w.spawn(e)
	v.sync(1.0 / 60.0)
	check(v.actors.has(e.id), "fallback stand-in for any entity")
	e.alive = false
	v.sync(1.0 / 60.0)
	check(not v.actors.has(e.id), "stand-in removed with its entity")
	_done(v, w)

func test_decay_follows_merit() -> void:
	var w := world(&"gods")
	var v := _view(w)
	var signs: Array = v.spec["decay"]["signs"]
	eq(W3DDecay.majors(signs).size(), 5, "the five great signs")
	w.realm.merit = 1.0
	v.forced_decay = -1.0
	v.decay = 0.0
	v.sync(0.0)
	for k in v.signs:
		eq(v.signs[k], 0.0, "fresh: no sign " + k)
	check(not v.builder.top_light.visible, "no shadow while merit is full")
	# merit falls: every sign is monotonic and the shadow appears at 0.6
	var prev := {}
	for m in [0.9, 0.7, 0.5, 0.35, 0.1, 0.0]:
		w.realm.merit = m
		v.sync(0.0)
		eq(v.decay, 1.0 - m, "decay = 1 - merit")
		for k in v.signs:
			check(v.signs[k] >= float(prev.get(k, 0.0)), "sign %s never recedes" % k)
		prev = v.signs.duplicate()
	w.realm.merit = 0.35
	v.sync(0.0)
	check(v.signs["garland"] > 0.5 and v.signs["carpet_stays"] == 1.0, "garland withers, carpet stays")
	check(v.signs["shadow"] > 0.0 and v.builder.top_light.visible and v.builder.shadow_proxy.visible, "the player's shadow appears")
	check(v.builder.shadow_proxy.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "the shadow has no body")
	# the real clock drives it: a short merit clock, run the sim
	_done(v, w)
	for k in ["gods.merit_seconds", "gods.merit_min_seconds", "gods.merit_max_seconds"]:
		Tuning.set_override(k, 10.0)
	var w2 := world(&"gods")
	var v2 := _view(w2)
	run(w2, 6.0, T.alive_still)
	v2.sync(10.0)
	check(absf(v2.decay - (1.0 - w2.realm.merit)) < 0.01, "view decay tracks the merit clock (%.2f)" % v2.decay)
	check(v2.signs["garland"] > 0.0, "garland sign under way at 60%% of the clock")
	_done(v2, w2)

func test_only_casts_shadows_as_decay() -> void:
	var w := world(&"gods")
	var v := _view(w)
	var casters: Array = []
	var stack: Array = [v]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D and (n as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and (n as GeometryInstance3D).visible:
			casters.append(n)
		stack.append_array(n.get_children())
	var stair: Node = v.builder.parts["stair"]
	for c in casters:
		check(stair.is_ancestor_of(c), "only the descent stair casts a shadow (%s)" % c.name)
	check(not casters.is_empty(), "the stair does")
	var lights: int = 0
	for n in stair.get_children():
		if n is DirectionalLight3D:
			lights += 1
			check((n as DirectionalLight3D).shadow_enabled, "the stair's light casts the hard shadow")
	eq(lights, 1, "the realm's only shadowing key light is at the stair")
	_done(v, w)

func test_presets_load() -> void:
	var prev := {}
	for name in W3DEnv.PRESETS:
		var q := W3DEnv.preset(name)
		eq(q["name"], name, "preset " + name)
		for k in ["render_scale", "sdfgi", "volumetric_fog", "ssr", "shadow_size", "particles", "leaves", "carpet", "indra", "msaa"]:
			check(q.has(k), "%s has %s" % [name, k])
		if not prev.is_empty():
			check(float(q["particles"]) >= float(prev["particles"]) and int(q["shadow_size"]) >= int(prev["shadow_size"]), "%s scales up from the one below" % name)
		prev = q
	check(not bool(W3DEnv.preset("low")["sdfgi"]) and bool(W3DEnv.preset("high")["sdfgi"]), "GI from high up")
	var c := W3DEnv.preset("ultra", true)
	for k in ["sdfgi", "volumetric_fog", "fog_volumes", "ssr", "taa"]:
		check(not bool(c[k]), "compat turns off " + k)
	Tuning.set_override("world3d.preset", "low")
	eq(W3DEnv.preset_name(), "low", "preset chosen from tuning")

func test_presets_scale_the_scene() -> void:
	Tuning.set_override("world3d.preset", "low")
	var w := world(&"gods")
	var v := _view(w)
	var lo := v.stats()
	_done(v, w)
	Tuning.set_override("world3d.preset", "ultra")
	w = world(&"gods")
	v = _view(w)
	var hi := v.stats()
	check(hi["instances"] > lo["instances"] and hi["particles"] > lo["particles"], "ultra draws more than low (%d/%d instances)" % [hi["instances"], lo["instances"]])
	check(not v.env_node.environment.sdfgi_enabled or v.q["sdfgi"], "environment follows the preset")
	_done(v, w)

func test_compat_variant_builds() -> void:
	W3DEnv.force_compat = true
	var w := world(&"gods")
	var v := _view(w)
	var e := v.env_node.environment
	check(v.compat, "compat detected")
	check(not e.sdfgi_enabled and not e.volumetric_fog_enabled and not e.ssr_enabled and not e.ssao_enabled, "Forward+-only features off")
	eq(v.stats()["fog_volumes"], 0, "no FogVolumes on the web")
	v.sync(1.0 / 60.0)
	_done(v, w)
	W3DEnv.force_compat = false

func test_reduced_motion_reaches_the_view() -> void:
	Tuning.set_override("accessibility.reduced_motion", true)
	var w := world(&"gods")
	var v := _view(w)
	v.sync(1.0 / 60.0)
	eq(v.motion, Tuning.f("accessibility.reduced_motion_scale", 0.3), "motion scale")
	var sky: ShaderMaterial = v.builder.sky_mat
	eq(sky.get_shader_parameter("motion"), v.motion, "shaders get the motion scale")
	_done(v, w)

func test_pipeline_picks_view_by_tier() -> void:
	var p := Pipeline.new()
	runner.add_child(p)
	var gods: Dictionary = JsonUtil.load_dict("res://data/realms/gods.json")["profile"]
	var hell: Dictionary = JsonUtil.load_dict("res://data/realms/hell.json")["profile"]
	p.apply_profile(hell)
	check(p.view is WorldView and not (p.view is World3DView), "grid realms keep the grid view")
	p.apply_profile(gods)
	check(p.view is World3DView, "gods draws on the free-3D tier")
	eq(p.view.get_parent(), p.viewport, "the view lives in the world viewport")
	p.apply_profile(hell)
	check(not (p.view is World3DView), "and back to the grid")
	p.queue_free()
	# only tiered realms change view
	for id in ["hell", "ghosts", "animals", "asuras", "humans", "bardo", "finale"]:
		var prof: Dictionary = JsonUtil.load_dict("res://data/realms/%s.json" % id).get("profile", {})
		check(not prof.has("tier"), "%s stays on the grid tier" % id)

func test_gem_rotation_rule() -> void:
	var Flora := load("res://render/tiers/world3d/build/flora.gd")
	# material(part) = GEMS[(part + tree) % 7]: root of tree 0 is gold, its trunk silver
	eq(Flora.gem_for(0, 0), "gold", "tree 0 root")
	eq(Flora.gem_for(1, 0), "silver", "tree 0 trunk")
	eq(Flora.gem_for(0, 1), "silver", "the next tree shifts by one")
	eq(Flora.gem_for(6, 1), "gold", "and wraps")
