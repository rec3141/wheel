extends W3DActor
## Fallback stand-in: the entity's sprite as a camera-facing card with a soft
## glow under it, so debug spawns (--spawn) and realm entities without a 3D
## design still show up on the free-3D tier.

var spr: Sprite3D

func setup(v, ent: Entity) -> void:
	super(v, ent)
	spr = Sprite3D.new()
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.shaded = false
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spr)

func sync(v, ent: Entity, dt: float) -> void:
	super(v, ent, dt)
	var tex := Assets.sprite(String(ent.sprite), ent.sprite_level)
	if tex != spr.texture:
		spr.texture = tex
	if tex:
		var h := 1.6 * ent.scale
		spr.pixel_size = h / maxf(1.0, tex.get_height())
		spr.position = Vector3(0, h * 0.5, 0)
	spr.modulate = Color(ent.tint, ent.alpha)
