extends W3DActor
## A body of light (heaven.md P16, P29): a dancing deva or apsara. Worldly
## beings in court dress, scarves and jewellery (no bodhisattva iconography,
## §7.1): a gold self-lit body, a long flared skirt with kirikane lines, arms
## in a slow dance, two silk scarves that keep moving with no wind, a fine
## spoked halo. Feet never touch the ground; no shadow; no blink.
##
## From entity state: position (the dance ring), velocity (facing), sprite
## (apsara_a/b/c picks the robe colours), tint, alpha. From the view's decay
## signs: body_dims (radiance fades, halo spokes thin), soil (garments dull),
## companions (they turn their faces from the player), shadow (feet settle
## to the ground). The melt warps them into gold ribbons.

const ROBES := {
	"apsara_a": ["#d8432b", "#2f8f5b", "#ffb0a0"],
	"apsara_b": ["#2f6fd0", "#f3ead6", "#ffd27a"],
	"apsara_c": ["#2f8f5b", "#d8432b", "#f6d3d8"],
}
static var _meshes: Dictionary = {}

var body: MeshInstance3D
var arm_l: Node3D
var arm_r: Node3D
var halo: MeshInstance3D
var scarves: Array = []
var body_mat: ShaderMaterial
var halo_mat: ShaderMaterial
var phase := 0.0
var hover := 0.05

static func _build_meshes() -> void:
	if not _meshes.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# skirt: long, flared at the hem, gathered at the waist (robe, COLOR.r = 0)
	var skirt := [Vector2(0.0, 0.0), Vector2(0.34, 0.0), Vector2(0.33, 0.04), Vector2(0.27, 0.22), Vector2(0.21, 0.5),
		Vector2(0.165, 0.8), Vector2(0.135, 0.98), Vector2(0.14, 1.0)]
	MeshKit.lathe_into(st, skirt, 28, Transform3D.IDENTITY, 0, 0, 0.0, Color(0, 0, 0))
	# torso, neck, head (skin, COLOR.r = 1); slender, long-necked
	var torso := [Vector2(0.135, 0.97), Vector2(0.15, 1.08), Vector2(0.175, 1.22), Vector2(0.19, 1.33), Vector2(0.15, 1.39),
		Vector2(0.06, 1.44), Vector2(0.05, 1.5), Vector2(0.085, 1.55), Vector2(0.1, 1.61), Vector2(0.097, 1.67), Vector2(0.075, 1.72), Vector2(0.0, 1.745)]
	MeshKit.lathe_into(st, torso, 24, Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 1.0, 0.78)), Vector3.ZERO), 0, 0, 0.0, Color(1, 0, 0))
	# topknot and crown (gold-ish robe colour channel = 0 so kirikane shows)
	MeshKit.lathe_into(st, [Vector2(0.0, 1.71), Vector2(0.06, 1.74), Vector2(0.05, 1.82), Vector2(0.0, 1.85)], 12, Transform3D.IDENTITY, 0, 0, 0.0, Color(0, 0, 0))
	# sash at the waist and a broad necklace
	MeshKit.lathe_into(st, [Vector2(0.15, 0.93), Vector2(0.17, 0.97), Vector2(0.155, 1.02)], 24, Transform3D.IDENTITY, 0, 0, 0.0, Color(0, 0, 0))
	MeshKit.lathe_into(st, [Vector2(0.06, 1.42), Vector2(0.17, 1.36), Vector2(0.15, 1.33), Vector2(0.06, 1.4)], 24, Transform3D(Basis.IDENTITY.scaled(Vector3(1, 1, 0.8)), Vector3.ZERO), 0, 0, 0.0, Color(0, 0, 0))
	st.generate_normals()
	_meshes["body"] = st.commit()
	# an arm from the shoulder (origin) along -Y, gently bent; skin
	var pts := MeshKit.bezier(Vector3.ZERO, Vector3(0.05, -0.2, 0.02), Vector3(0.12, -0.42, 0.08), Vector3(0.1, -0.62, 0.16), 8)
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshKit.tube_into(st2, pts, MeshKit.taper(pts.size(), 0.045, 0.028), 8, Transform3D.IDENTITY, true, Color(1, 0, 0))
	st2.generate_normals()
	_meshes["arm"] = st2.commit()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_meshes["halo"] = q

func setup(v, ent: Entity) -> void:
	super(v, ent)
	_build_meshes()
	phase = float(ent.id) * 1.37
	var robe: Array = ROBES.get(String(ent.sprite), ROBES["apsara_a"])
	var key := "deva_" + String(ent.sprite)
	body_mat = view.mats.get_mat(key)
	if body_mat == null:
		body_mat = view.mats.make("deva_body", {"robe": robe[0], "robe2": robe[1]}, key)
	body = MeshKit.inst(_meshes["body"], body_mat)
	add_child(body)
	arm_l = Node3D.new()
	arm_l.position = Vector3(0.0, 1.35, -0.17)
	body.add_child(arm_l)
	arm_l.add_child(MeshKit.inst(_meshes["arm"], body_mat))
	arm_r = Node3D.new()
	arm_r.position = Vector3(0.0, 1.35, 0.17)
	body.add_child(arm_r)
	var ar := MeshKit.inst(_meshes["arm"], body_mat)
	ar.scale = Vector3(1, 1, -1)
	arm_r.add_child(ar)
	halo_mat = view.mats.make("halo", {"kind": 1, "spokes": 280.0, "energy": 1.8})
	halo = MeshKit.inst(_meshes["halo"], halo_mat)
	halo.scale = Vector3.ONE * 0.95
	halo.position = Vector3(-0.12, 1.63, 0)
	body.add_child(halo)
	# two scarves: from the shoulders, looping down and streaming behind
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var wd := PackedFloat32Array()
		for i in range(18):
			var t := float(i) / 17.0
			var p := Vector3(-0.08 - t * 0.9, 1.38 - sin(t * PI) * 0.75 - t * 0.35, side * (0.2 + t * 0.35))
			pts.append(p)
			wd.append(lerpf(0.09, 0.16, t))
		var sm: ShaderMaterial = view.mats.make("ribbon", {"col": robe[2], "col2": "#fff4e0", "flutter": 0.16, "flutter_hz": 0.35, "wavelength": 1.3, "phase": phase + side, "self_light": 0.6})
		var rb := MeshKit.inst(MeshKit.ribbon(pts, wd, Vector3(0, 0, 1)), sm)
		body.add_child(rb)
		scarves.append(rb)
	no_shadow(self)

func sync(v, ent: Entity, dt: float) -> void:
	super(v, ent, dt)
	var t: float = v.time
	var m: float = v.motion
	var s: Dictionary = v.signs
	var settle: float = s.get("shadow", 0.0)
	# feet off the ground; at the shadow sign they settle onto it
	position.y = hover * (1.0 - settle) + sin(t * 1.1 * m + phase) * 0.03 * m * (1.0 - settle)
	scale = Vector3.ONE * ent.scale * 1.0
	# face along the dance, with a slow turning sway; companions turn away
	var dir := ent.vel
	var yaw := atan2(-dir.y, dir.x) if dir.length() > 0.01 else rotation.y
	var away: float = s.get("companions", 0.0)
	if away > 0.0:
		var to_p: Vector2 = v.w.player.pos - ent.pos
		var yaw_away := atan2(to_p.y, -to_p.x)
		yaw = lerp_angle(yaw, yaw_away, away * 0.8)
	rotation.y = yaw + sin(t * 0.7 * m + phase) * 0.5 * m
	body.rotation.z = sin(t * 0.9 * m + phase) * 0.05 * m
	arm_l.rotation = Vector3(sin(t * 0.8 * m + phase) * 0.3 - 2.3, 0.0, sin(t * 0.6 * m + phase) * 0.2)
	arm_r.rotation = Vector3(-sin(t * 0.8 * m + phase + 1.0) * 0.4 + 0.9, 0.0, 0.3)
	body_mat.set_shader_parameter("body_light", 1.0 - 0.55 * float(s.get("body_dims", 0.0)))
	body_mat.set_shader_parameter("soil", float(s.get("soil", 0.0)))
	body_mat.set_shader_parameter("light_level", v.light_value)
	body_mat.set_shader_parameter("melt", v.melt if v.melt_stage >= 2 else 0.0)
	halo_mat.set_shader_parameter("thin", float(s.get("body_dims", 0.0)))
	halo_mat.set_shader_parameter("opacity", ent.alpha)
	for sc in scarves:
		(sc as MeshInstance3D).material_override.set_shader_parameter("body_light", 1.0 - 0.5 * float(s.get("body_dims", 0.0)))
