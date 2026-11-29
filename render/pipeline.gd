class_name Pipeline
extends Control
## World camera -> low-res SubViewport -> post pass -> safety limiter ->
## nearest upscale to native. UI is drawn on top at native resolution by
## Main (a CanvasLayer), so it never passes through any of this.
##
##   viewport (world, profile resolution or "native")
##     -> _post_vp[0] (post.gdshader, same resolution; a second buffer is
##        added only for feedback effects: the god-realm melt ping-pongs)
##     -> _safe_vp[0|1] (safety_state.gdshader on a 16 x 9 grid, ping-pong)
##     -> screen (safety.gdshader at native resolution, nearest upscale)
##
## The realm profile drives everything (data/realms/<id>.json "profile"):
##   resolution [w, h] | "native", palette, dither, fog, light, fov_deg,
##   post: ["echo" | "dichromat" | "scent" | "bloom" | "melt" | "sharpen" |
##          "sterile" | "fisheye" | "vignette"], post_params {...},
##   dynamic_lights (bool, light entities light the walls).
## Missing post_params fall back to Tuning "render.<key>". See
## data/render/presets.json for one reference profile per realm and body.
##
## A profile with no post effects, no palette and no dither (Human) skips
## the post pass entirely: world -> safety -> screen.
##
## Reduced motion (Tuning accessibility.reduced_motion) scales the moving and
## flashing part of every effect by accessibility.reduced_motion_scale.
## Rebirth: apply_profile() captures the last frame and cross-fades it into
## the new realm while the scalar effect strengths blend old -> new.
##
## Bus: listens to echo_click (bat ring), melt {amount, stage} (god realm),
## screen_flash {color | colors, seconds}.

const POST_SHADER := preload("res://render/post.gdshader")
const SAFETY_SHADER := preload("res://render/safety.gdshader")
const SAFETY_STATE_SHADER := preload("res://render/safety_state.gdshader")
## Scalar post uniforms blended across a rebirth transition.
const BLEND := ["saturation", "vignette", "fisheye", "fx_dichromat", "fx_bloom", "fx_sharpen", "fx_sterile", "grade"]

var viewport: SubViewport
var view: WorldView
var screen: TextureRect
var post: ShaderMaterial          ## post material of buffer 0
var profile: Dictionary = {}
var effects: Array = []           ## the profile's post list
var motion := 1.0                 ## reduced-motion scale in effect

var _post_vp: Array[SubViewport] = []
var _post_mat: Array[ShaderMaterial] = []
var _post_rect: Array[TextureRect] = []
var _cur := 0
var _feedback := false
var _bypass := false
var _safe_vp: Array[SubViewport] = []
var _safe_mat: Array[ShaderMaterial] = []
var _safe_cur := 0
var _safe_reset := 2
var _native := false
var _scale := 1.0      ## internal resolution = screen * _scale ("native*2" supersamples)
var _frames := 0
var _time := 0.0
var _clicks: Array = []           ## render-time seconds of recent bat clicks
var _melt := 0.0
var _melt_target := 0.0
var _xfade := 0.0
var _xfade_len := 1.6
var _from: Dictionary = {}
var _to: Dictionary = {}
var _flash_queue: Array = []      ## [[Color, seconds], ...]
var _flash_left := 0.0
var _flash_color := Color(0, 0, 0, 0)
var _tinted := false
## True: realm.screen_tint is drawn here, under the safety limiter, so the
## HUD should not draw it again over the top.
static var handles_screen_tint := true

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(320, 180)
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(viewport)
	view = WorldView.new()
	viewport.add_child(view)
	_add_post_buffer()
	post = _post_mat[0]
	var grid: Array = Tuning.v("safety.grid", [16, 9])
	for i in range(2):
		var vp := SubViewport.new()
		vp.disable_3d = true
		vp.size = Vector2i(int(grid[0]), int(grid[1]))
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		var r := ColorRect.new()
		r.size = Vector2(vp.size)
		var m := ShaderMaterial.new()
		m.shader = SAFETY_STATE_SHADER
		m.set_shader_parameter("grid", Vector2(vp.size))
		r.material = m
		vp.add_child(r)
		_safe_vp.append(vp)
		_safe_mat.append(m)
	screen = TextureRect.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.texture = _post_vp[0].get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.material = ShaderMaterial.new()
	screen.material.shader = SAFETY_SHADER
	add_child(screen)
	get_viewport().size_changed.connect(_fit)
	_fit()
	Bus.subscribe(&"echo_click", _on_click)
	Bus.subscribe(&"melt", _on_melt)
	Bus.subscribe(&"screen_flash", _on_flash)

func _add_post_buffer() -> void:
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = viewport.size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(vp)
	# keep post buffers before the safety viewports so they render first
	move_child(vp, viewport.get_index() + _post_vp.size() + 1)
	var r := TextureRect.new()
	r.texture = viewport.get_texture()
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size = Vector2(vp.size)
	var m: ShaderMaterial
	if _post_mat.is_empty():
		m = ShaderMaterial.new()
		m.shader = POST_SHADER
	else:
		m = _post_mat[0].duplicate()
	m.set_shader_parameter("src", viewport.get_texture())
	r.material = m
	vp.add_child(r)
	_post_vp.append(vp)
	_post_mat.append(m)
	_post_rect.append(r)

func _fit() -> void:
	# Parent is a plain Node, so anchors have nothing to fill: size by hand.
	size = get_viewport().get_visible_rect().size
	screen.size = size
	if _native:
		var want := size * _scale
		var cap: Array = Tuning.v("render.max_internal", [3840, 2160])
		var k := minf(1.0, minf(float(cap[0]) / maxf(1.0, want.x), float(cap[1]) / maxf(1.0, want.y)))
		_resize(Vector2i(maxi(1, int(want.x * k)), maxi(1, int(want.y * k))))

func _resize(res: Vector2i) -> void:
	viewport.size = res
	for i in range(_post_vp.size()):
		_post_vp[i].size = res
		_post_rect[i].size = Vector2(res)
	_uni("src_size", Vector2(res))

## Set a post uniform on every post buffer.
func _uni(param_name: String, value) -> void:
	for m in _post_mat:
		m.set_shader_parameter(param_name, value)

static func motion_scale() -> float:
	var rm := bool(Tuning.v("accessibility.reduced_motion", false))
	return Tuning.f("accessibility.reduced_motion_scale", 0.3) if rm else 1.0

## Profile value: post_params first, then Tuning "render.<key>".
static func param(pp: Dictionary, key: String, default = 0.0):
	return pp.get(key, Tuning.v("render." + key, default))

func apply_profile(p: Dictionary) -> void:
	_capture_transition()
	_pick_view(p)
	profile = p
	effects = p.get("post", [])
	var pp: Dictionary = p.get("post_params", {})
	motion = motion_scale()
	var res = p.get("resolution", [320, 180])
	# The resolution ladder: tiny in Hell, supersampled toward 4K in the god realm.
	# "native" = screen size; "native*2" = twice it (capped at render.max_internal),
	# filtered down smoothly; [w, h] = fixed low resolution, upscaled nearest.
	_native = res is String and String(res).begins_with("native")
	_scale = float(String(res).get_slice("*", 1)) if _native and String(res).contains("*") else 1.0
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _scale > 1.0 else CanvasItem.TEXTURE_FILTER_NEAREST
	if _native:
		_fit()
	else:
		_resize(Vector2i(int(res[0]), int(res[1])))
	var pal := Assets.palette(String(p.get("palette", "")))
	_uni("palette", pal)
	_uni("palette_size", pal.get_width() if pal else 0)
	var to := {}
	_uni("dither", float(p.get("dither", pp.get("dither", 0.0))))
	to["fisheye"] = float(pp.get("fisheye", 0.0)) if (effects.has("fisheye") or pp.has("fisheye")) else 0.0
	to["saturation"] = float(pp.get("saturation", 1.0))
	to["grade"] = Color(String(pp.get("grade", "#ffffff")))
	to["vignette"] = float(pp.get("vignette", 0.0))
	to["fx_dichromat"] = float(param(pp, "dichromat", 1.0)) if effects.has("dichromat") else 0.0
	to["fx_bloom"] = float(param(pp, "bloom", 1.0)) if effects.has("bloom") else 0.0
	to["fx_sharpen"] = float(param(pp, "sharpen", 0.6)) if effects.has("sharpen") else 0.0
	to["fx_sterile"] = float(param(pp, "sterile", 1.0)) if effects.has("sterile") else 0.0
	_uni("motion_scale", motion)
	# bat
	_uni("fx_echo", 1.0 if effects.has("echo") else 0.0)
	for k in ["echo_speed", "echo_fade", "echo_range", "echo_fill", "echo_front", "echo_edge"]:
		_uni(k, float(param(pp, k, 1.0)))
	for k in ["echo_color", "echo_mark_color", "sterile_color"]:
		if pp.has(k) or Tuning.v("render." + k) != null:
			_uni(k, Color(String(param(pp, k, "#ffffff"))))
	_clicks.clear()
	_uni("click_age", PackedFloat32Array([-1.0, -1.0, -1.0, -1.0]))
	# moth
	_uni("bloom_threshold", float(param(pp, "bloom_threshold", 0.6)))
	_uni("bloom_radius", float(param(pp, "bloom_radius", 10.0)))
	# gods
	_uni("melt_warp", float(param(pp, "melt_warp", 1.5)))
	_melt = 0.0
	_melt_target = 0.0
	_feedback = effects.has("melt")
	if _feedback:
		_ensure_feedback()
	_uni("melt", 0.0)
	# blend scalars from what was on screen into the new profile
	if _xfade > 0.0:
		for k in BLEND:
			_from[k] = post.get_shader_parameter(k)
			if _from[k] == null:
				_from[k] = to[k]
	_to = to
	for k in to:
		_uni(k, to[k] if _xfade <= 0.0 else _from[k])
	_bypass = false

## The view tier (docs/FIDELITY.md): profile "tier" names a view script in
## TIER_VIEWS; anything else is drawn by the grid view (WorldView).
const TIER_VIEWS := {"world3d": "res://render/tiers/world3d/world3d_view.gd"}

func _pick_view(p: Dictionary) -> void:
	var path: String = TIER_VIEWS.get(String(p.get("tier", "")), "")
	var want: Script = load(path) if path != "" else WorldView
	if view and view.get_script() == want:
		return
	if view:
		view.teardown()
		viewport.remove_child(view)
		view.queue_free()
	view = want.new()
	viewport.add_child(view)

func _ensure_feedback() -> void:
	if _post_vp.size() < 2:
		_add_post_buffer()
		_post_rect[1].texture = viewport.get_texture()

## Grab the frame on screen now so the next realm can fade in over it.
func _capture_transition() -> void:
	if _frames < 3 or DisplayServer.get_name() == "headless":
		return
	var tex: Texture2D = screen.texture
	if tex == null:
		return
	var img := tex.get_image()
	if img == null:
		return
	_uni("xfade_tex", ImageTexture.create_from_image(img))
	_xfade_len = maxf(0.05, Tuning.f("render.transition_seconds", 1.6))
	_xfade = 1.0
	_uni("xfade", 1.0)

func _on_click(_d: Dictionary) -> void:
	_clicks.push_front(_time)
	if _clicks.size() > 4:
		_clicks.pop_back()

func _on_melt(d: Dictionary) -> void:
	_melt_target = clampf(float(d.get("amount", 0.0)), 0.0, 1.0) * Tuning.f("render.melt_max", 0.93)
	if _melt_target > 0.0 and not _feedback:
		_feedback = true
		_ensure_feedback()
	if view:
		view.set_melt(float(d.get("amount", 0.0)), int(d.get("stage", 0)))

func _on_flash(d: Dictionary) -> void:
	var secs := float(d.get("seconds", 0.25))
	var cols: Array = d.get("colors", [d.get("color", "#ffffff")])
	for c in cols:
		_flash_queue.append([Color(String(c)), secs])

func _process(delta: float) -> void:
	_frames += 1
	_tool_flash()
	_tool_swap()
	_time += delta
	_uni("time_s", _time)
	# bat clicks
	if effects.has("echo"):
		var ages := PackedFloat32Array([-1.0, -1.0, -1.0, -1.0])
		for i in range(_clicks.size()):
			ages[i] = _time - float(_clicks[i])
		_uni("click_age", ages)
	# melt eases toward the realm's amount
	var ease_s := Tuning.f("render.melt_ease_seconds", 1.0)
	_melt = move_toward(_melt, _melt_target, delta / maxf(0.01, ease_s))
	_uni("melt", _melt)
	# rebirth cross-fade
	if _xfade > 0.0:
		_xfade = maxf(0.0, _xfade - delta / _xfade_len)
		var k := _xfade * _xfade
		_uni("xfade", k)
		for p in _to:
			var a = _from.get(p, _to[p])
			_uni(p, a.lerp(_to[p], 1.0 - k) if a is Color else lerpf(float(a), float(_to[p]), 1.0 - k))
	# flashes (the safety pass limits how fast these can actually change)
	if _flash_left <= 0.0 and not _flash_queue.is_empty():
		var f: Array = _flash_queue.pop_front()
		_flash_color = f[0]
		_flash_left = f[1]
	var fl := Color(0, 0, 0, 0)
	if _flash_left > 0.0:
		_flash_left -= delta
		fl = Color(_flash_color, 1.0)
	# a realm's full-screen tint (the god realm's fall) goes through here too,
	# so the limiter sees it
	if view and view.w and view.w.realm and view.w.realm.get("screen_tint") is Color:
		var tint: Color = view.w.realm.screen_tint
		if tint.a > fl.a:
			fl = tint
	_tinted = fl.a > 0.0
	_uni("flash", fl)
	# tools: preview the melt without the god realm
	var pp: Dictionary = profile.get("post_params", {})
	if pp.has("melt_preview") and view:
		_melt_target = float(pp["melt_preview"]) * Tuning.f("render.melt_max", 0.93)
		view.set_melt(float(pp["melt_preview"]), int(pp.get("melt_preview_stage", 1)))
	_route(delta)

## Wire this frame's buffers: which post buffer renders, what the safety
## passes read.
func _route(delta: float) -> void:
	var plain := effects.is_empty() and int(post.get_shader_parameter("palette_size")) == 0 \
		and float(post.get_shader_parameter("dither")) <= 0.0 and _xfade <= 0.0 \
		and not _tinted and _melt <= 0.0
	var src: Texture2D
	if plain:
		for vp in _post_vp:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		src = viewport.get_texture()
	elif _feedback and _post_vp.size() > 1:
		_cur = 1 - _cur
		_post_vp[_cur].render_target_update_mode = SubViewport.UPDATE_ONCE
		_post_vp[1 - _cur].render_target_update_mode = SubViewport.UPDATE_DISABLED
		_post_mat[_cur].set_shader_parameter("prev_frame", _post_vp[1 - _cur].get_texture())
		src = _post_vp[_cur].get_texture()
	else:
		_cur = 0
		_post_vp[0].render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if _post_vp.size() > 1:
			_post_vp[1].render_target_update_mode = SubViewport.UPDATE_DISABLED
		src = _post_vp[0].get_texture()
	_bypass = plain
	screen.texture = src
	# safety limiter, always on
	_safe_cur = 1 - _safe_cur
	var sm := _safe_mat[_safe_cur]
	sm.set_shader_parameter("src", src)
	sm.set_shader_parameter("prev_state", _safe_vp[1 - _safe_cur].get_texture())
	sm.set_shader_parameter("dt", clampf(delta, 0.001, 0.1))
	sm.set_shader_parameter("max_step", Tuning.f("safety.max_luma_step", 0.12))
	sm.set_shader_parameter("flash_hz", Tuning.f("safety.max_flash_hz", 3.0))
	sm.set_shader_parameter("threshold", Tuning.f("safety.flash_threshold", 0.1))
	sm.set_shader_parameter("reset", 1.0 if _safe_reset > 0 else 0.0)
	_safe_reset = maxi(0, _safe_reset - 1)
	_safe_vp[_safe_cur].render_target_update_mode = SubViewport.UPDATE_ONCE
	var scr: ShaderMaterial = screen.material
	scr.set_shader_parameter("state", _safe_vp[_safe_cur].get_texture())
	scr.set_shader_parameter("cap", Tuning.f("safety.brightness_cap", 1.0))
	scr.set_shader_parameter("enabled", 1.0 if _frames > 2 else 0.0)

## The image the player sees before the limiter (for tools and tests).
func output_texture() -> Texture2D:
	return screen.texture

## Tools only: --flash "<frame>:#rrggbb[/#rrggbb...]:seconds" emits a screen_flash on that
## render frame, to check the safety limiter in screenshots.
func _tool_flash() -> void:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--flash")
	if i < 0 or i + 1 >= a.size():
		return
	var parts := a[i + 1].split(":")
	if parts.size() >= 2 and int(parts[0]) == _frames:
		Bus.emit(&"screen_flash", {"colors": Array(parts[1].split("/")), "seconds": float(parts[2]) if parts.size() > 2 else 1.0})

## Tools only: --swap "<frame>:<slot id>" makes the Pig re-roll that slot on
## that frame (bypassing its visibility rule), to see the seam shimmer.
func _tool_swap() -> void:
	var a := OS.get_cmdline_user_args()
	var i := a.find("--swap")
	if i < 0 or i + 1 >= a.size() or view == null or view.w == null:
		return
	var parts := a[i + 1].split(":")
	if parts.size() == 2 and int(parts[0]) == _frames and view.w.level.slot_by_id.has(parts[1]):
		print("[tools] swap ", parts[1], " -> ", view.w.swap_slot(view.w.level.slot_by_id[parts[1]]))
