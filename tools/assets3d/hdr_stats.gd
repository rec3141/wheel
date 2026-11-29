extends SceneTree
## Print mean and median luminance of each fetched HDRI (to choose per-sky exposure).
func _initialize() -> void:
	for id in ["sky_clear", "sky_golden", "sky_overcast"]:
		var img := Image.load_from_file("res://assets3d/hdri/%s/sky.hdr" % id)
		img.decompress()
		img.convert(Image.FORMAT_RGBF)
		img.resize(256, 128, Image.INTERPOLATE_BILINEAR)
		var lum: Array = []
		var s := 0.0
		for y in range(128):
			for x in range(256):
				var c := img.get_pixel(x, y)
				var l := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
				lum.append(l)
				s += l
		lum.sort()
		print(id, " mean ", s / lum.size(), " median ", lum[lum.size() / 2], " p99 ", lum[int(lum.size() * 0.99)], " max ", lum[-1])
	quit()
