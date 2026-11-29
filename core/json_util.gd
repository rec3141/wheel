class_name JsonUtil
## Small helpers for the data files.

static func load_dict(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("missing data file: " + path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed
	push_error("bad json: " + path)
	return {}

static func v2(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

static func v2i(a) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))
