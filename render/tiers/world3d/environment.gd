class_name W3DEnv
extends RefCounted
## Sky, GI, fog, post and quality presets for the free-3D tier.
##
## Quality presets live in tuning.json "world3d.presets" (low / medium / high /
## ultra). The preset in use is `world3d.preset`, or `--quality <name>` on the
## command line. On the Compatibility renderer (web) `world3d.compat` is laid
## over the preset: SDFGI, volumetric fog, FogVolumes, SSR, SSAO, FSR and TAA
## are Forward+ only there, so they are switched off before anything is built.
##
## A scene spec (data/scenes/<realm>.json) carries an "environment" block:
##   tonemap ("filmic" | "aces"), exposure, white, glow {intensity, strength,
##   bloom, hdr_threshold, hdr_scale, levels[7], blend}, ambient_energy,
##   sky_energy, sdfgi {energy, bounce, min_cell, normal_bias, probe_bias},
##   volumetric {density, albedo, emission, emission_energy, length, gi_inject,
##   anisotropy, sky_affect}, fog {color, density, sky_affect, height,
##   height_density, aerial}, ssr {fade_in, fade_out, depth_tolerance},
##   adjust {brightness, contrast, saturation}, dof {far, far_transition, amount}.

const PRESETS := ["low", "medium", "high", "ultra"]

## Tests set this to build the web (Compatibility) variant on the dummy renderer.
static var force_compat := false

## True on the Compatibility renderer (web, or WHEEL_DRIVER=opengl3): there is
## no RenderingDevice. The headless dummy renderer has none either, but builds
## the full (Forward+) scene unless force_compat is set.
static func is_compat() -> bool:
	if force_compat:
		return true
	return RenderingServer.get_rendering_device() == null and DisplayServer.get_name() != "headless"

static func preset_name() -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--quality")
	if i >= 0 and i + 1 < a.size() and PRESETS.has(a[i + 1]):
		return a[i + 1]
	var n := String(Tuning.v("world3d.preset", "high"))
	return n if PRESETS.has(n) else "high"

## The resolved settings for a preset (missing keys fall back to "high");
## compat = true lays world3d.compat over it.
static func preset(name: String, compat := false) -> Dictionary:
	var all: Dictionary = Tuning.v("world3d.presets", {})
	var q: Dictionary = (all.get("high", {}) as Dictionary).duplicate(true)
	q.merge(all.get(name, {}), true)
	q["name"] = name
	# tools: --w3d key=value,key=value overrides preset keys (look-dev)
	var a := OS.get_cmdline_user_args()
	var i := a.find("--w3d")
	if i >= 0 and i + 1 < a.size():
		for kv in a[i + 1].split(","):
			var parts := kv.split("=")
			if parts.size() == 2:
				q[parts[0]] = str_to_var(parts[1])
	if compat:
		var c: Dictionary = Tuning.v("world3d.compat", {})
		q.merge(c, true)
		var cap := float(c.get("particles_cap", 1.0))
		for k in ["particles", "carpet", "leaves", "hangings", "clouds", "dancers"]:
			q[k] = minf(float(q.get(k, 1.0)), maxf(cap, 0.25) if k != "particles" else cap)
		q["compat"] = true
	return q

static func _c(v, default := Color.WHITE) -> Color:
	if v is String and Color.html_is_valid(v):
		return Color.html(v)
	if v is Array and v.size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return default

## Build the Environment from the spec's "environment" block and the preset.
## `sky_mat` is the realm's sky material (the main light when there is no sun).
static func build(spec: Dictionary, q: Dictionary, sky_mat: Material) -> Environment:
	var es: Dictionary = spec.get("environment", {})
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_REALTIME if bool(es.get("sky_realtime", false)) else Sky.PROCESS_MODE_AUTOMATIC
	e.sky = sky
	e.background_energy_multiplier = float(es.get("sky_energy", 1.0))
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = float(es.get("ambient_energy", 1.0))
	e.ambient_light_sky_contribution = 1.0
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var tm := {"linear": Environment.TONE_MAPPER_LINEAR, "reinhard": Environment.TONE_MAPPER_REINHARDT,
		"filmic": Environment.TONE_MAPPER_FILMIC, "aces": Environment.TONE_MAPPER_ACES}
	e.tonemap_mode = tm.get(String(es.get("tonemap", "filmic")), Environment.TONE_MAPPER_FILMIC)
	e.tonemap_exposure = float(es.get("exposure", 1.0))
	e.tonemap_white = float(es.get("white", 6.0))
	# glow finishes halos, gems and rays; it must not wash the scene
	var g: Dictionary = es.get("glow", {})
	e.glow_enabled = bool(q.get("glow", true))
	e.glow_intensity = float(g.get("intensity", 0.6))
	e.glow_strength = float(g.get("strength", 1.0))
	e.glow_bloom = float(g.get("bloom", 0.0))
	e.glow_hdr_threshold = float(g.get("hdr_threshold", 1.2))
	e.glow_hdr_scale = float(g.get("hdr_scale", 2.0))
	var lv: Array = g.get("levels", [0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0])
	for i in range(mini(7, lv.size())):
		e.set_glow_level(i, float(lv[i]))
	var blends := {"additive": Environment.GLOW_BLEND_MODE_ADDITIVE, "screen": Environment.GLOW_BLEND_MODE_SCREEN,
		"softlight": Environment.GLOW_BLEND_MODE_SOFTLIGHT, "mix": Environment.GLOW_BLEND_MODE_MIX}
	e.glow_blend_mode = blends.get(String(g.get("blend", "screen")), Environment.GLOW_BLEND_MODE_SCREEN)
	# no contact darkening: weight and shadow are decay here
	e.ssao_enabled = false
	e.ssil_enabled = false
	# GI from emissive static geometry
	var gi: Dictionary = es.get("sdfgi", {})
	e.sdfgi_enabled = bool(q.get("sdfgi", false))
	if e.sdfgi_enabled:
		e.sdfgi_cascades = clampi(int(q.get("sdfgi_cascades", 4)), 1, 8)
		e.sdfgi_min_cell_size = float(gi.get("min_cell", 0.3))
		e.sdfgi_use_occlusion = true
		e.sdfgi_bounce_feedback = float(gi.get("bounce", 0.6))
		e.sdfgi_energy = float(gi.get("energy", 1.3))
		e.sdfgi_read_sky_light = true
		e.sdfgi_normal_bias = float(gi.get("normal_bias", 1.1))
		e.sdfgi_probe_bias = float(gi.get("probe_bias", 1.1))
		e.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	# luminous air
	var vf: Dictionary = es.get("volumetric", {})
	e.volumetric_fog_enabled = bool(q.get("volumetric_fog", false))
	if e.volumetric_fog_enabled:
		e.volumetric_fog_density = float(vf.get("density", 0.004))
		e.volumetric_fog_albedo = _c(vf.get("albedo", "#fff6e6"))
		e.volumetric_fog_emission = _c(vf.get("emission", "#ffe9b8"))
		e.volumetric_fog_emission_energy = float(vf.get("emission_energy", 0.4))
		e.volumetric_fog_length = float(vf.get("length", 120.0))
		e.volumetric_fog_gi_inject = float(vf.get("gi_inject", 0.5))
		e.volumetric_fog_anisotropy = float(vf.get("anisotropy", 0.2))
		e.volumetric_fog_sky_affect = float(vf.get("sky_affect", 0.0))
		e.volumetric_fog_ambient_inject = float(vf.get("ambient_inject", 0.3))
		e.volumetric_fog_detail_spread = 2.0
		RenderingServer.environment_set_volumetric_fog_volume_size(int(q.get("fog_size", 128)), int(q.get("fog_depth", 64)))
	# depth fog: luminous, never grey (also the web fallback for the volumetric air)
	var fg: Dictionary = es.get("fog", {})
	e.fog_enabled = not fg.is_empty()
	if e.fog_enabled:
		e.fog_light_color = _c(fg.get("color", "#fff2d8"))
		e.fog_light_energy = float(fg.get("energy", 1.0))
		e.fog_density = float(fg.get("density", 0.002))
		e.fog_sky_affect = float(fg.get("sky_affect", 0.0))
		e.fog_aerial_perspective = float(fg.get("aerial", 0.3))
		e.fog_height = float(fg.get("height", -20.0))
		e.fog_height_density = float(fg.get("height_density", 0.0))
	# reflections on lapis and water
	var sr: Dictionary = es.get("ssr", {})
	e.ssr_enabled = bool(q.get("ssr", false))
	if e.ssr_enabled:
		e.ssr_max_steps = int(q.get("ssr_steps", 64))
		e.ssr_fade_in = float(sr.get("fade_in", 0.15))
		e.ssr_fade_out = float(sr.get("fade_out", 2.0))
		e.ssr_depth_tolerance = float(sr.get("depth_tolerance", 0.3))
	var ad: Dictionary = es.get("adjust", {})
	if not ad.is_empty():
		e.adjustment_enabled = true
		e.adjustment_brightness = float(ad.get("brightness", 1.0))
		e.adjustment_contrast = float(ad.get("contrast", 1.0))
		e.adjustment_saturation = float(ad.get("saturation", 1.0))
	return e

## Camera attributes: exposure locked (no day, no dark), far DOF on vistas.
static func camera_attributes(spec: Dictionary, q: Dictionary) -> CameraAttributesPractical:
	var es: Dictionary = spec.get("environment", {})
	var d: Dictionary = es.get("dof", {})
	var ca := CameraAttributesPractical.new()
	ca.auto_exposure_enabled = false
	ca.dof_blur_far_enabled = bool(q.get("dof", false)) and not d.is_empty()
	if ca.dof_blur_far_enabled:
		ca.dof_blur_far_distance = float(d.get("far", 90.0))
		ca.dof_blur_far_transition = float(d.get("far_transition", 160.0))
		ca.dof_blur_amount = float(d.get("amount", 0.04))
	return ca

## Viewport settings for the preset. Returns the previous values so the grid
## tier can get them back (restore_viewport).
static func apply_viewport(vp: Viewport, q: Dictionary) -> Dictionary:
	if vp == null:
		return {}
	var old := {"scale": vp.scaling_3d_scale, "mode": vp.scaling_3d_mode, "msaa": vp.msaa_3d,
		"taa": vp.use_taa, "ssaa": vp.screen_space_aa, "lod": vp.mesh_lod_threshold}
	var compat := bool(q.get("compat", false))
	vp.scaling_3d_scale = clampf(float(q.get("render_scale", 1.0)), 0.25, 2.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if bool(q.get("fsr", false)) and not compat and vp.scaling_3d_scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	var ms := {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X}
	vp.msaa_3d = ms.get(int(q.get("msaa", 0)), Viewport.MSAA_DISABLED)
	vp.use_taa = bool(q.get("taa", false)) and not compat
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(q.get("fxaa", false)) else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.mesh_lod_threshold = float(q.get("lod_threshold", 1.0))
	RenderingServer.directional_shadow_atlas_set_size(int(q.get("shadow_size", 2048)), true)
	return old

static func restore_viewport(vp: Viewport, old: Dictionary) -> void:
	if vp == null or old.is_empty():
		return
	vp.scaling_3d_scale = old["scale"]
	vp.scaling_3d_mode = old["mode"]
	vp.msaa_3d = old["msaa"]
	vp.use_taa = old["taa"]
	vp.screen_space_aa = old["ssaa"]
	vp.mesh_lod_threshold = old["lod"]
