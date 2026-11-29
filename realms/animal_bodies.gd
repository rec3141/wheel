class_name AnimalBodies
extends RefCounted
## Registry of animal bodies for the Animals realm. A body is pure data: a
## render profile, movement, one sense (how the hidden creature is found),
## an optional steering force and one death rule, each picked from a fixed
## vocabulary of primitives that realms/animals.gd implements. Bodies load
## from data/bodies/*.json; more can be added at runtime (the Weaver) with
## register(dict), which validates first. Schema: docs/WEAVER_SCHEMA.md
## "## Animal bodies".

const SENSES := {
	"echo": ["range"],          # primary action clicks; LOS within range reveals for render.echo_fade
	"scent": ["radius"],        # trails on the creature and wanderers; reveal within radius
	"lamplight": ["radius"],    # the creature shelters by a lamp; reveal within radius, LOS
	"sight": ["radius"],        # plain: reveal within radius, LOS
}
const STEERS := {
	"none": [],
	"light": ["strength", "max", "falloff"],   # pull toward the brightest light in view
}
const DEATHS := {
	"clock": [],                               # the lifespan runs out
	"meter": ["per_action", "decay"],          # each primary action fills a hidden meter
	"contact": ["with", "radius"],             # touching an entity of archetype `with`
}
const CONTACT_WITH := ["flame", "lamp", "creature", "animal"]
const POST_EFFECTS := ["echo", "dichromat", "scent", "bloom", "sharpen", "fisheye", "vignette"]
const PROFILE_KEYS := ["fov_deg", "eye_height", "light", "fog", "post", "post_params", "palette",
	"dither", "dynamic_lights", "textures", "resolution"]
## Numeric ranges: key -> [min, max].
const RANGES := {
	"speed_scale": [0.2, 3.0], "range": [2.0, 40.0], "radius": [0.5, 12.0],
	"strength": [0.0, 10.0], "max": [0.0, 6.0], "falloff": [0.5, 30.0],
	"per_action": [0.0, 1.0], "decay": [0.0, 1.0], "fov_deg": [40.0, 150.0],
	"eye_height": [0.2, 2.2], "light": [0.0, 2.0], "life": [20.0, 600.0],
}

static var _bodies: Dictionary = {}
static var _loaded := false

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var dir := DirAccess.open("res://data/bodies")
	var files: Array = Array(dir.get_files()) if dir else []
	files.sort()
	for fn in files:
		if String(fn).ends_with(".json"):
			var errs := register(JsonUtil.load_dict("res://data/bodies/" + fn))
			if not errs.is_empty():
				push_error("data/bodies/%s: %s" % [fn, "; ".join(errs)])

## Body ids in a stable order (the seeded draw indexes into this).
static func ids() -> Array:
	_ensure()
	var out := _bodies.keys()
	out.sort()
	return out

static func has(id: String) -> bool:
	_ensure()
	return _bodies.has(id)

static func get_body(id: String) -> Dictionary:
	_ensure()
	return _bodies.get(id, {})

## Add or replace a body. Returns [] on success, else the validation errors
## (nothing is registered then).
static func register(d: Dictionary) -> Array:
	var errs := validate(d)
	if errs.is_empty():
		_bodies[String(d["id"])] = normalize(d)
	return errs

static func unregister(id: String) -> void:
	_bodies.erase(id)

## Back to the files only (tests).
static func reset() -> void:
	_bodies.clear()
	_loaded = false

static func _num_ok(errs: Array, where: String, key: String, v) -> void:
	if not (v is float or v is int):
		errs.append("%s.%s must be a number" % [where, key])
		return
	if RANGES.has(key) and (float(v) < RANGES[key][0] or float(v) > RANGES[key][1]):
		errs.append("%s.%s out of range %s" % [where, key, str(RANGES[key])])

static func _rule_ok(errs: Array, d: Dictionary, field: String, vocab: Dictionary, required: bool) -> void:
	if not d.has(field):
		if required:
			errs.append("missing %s" % field)
		return
	var r = d[field]
	if not (r is Dictionary) or not r.has("type"):
		errs.append("%s must be an object with a type" % field)
		return
	var t := String(r["type"])
	if not vocab.has(t):
		errs.append("%s.type '%s' not one of %s" % [field, t, str(vocab.keys())])
		return
	for k in vocab[t]:
		if not r.has(k):
			errs.append("%s (%s) needs %s" % [field, t, k])
		elif k == "with":
			if not CONTACT_WITH.has(String(r[k])):
				errs.append("%s.with must be one of %s" % [field, str(CONTACT_WITH)])
		else:
			_num_ok(errs, field, k, r[k])

## Errors for a body dict; [] if it can be registered.
static func validate(d: Dictionary) -> Array:
	var errs := []
	var id := String(d.get("id", ""))
	if id == "" or not id.is_valid_identifier() or id != id.to_lower():
		errs.append("id must be a lowercase identifier")
	_rule_ok(errs, d, "sense", SENSES, true)
	_rule_ok(errs, d, "death", DEATHS, true)
	_rule_ok(errs, d, "steer", STEERS, false)
	if d.has("name") and not (d["name"] is String):
		errs.append("name must be a string")
	if d.has("card") and not (d["card"] is String):
		errs.append("card must be a sprite name")
	if d.has("life"):
		var l = d["life"]
		if not (l is Array) or l.size() != 2:
			errs.append("life must be [min, max] seconds")
		else:
			_num_ok(errs, "life", "life", l[0])
			_num_ok(errs, "life", "life", l[1])
			if errs.is_empty() and float(l[0]) > float(l[1]):
				errs.append("life min > max")
	if d.has("movement"):
		if not (d["movement"] is Dictionary):
			errs.append("movement must be an object")
		elif d["movement"].has("speed_scale"):
			_num_ok(errs, "movement", "speed_scale", d["movement"]["speed_scale"])
	var p = d.get("profile", {})
	if not (p is Dictionary):
		errs.append("profile must be an object")
		return errs
	for k in p:
		if not PROFILE_KEYS.has(String(k)):
			errs.append("profile.%s is not a body profile key" % k)
	for k in ["fov_deg", "eye_height", "light"]:
		if p.has(k):
			_num_ok(errs, "profile", k, p[k])
	if p.has("post"):
		if not (p["post"] is Array):
			errs.append("profile.post must be a list")
		else:
			for e in p["post"]:
				if not POST_EFFECTS.has(String(e)):
					errs.append("profile.post '%s' not one of %s" % [e, str(POST_EFFECTS)])
	if p.has("post_params") and not (p["post_params"] is Dictionary):
		errs.append("profile.post_params must be an object")
	if p.has("fog") and not (p["fog"] is Dictionary):
		errs.append("profile.fog must be an object")
	return errs

## A validated body with the render effects its sense needs switched on.
static func normalize(d: Dictionary) -> Dictionary:
	var b := d.duplicate(true)
	var p: Dictionary = b.get("profile", {})
	var post: Array = p.get("post", []).duplicate()
	match String(b["sense"]["type"]):
		"echo":
			if not post.has("echo"):
				post.append("echo")
		"scent":
			if not post.has("scent"):
				post.append("scent")
		"lamplight":
			p["dynamic_lights"] = true
	p["post"] = post
	if b.has("movement"):
		var mv: Dictionary = p.get("movement", {})
		mv.merge(b["movement"], true)
		p["movement"] = mv
	b["profile"] = p
	if not b.has("name"):
		b["name"] = b["id"]
	if not b.has("steer"):
		b["steer"] = {"type": "none"}
	return b
