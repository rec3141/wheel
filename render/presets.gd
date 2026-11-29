class_name RenderPresets
extends RefCounted
## Reference render profiles (data/render/presets.json): one per realm and
## animal body, for the screenshot tool (--profile) and as a starting point
## when authoring a realm's "profile". A name that is not a preset falls back
## to that realm's own profile (data/realms/<name>.json).

static func profile(name: String, fallback: Dictionary = {}) -> Dictionary:
	var presets: Dictionary = JsonUtil.load_dict("res://data/render/presets.json").get("profiles", {})
	if presets.has(name):
		return presets[name].duplicate(true)
	var path := "res://data/realms/%s.json" % name
	if FileAccess.file_exists(path):
		return JsonUtil.load_dict(path).get("profile", fallback)
	return fallback
