extends T
## 3D asset pipeline: lock licence policy, fallbacks without the fetch, generated-model
## normalisation and budgets (render/assets3d.gd, tools/assets3d/).

const MISSING_ROOT := "res://tests/__no_assets3d__"

func _lock_with(entry: Dictionary) -> Dictionary:
	return {"version": 1, "assets": {"thing": entry}}

func _cc0() -> Dictionary:
	return {"source": "polyhaven", "kind": "material", "licence": "CC0-1.0",
		"licence_seen": "https://polyhaven.com/license says CC0"}

func test_lock_rejects_non_cc0() -> void:
	var ok := Assets3D.parse_lock(_lock_with(_cc0()))
	check(ok["assets"].has("thing") and ok["errors"].is_empty(), "a CC0 entry is accepted")
	var bad := _cc0()
	bad["licence"] = "CC-BY-4.0"
	var r := Assets3D.parse_lock(_lock_with(bad))
	check(not r["assets"].has("thing"), "a CC-BY entry is refused")
	check(r["errors"].size() == 1 and str(r["errors"][0]).contains("CC-BY-4.0"), "the refusal names the licence seen")
	var unseen := _cc0()
	unseen.erase("licence_seen")
	check(not Assets3D.parse_lock(_lock_with(unseen))["assets"].has("thing"), "CC0 without evidence is refused")
	var nolic := _cc0()
	nolic.erase("licence")
	check(not Assets3D.parse_lock(_lock_with(nolic))["assets"].has("thing"), "no licence is refused")
	check(not Assets3D.parse_lock({"assets": []})["errors"].is_empty(), "a malformed lock is an error")

func test_committed_lock_is_all_cc0() -> void:
	Assets3D.reset()
	var l := Assets3D.lock()
	check(l["errors"].is_empty(), "committed lock parses without errors: %s" % str(l["errors"]))
	check(Assets3D.ids("material").size() >= 10, "starter lock has materials")
	check(Assets3D.ids("hdri").size() >= 2, "starter lock has HDRIs")
	for id in Assets3D.ids():
		eq(str(Assets3D.entry(id).get("licence", "")), "CC0-1.0", "%s is CC0" % id)

func test_fallback_when_files_missing() -> void:
	Assets3D.reset(MISSING_ROOT)
	var m := Assets3D.material("gold_leaf")
	check(m != null and Assets3D.is_fallback(m), "missing material gives a fallback")
	check(m.metallic > 0.9, "fallback uses the lock's fallback metallic (gold)")
	check(m.albedo_color.r > m.albedo_color.b, "fallback uses the lock's fallback colour (gold)")
	check(not Assets3D.available("gold_leaf"), "missing files are not available")
	var unknown := Assets3D.material("no_such_material")
	check(Assets3D.is_fallback(unknown), "unknown id gives a fallback")
	check(Assets3D.material("gold_leaf") == m, "materials are cached")
	var glass := Assets3D.material("glass_smudged")
	check(glass.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "glass fallback stays transparent")
	var env := Assets3D.environment("sky_clear")
	check(env.sky != null and env.has_meta("assets3d_fallback"), "missing HDRI gives a procedural sky")
	var node := Assets3D.model("no_such_model")
	check(Assets3D.is_fallback(node) and node.get_child_count() == 1, "missing model gives a placeholder")
	node.free()
	var gen := Assets3D.generated("no_such_generated")
	check(Assets3D.is_fallback(gen), "missing generated model gives a placeholder")
	gen.free()
	Assets3D.reset()

func test_procedural_water_needs_no_files() -> void:
	Assets3D.reset(MISSING_ROOT)
	var w := Assets3D.material("water_ripples")
	check(not Assets3D.is_fallback(w), "water is built at runtime")
	check(w.normal_enabled and w.normal_texture != null, "water has a normal map")
	Assets3D.reset()

func test_normalise_generated() -> void:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2, 4, 3)   # z-up source: 3 m tall along +Z
	mi.mesh = box
	mi.position = Vector3(5, 1, 7)
	root.add_child(mi)
	var nm := Assets3D.normalise(root, {"up_axis": "+z", "target_height_m": 1.5, "pivot": "bottom_center"})
	var b := Assets3D.mesh_aabb(root, Assets3D.normal_transform(nm))
	check(absf(b.size.y - 1.5) < 0.001, "scaled to the target height (got %f)" % b.size.y)
	check(absf(b.position.y) < 0.001, "pivot at the bottom (got %f)" % b.position.y)
	check(absf(b.get_center().x) < 0.001 and absf(b.get_center().z) < 0.001, "pivot centred")
	check(absf(b.size.z - 2.0) < 0.001, "old +Y became depth (got %f)" % b.size.z)
	root.free()

func test_validate_budget() -> void:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	mi.mesh = box   # 12 triangles
	root.add_child(mi)
	check(Assets3D.validate_model(root, 100, 2048).is_empty(), "a box is within 100 triangles")
	var p := Assets3D.validate_model(root, 10, 2048)
	check(p.size() == 1 and str(p[0]).contains("over budget"), "12 triangles break a budget of 10")
	check(not Assets3D.validate_model(Node3D.new(), 10, 2048).is_empty(), "an empty model is a problem")
	root.free()
