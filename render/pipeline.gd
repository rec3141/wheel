class_name Pipeline
extends Control
## World camera -> low-res SubViewport -> post shader -> nearest upscale.
## UI is drawn on top at native resolution by Main, never distorted.
## A realm profile sets the internal resolution and the post uniforms.

var viewport: SubViewport
var view: WorldView
var screen: TextureRect
var post: ShaderMaterial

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
	screen = TextureRect.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.texture = viewport.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = preload("res://render/post.gdshader")
	screen.material = post
	add_child(screen)
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	# Parent is a plain Node, so anchors have nothing to fill: size by hand.
	size = get_viewport().get_visible_rect().size
	screen.size = size

func apply_profile(profile: Dictionary) -> void:
	var res: Array = profile.get("resolution", [320, 180])
	viewport.size = Vector2i(int(res[0]), int(res[1]))
	post.set_shader_parameter("src_size", Vector2(viewport.size))
	var pal := Assets.palette(String(profile.get("palette", "")))
	post.set_shader_parameter("palette", pal)
	post.set_shader_parameter("palette_size", pal.get_width() if pal else 0)
	var pp: Dictionary = profile.get("post_params", {})
	post.set_shader_parameter("dither", float(profile.get("dither", pp.get("dither", 0.0))))
	post.set_shader_parameter("fisheye", float(pp.get("fisheye", 0.0)))
	post.set_shader_parameter("saturation", float(pp.get("saturation", 1.0)))
	post.set_shader_parameter("grade", Color(String(pp.get("grade", "#ffffff"))))
	post.set_shader_parameter("vignette", float(pp.get("vignette", 0.0)))
	var rm := bool(Tuning.v("accessibility.reduced_motion", false))
	post.set_shader_parameter("motion_scale", Tuning.f("accessibility.reduced_motion_scale", 0.3) if rm else 1.0)
