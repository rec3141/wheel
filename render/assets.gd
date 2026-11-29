class_name Assets
extends RefCounted
## Loads textures and palettes, with generated fallbacks so the game always
## runs before (or without) the art. Asset layout:
##   assets/textures/<set>/wall.png floor.png ceil.png door.png (64x64)
##   assets/sprites/<name>.png, or <name>_<level>.png for sharpening steps
##   assets/palettes/<name>.png (1 x N strip)
##   assets/hud/face_<mood>.png
##   assets/audio/<name>.ogg|.wav

static var _cache: Dictionary = {}

static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img:
			t = ImageTexture.create_from_image(img)
	_cache[path] = t
	return t

static func surface(set_name: String, part: String) -> Texture2D:
	var t := tex("res://assets/textures/%s/%s.png" % [set_name, part])
	if t == null:
		t = tex("res://assets/textures/grey/%s.png" % part)
	if t == null:
		t = _fallback_surface(part)
	return t

static func sprite(name: String, level := 0) -> Texture2D:
	var t: Texture2D = null
	if level > 0:
		t = tex("res://assets/sprites/%s_%d.png" % [name, level])
	if t == null:
		t = tex("res://assets/sprites/%s.png" % name)
	if t == null:
		t = _fallback_light(name) if name in ["lamp", "flame"] else _fallback_sprite(name)
	return t

static func palette(name: String) -> Texture2D:
	if name == "":
		return null
	return tex("res://assets/palettes/%s.png" % name)

static func _fallback_surface(part: String) -> Texture2D:
	var key := "fallback_surface_" + part
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	var base := {"wall": Color(0.45, 0.42, 0.4), "floor": Color(0.25, 0.24, 0.22),
		"ceil": Color(0.15, 0.15, 0.17), "door": Color(0.4, 0.25, 0.12)}.get(part, Color.GRAY)
	var r := RandomNumberGenerator.new()
	r.seed = hash(part)
	for y in range(32):
		for x in range(32):
			var n := r.randf_range(-0.06, 0.06)
			var c: Color = base
			if part == "wall" and (y % 8 == 0 or (x + (8 if (y / 8) % 2 == 1 else 0)) % 16 == 0):
				c = base.darkened(0.35)
			img.set_pixel(x, y, Color(c.r + n, c.g + n, c.b + n))
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

static func _fallback_sprite(name: String) -> Texture2D:
	var key := "fallback_sprite_" + name
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(32, 48, false, Image.FORMAT_RGBA8)
	var col := Color.from_hsv(float(hash(name) % 360) / 360.0, 0.6, 0.9)
	for y in range(48):
		for x in range(32):
			var dx := (x - 15.5) / 14.0
			var dy := (y - 30.0) / 18.0
			var head := Vector2((x - 15.5) / 7.0, (y - 9.0) / 7.0).length() < 1.0
			if dx * dx + dy * dy < 1.0 or head:
				img.set_pixel(x, y, col)
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

## Lights: a hot core with a solid halo (billboards dither alpha, so the
## halo is opaque and dimmer rather than translucent).
static func _fallback_light(name: String) -> Texture2D:
	var key := "fallback_light_" + name
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(24, 32, false, Image.FORMAT_RGBA8)
	var flame := name == "flame"
	for y in range(32):
		for x in range(24):
			var dx := (x - 11.5) / 11.0
			var dy := (y - 18.0) / 13.0
			if flame:
				dx /= clampf(1.0 - (18.0 - y) / 22.0, 0.15, 1.0) if y < 18 else 1.0
			var r := sqrt(dx * dx + dy * dy)
			if r < 1.0:
				var core := clampf(1.0 - r * 1.6, 0.0, 1.0)
				var edge := Color(1.0, 0.45, 0.1) if flame else Color(0.95, 0.75, 0.4)
				img.set_pixel(x, y, edge.lerp(Color(1, 1, 0.92), core))
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

## A copy of `t` with generated mipmaps (for smooth filtering in the higher
## realms; the importer leaves mipmaps off so the pixel realms stay crisp).
static func mipmapped(t: Texture2D) -> Texture2D:
	if t == null:
		return null
	var key := "mip:%d" % t.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var img := t.get_image()
	if img == null:
		return t
	if img.is_compressed():
		img.decompress()
	img.generate_mipmaps()
	var out := ImageTexture.create_from_image(img)
	_cache[key] = out
	return out
