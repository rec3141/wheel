extends W3DActor
## The garland (heaven.md P26): the hidden salient carried inside the dance,
## and the realm's first great sign of decay. A loop of strung blossoms that
## floats, turning slowly, the brightest thing in the dance while it is fresh.
## Wilt comes from the sim (sprite_level = garland_wilt step, tint toward
## brown) and the view's garland sign: emission goes out, petals brown and
## droop, the loop sags, a petal falls now and then.

static var _flower: Mesh
var ring: MultiMeshInstance3D
var mat: ShaderMaterial
var petals: GPUParticles3D
var n := 30
var radius := 0.32
var _last_level := 0

func setup(v, ent: Entity) -> void:
	super(v, ent)
	if _flower == null:
		_flower = MeshKit.blossom(2, 6, Color(0.6, 0, 0))
	mat = view.mats.make("lotus", {"emission_energy": 3.2, "bob": 0.0})
	var xfs: Array = []
	var custom: Array = []
	var cols := [Color(1.0, 0.62, 0.08), Color(1.0, 0.85, 0.15), Color(1.0, 0.36, 0.12), Color(1.0, 0.95, 0.85)]
	for i in range(n):
		var a := TAU * float(i) / n
		var p := Vector3(cos(a) * radius, 0.0, sin(a) * radius)
		var b := Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, PI * 0.5)
		xfs.append(Transform3D(b.scaled(Vector3.ONE * 0.075), p))
		var c: Color = cols[i % cols.size()]
		custom.append(Color(float(i) / n, c.r, c.g, c.b))
	ring = MeshKit.multi(_flower, xfs, mat, [], custom)
	add_child(ring)
	# a few petals falling from it once it begins to wilt
	petals = GPUParticles3D.new()
	petals.amount = 12
	petals.lifetime = 3.0
	petals.emitting = false
	petals.one_shot = true
	petals.explosiveness = 0.6
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = radius
	pm.emission_ring_inner_radius = radius * 0.8
	pm.emission_ring_height = 0.05
	pm.emission_ring_axis = Vector3.UP
	pm.gravity = Vector3(0, -0.6, 0)
	pm.angular_velocity_min = -90.0
	pm.angular_velocity_max = 90.0
	pm.scale_min = 0.8
	pm.scale_max = 1.2
	pm.color = Color(0.75, 0.45, 0.3)
	petals.process_material = pm
	var pq := QuadMesh.new()
	pq.size = Vector2(0.04, 0.03)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.85, 0.55, 0.35)
	pmat.vertex_color_use_as_albedo = true
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pq.material = pmat
	petals.draw_pass_1 = pq
	add_child(petals)
	no_shadow(self)

func sync(v, ent: Entity, dt: float) -> void:
	super(v, ent, dt)
	var t: float = v.time
	var m: float = v.motion
	var steps := maxf(1.0, Tuning.f("gods.garland_steps", 4) - 1.0)
	var sim_wilt := clampf(float(ent.sprite_level) / steps, 0.0, 1.0)
	var wilt := maxf(sim_wilt, float(v.signs.get("garland", 0.0)))
	position.y = 1.05 + sin(t * 0.9 * m) * 0.04 * m - wilt * 0.15
	rotation = Vector3(0.35 + wilt * 0.3, t * 0.25 * m, 0.1)
	scale = Vector3(1.0, 1.0 - wilt * 0.3, 1.0 + wilt * 0.15)
	mat.set_shader_parameter("wilt", wilt)
	mat.set_shader_parameter("light_level", v.light_value)
	# a step of wilting lets a few petals go
	if ent.sprite_level != _last_level:
		_last_level = ent.sprite_level
		petals.restart()
		petals.emitting = true
	if v.signs.get("garland", 0.0) > 0.5 and not petals.emitting and fposmod(t, 6.0) < dt:
		petals.restart()
