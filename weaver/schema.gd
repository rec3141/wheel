class_name WeaverSchema
extends RefCounted
## Validators for every Weaver output type (docs/WEAVER_SCHEMA.md) and the
## tool definitions sent to the Messages API. Pure functions: each validate_*
## returns a list of error strings, [] when the value may be used. Nothing the
## model returns is executed; it is composed only from the primitives named in
## data/weaver/vocabulary.json and AnimalBodies' vocabularies.
##
## Tool schemas use only keywords strict tool use supports (no min/max or
## length constraints: those are stated in descriptions and enforced here),
## and every property is required (no optional parameters), so the grammar
## stays small. Enum casing is not guaranteed by the API: normalize_* lower-
## cases enum fields before validation.

const VOCAB_PATH := "res://data/weaver/vocabulary.json"
const TOOL_VARIANT := "propose_variant"
const TOOL_BODY := "propose_body"
const TOOL_SYNC := "place_synchronicity"
const TOOL_NOOP := "no_op"
const KITS_SPAWN := ["pursuer", "bystander", "lure"]
const KITS_PLACE := ["pursuer", "bystander", "lure", "light"]

static var _vocab: Dictionary = {}

static func vocab() -> Dictionary:
	if _vocab.is_empty():
		_vocab = JsonUtil.load_dict(VOCAB_PATH)
	return _vocab

static func v(key: String, default = null):
	return vocab().get(key, default)

static func limit(key: String) -> int:
	return int(v("limits", {}).get(key, 0))

static func range_of(key: String) -> Array:
	return v("ranges", {}).get(key, [0.0, 0.0])

static func quote(id: int) -> Dictionary:
	for q in v("quotes", []):
		if int(q["id"]) == id:
			return q
	return {}

static func all_archetypes() -> Array:
	var out := []
	var kits: Dictionary = v("kits", {})
	for k in kits:
		for a in kits[k]["archetypes"]:
			if not out.has(a):
				out.append(a)
	out.sort()
	return out

# --- small checks -----------------------------------------------------------

static func _num(x) -> bool:
	return x is float or x is int

static func _str(x) -> bool:
	return x is String or x is StringName

static func check_range(errs: Array, where: String, x, r: Array, integer := false) -> void:
	if not _num(x):
		errs.append("%s must be a number" % where)
		return
	var f := float(x)
	if integer and not is_equal_approx(f, roundf(f)):
		errs.append("%s must be a whole number" % where)
	if f < float(r[0]) - 1e-6 or f > float(r[1]) + 1e-6:
		errs.append("%s out of range %s (got %s)" % [where, str(r), str(x)])

static func check_enum(errs: Array, where: String, x, allowed: Array) -> void:
	if not _str(x) or not allowed.has(String(x)):
		errs.append("%s: unknown primitive '%s' (allowed: %s)" % [where, str(x), ", ".join(PackedStringArray(allowed.map(func(a): return str(a))))])

static func check_color(errs: Array, where: String, x) -> void:
	if not _str(x) or String(x).length() != 7 or not String(x).begins_with("#") or not String(x).substr(1).is_valid_hex_number():
		errs.append("%s must be a colour like #a0b0c0 (got %s)" % [where, str(x)])

## Player-facing text: length, no quotation marks (quotes come only from the
## public-domain list by quote_id), no markup or links, no judgement words.
static func check_text(errs: Array, where: String, x, max_len: int, allow_empty := false) -> void:
	if not _str(x):
		errs.append("%s must be text" % where)
		return
	var s := String(x)
	if s.strip_edges() == "" and not allow_empty:
		errs.append("%s is empty" % where)
		return
	if s.length() > max_len:
		errs.append("%s too long (%d > %d chars)" % [where, s.length(), max_len])
	for ch in ["\"", "“", "”", "<", ">", "{", "}", "\n", "\t", "`"]:
		if s.contains(ch):
			errs.append("%s contains a forbidden character %s" % [where, ch.c_escape()])
			break
	var low := s.to_lower()
	for wd in v("banned_words", []):
		if low.contains(String(wd)):
			errs.append("%s uses a banned word ('%s')" % [where, wd])

## A pursuer may never be (or look like) an enlightened figure, a protector
## or a hungry ghost.
static func forbidden_hit(name: String) -> String:
	var low := name.to_lower()
	var tokens := low.split("_")
	for f in v("forbidden", []):
		var fs := String(f)
		if low == fs or tokens.has(fs) or (fs.contains("_") and low.contains(fs)) or low.begins_with("sage"):
			return fs
	return ""

static func check_id(errs: Array, where: String, x, prefix := "") -> void:
	var re := RegEx.create_from_string("^[a-z][a-z0-9_]{2,%d}$" % (limit("id") - 1))
	if not _str(x) or re.search(String(x)) == null:
		errs.append("%s must be a lowercase identifier (a-z, 0-9, _; 3..%d chars), got %s" % [where, limit("id"), str(x)])
	elif prefix != "" and not String(x).begins_with(prefix):
		errs.append("%s must start with %s" % [where, prefix])

static func _need(errs: Array, d: Dictionary, keys: Array, where: String) -> bool:
	var ok := true
	for k in keys:
		if not d.has(k):
			errs.append("%s: missing %s" % [where, k])
			ok = false
	return ok

static func _lower(d: Dictionary, keys: Array) -> void:
	for k in keys:
		if d.has(k) and _str(d[k]):
			d[k] = String(d[k]).to_lower().strip_edges()

# --- generated sprites -------------------------------------------------------

## {id: "w_...", palette: ["#rrggbb", ...], rows: ["..0011..", ...]}
## Row characters: '.' transparent, '0'-'7' palette index.
static func validate_sprite(s) -> Array:
	var errs := []
	if not (s is Dictionary):
		return ["sprite must be an object"]
	if not _need(errs, s, ["id", "palette", "rows"], "sprite"):
		return errs
	check_id(errs, "sprite.id", s["id"], "w_")
	var pal = s["palette"]
	if not (pal is Array) or pal.is_empty() or pal.size() > limit("sprite_colors"):
		errs.append("sprite.palette must list 1..%d colours" % limit("sprite_colors"))
	else:
		for c in pal:
			check_color(errs, "sprite.palette", c)
	var rows = s["rows"]
	if not (rows is Array) or rows.is_empty() or rows.size() > limit("sprite_h"):
		errs.append("sprite.rows must have 1..%d rows" % limit("sprite_h"))
		return errs
	var w := -1
	var n_pal: int = pal.size() if pal is Array else 0
	for r in rows:
		if not _str(r):
			errs.append("sprite.rows must be text")
			return errs
		var line := String(r)
		if w < 0:
			w = line.length()
		if line.length() != w or w == 0 or w > limit("sprite_w"):
			errs.append("sprite rows must all be 1..%d chars wide and equal" % limit("sprite_w"))
			return errs
		for ch in line:
			if ch == ".":
				continue
			if not "01234567".contains(ch) or int(ch) >= n_pal:
				errs.append("sprite row char '%s' is not '.' or a palette index" % ch)
				return errs
	return errs

# --- realm variants ----------------------------------------------------------

static func normalize_variant(d: Dictionary) -> Dictionary:
	var o := d.duplicate(true)
	_lower(o, ["id", "realm"])
	if o.get("profile") is Dictionary:
		_lower(o["profile"], ["palette", "textures", "resolution", "fog_color", "grade"])
	if o.get("layout") is Dictionary:
		_lower(o["layout"], ["shape", "start", "exit", "middle"])
		if o["layout"].get("filler_tags") is Array:
			o["layout"]["filler_tags"] = o["layout"]["filler_tags"].map(func(t): return String(t).to_lower())
	for key in ["spawns", "exits", "karma", "sprites"]:
		if o.get(key) is Array:
			for e in o[key]:
				if e is Dictionary:
					_lower(e, ["kit", "archetype", "sprite", "marker", "type", "key", "id"])
	if o.get("trap") is Dictionary:
		_lower(o["trap"], ["type"])
	return o

## ctx.sprites: generated sprite ids already registered (usable by name).
static func validate_variant(d, ctx: Dictionary = {}) -> Array:
	var errs := []
	if not (d is Dictionary):
		return ["variant must be an object"]
	if not _need(errs, d, ["id", "realm", "name", "entry_text", "profile", "layout", "spawns", "trap", "exits", "karma", "sprites"], "variant"):
		return errs
	check_id(errs, "id", d["id"])
	check_enum(errs, "realm", d["realm"], v("variant_realms", []))
	check_text(errs, "name", d["name"], limit("name"))
	check_text(errs, "entry_text", d["entry_text"], limit("entry_text"))
	_validate_profile(errs, d["profile"])
	_validate_layout(errs, d["layout"])
	# sprites first: spawns may name them
	var gen: Array = ctx.get("sprites", []).duplicate()
	if not (d["sprites"] is Array) or d["sprites"].size() > limit("sprites"):
		errs.append("sprites must be a list of at most %d" % limit("sprites"))
	else:
		for s in d["sprites"]:
			for e in validate_sprite(s):
				errs.append(e)
			if s is Dictionary and s.has("id"):
				gen.append(String(s["id"]))
	var kinds := _validate_spawns(errs, d["spawns"], gen)
	_validate_trap(errs, d["trap"])
	_validate_exits(errs, d["exits"], kinds)
	_validate_karma(errs, d["karma"])
	return errs

static func _validate_profile(errs: Array, p) -> void:
	if not (p is Dictionary):
		errs.append("profile must be an object")
		return
	if not _need(errs, p, ["palette", "textures", "resolution", "fog_color", "fog_start", "fog_end", "dither", "light", "grade", "speed_scale"], "profile"):
		return
	check_enum(errs, "profile.palette", p["palette"], v("palettes", []))
	check_enum(errs, "profile.textures", p["textures"], v("textures", []))
	check_enum(errs, "profile.resolution", p["resolution"], v("resolutions", {}).keys())
	check_color(errs, "profile.fog_color", p["fog_color"])
	check_color(errs, "profile.grade", p["grade"])
	for k in ["fog_start", "fog_end", "dither", "light", "speed_scale"]:
		check_range(errs, "profile." + k, p[k], range_of(k))
	if _num(p["fog_start"]) and _num(p["fog_end"]) and float(p["fog_end"]) < float(p["fog_start"]) + 2.0:
		errs.append("profile.fog_end must be at least fog_start + 2")

static func _validate_layout(errs: Array, l) -> void:
	if not (l is Dictionary):
		errs.append("layout must be an object")
		return
	if not _need(errs, l, ["shape", "start", "exit", "middle", "filler_tags"], "layout"):
		return
	check_enum(errs, "layout.shape", l["shape"], v("layouts", {}).keys())
	var ch: Dictionary = v("chunks", {})
	check_enum(errs, "layout.start", l["start"], ch.get("start", []))
	check_enum(errs, "layout.exit", l["exit"], ch.get("exit", []))
	check_enum(errs, "layout.middle", l["middle"], ch.get("middle", []))
	if not (l["filler_tags"] is Array) or l["filler_tags"].is_empty():
		errs.append("layout.filler_tags must list at least one tag")
	else:
		for t in l["filler_tags"]:
			check_enum(errs, "layout.filler_tags", t, v("filler_tags", []))

## Returns the set of things the spawns provide (for exit requirements).
static func _validate_spawns(errs: Array, sp, gen_sprites: Array) -> Dictionary:
	var has := {}
	if not (sp is Array) or sp.is_empty() or sp.size() > limit("spawns"):
		errs.append("spawns must list 1..%d entries" % limit("spawns"))
		return has
	var total := 0
	var kits: Dictionary = v("kits", {})
	for i in range(sp.size()):
		var s = sp[i]
		var where := "spawns[%d]" % i
		if not (s is Dictionary):
			errs.append(where + " must be an object")
			continue
		if not _need(errs, s, ["kit", "archetype", "sprite", "marker", "count", "speed", "damage", "hold_seconds", "needs_help"], where):
			continue
		var kit := String(s["kit"])
		check_enum(errs, where + ".kit", kit, KITS_SPAWN)
		if not KITS_SPAWN.has(kit):
			continue
		if kit == "pursuer":
			for field in ["archetype", "sprite"]:
				var hit := forbidden_hit(String(s[field]))
				if hit != "":
					errs.append("%s.%s: forbidden: '%s' may never be a pursuer (%s)" % [where, field, s[field], hit])
		check_enum(errs, where + ".archetype", s["archetype"], kits[kit]["archetypes"])
		if not (gen_sprites.has(String(s["sprite"])) and String(s["sprite"]).begins_with("w_")):
			check_enum(errs, where + ".sprite", s["sprite"], kits[kit]["sprites"])
		check_enum(errs, where + ".marker", s["marker"], v("markers", []))
		check_range(errs, where + ".count", s["count"], range_of("count"), true)
		check_range(errs, where + ".speed", s["speed"], range_of("speed"))
		check_range(errs, where + ".damage", s["damage"], range_of("damage"))
		check_range(errs, where + ".hold_seconds", s["hold_seconds"], range_of("hold_seconds"))
		if not (s["needs_help"] is bool):
			errs.append(where + ".needs_help must be true or false")
		total += int(s["count"]) if _num(s["count"]) else 0
		has[kit] = true
		if kit == "bystander" and s["needs_help"] == true:
			has["bystander_in_need"] = true
	if total > limit("spawn_total"):
		errs.append("spawns total count out of range (%d > %d)" % [total, limit("spawn_total")])
	return has

static func _validate_trap(errs: Array, t) -> void:
	if not (t is Dictionary) or not _need(errs, t, ["type", "amount"], "trap"):
		if not (t is Dictionary):
			errs.append("trap must be an object")
		return
	var traps: Dictionary = v("traps", {})
	check_enum(errs, "trap.type", t["type"], traps.keys())
	if traps.has(String(t["type"])):
		check_range(errs, "trap.amount", t["amount"], traps[String(t["type"])]["amount"])

static func _validate_exits(errs: Array, ex, has: Dictionary) -> void:
	if not (ex is Array) or ex.is_empty():
		errs.append("missing exit: at least one exit is required")
		return
	if ex.size() > 3:
		errs.append("exits: at most 3")
	var exits: Dictionary = v("exits", {})
	var caring := false
	for i in range(ex.size()):
		var e = ex[i]
		var where := "exits[%d]" % i
		if not (e is Dictionary) or not _need(errs, e, ["type", "seconds"], where):
			continue
		var t := String(e["type"])
		check_enum(errs, where + ".type", t, exits.keys())
		if not exits.has(t):
			continue
		check_range(errs, where + ".seconds", e["seconds"], exits[t]["seconds"])
		var needs := String(exits[t].get("needs", ""))
		if needs != "" and not has.has(needs):
			errs.append("%s: exit %s needs a %s spawn" % [where, t, needs])
		if t != "reach":
			caring = true
	if not caring:
		errs.append("missing exit: at least one exit must ask for hold or tend (not only reach)")

static func _validate_karma(errs: Array, k) -> void:
	if not (k is Array) or k.size() > limit("karma_rows"):
		errs.append("karma must be a list of at most %d rows" % limit("karma_rows"))
		return
	var things: Array = KITS_SPAWN + all_archetypes()
	for i in range(k.size()):
		var r = k[i]
		var where := "karma[%d]" % i
		if not (r is Dictionary) or not _need(errs, r, ["event", "key", "weight"], where):
			continue
		var ev := String(r["event"])
		var parts := ev.split(":")
		var ok: bool = v("karma_events", []).has(ev)
		if parts.size() == 3 and parts[0] == "stance":
			ok = StanceClassifier.ALL.has(StringName(parts[1])) and things.has(parts[2])
		if not ok:
			errs.append("%s.event: unknown primitive '%s'" % [where, ev])
		check_enum(errs, where + ".key", r["key"], Karma.KEYS)
		check_range(errs, where + ".weight", r["weight"], range_of("weight"))

# --- animal bodies ------------------------------------------------------------

## The flat wire format of propose_body -> the AnimalBodies dict format
## (docs/WEAVER_SCHEMA.md "## Animal bodies", owned by the animals realm).
static func body_from_tool(t: Dictionary) -> Dictionary:
	var d := t.duplicate(true)
	_lower(d, ["id", "card", "sense_type", "steer_type", "death_type", "death_with"])
	var b := {"id": d.get("id", ""), "name": d.get("name", "")}
	if String(d.get("card", "none")) != "none":
		b["card"] = d["card"]
	b["life"] = [d.get("life_min", 0), d.get("life_max", 0)]
	b["movement"] = {"speed_scale": d.get("speed_scale", 1.0)}
	b["profile"] = {"fov_deg": d.get("fov_deg", 75), "eye_height": d.get("eye_height", 1.0),
		"light": d.get("light", 1.0), "post": d.get("post", [])}
	var st := String(d.get("sense_type", ""))
	var sense := {"type": st}
	for k in AnimalBodies.SENSES.get(st, []):
		sense[k] = d.get("sense_value", 0)
	b["sense"] = sense
	var steer := {"type": String(d.get("steer_type", "none"))}
	if steer["type"] == "light":
		steer["strength"] = d.get("steer_strength", 0)
		steer["max"] = d.get("steer_max", 0)
		steer["falloff"] = d.get("steer_falloff", 0)
	b["steer"] = steer
	var dt := String(d.get("death_type", ""))
	var death := {"type": dt}
	if dt == "meter":
		death["per_action"] = d.get("death_per_action", 0)
		death["decay"] = d.get("death_decay", 0)
	elif dt == "contact":
		death["with"] = d.get("death_with", "")
		death["radius"] = d.get("death_radius", 0)
	b["death"] = death
	return b

## Errors for a propose_body tool input (converted, then AnimalBodies.validate).
static func validate_body_tool(t) -> Array:
	if not (t is Dictionary):
		return ["body must be an object"]
	var errs := []
	if not _need(errs, t, ["id", "name", "card", "life_min", "life_max", "speed_scale", "fov_deg", "eye_height", "light", "post", "sense_type", "sense_value", "steer_type", "steer_strength", "steer_max", "steer_falloff", "death_type", "death_per_action", "death_decay", "death_with", "death_radius"], "body"):
		return errs
	check_id(errs, "id", String(t["id"]).to_lower())
	check_text(errs, "name", t["name"], limit("name"))
	check_enum(errs, "card", String(t["card"]).to_lower(), ["none", "card_bat", "card_dog", "card_moth"])
	check_enum(errs, "sense_type", String(t["sense_type"]).to_lower(), AnimalBodies.SENSES.keys())
	check_enum(errs, "steer_type", String(t["steer_type"]).to_lower(), AnimalBodies.STEERS.keys())
	check_enum(errs, "death_type", String(t["death_type"]).to_lower(), AnimalBodies.DEATHS.keys())
	errs.append_array(AnimalBodies.validate(body_from_tool(t)))
	return errs

# --- synchronicity -------------------------------------------------------------

static func normalize_intervention(d: Dictionary) -> Dictionary:
	var o := d.duplicate(true)
	_lower(o, ["kind", "kit", "archetype", "sprite", "position", "echo_source", "signature", "where", "target", "tint", "swap_archetype", "bleed"])
	return o

## ctx: {clips: [int], bleeds: [String], sprites: [String]} from the current life.
static func validate_intervention(d, ctx: Dictionary = {}) -> Array:
	var errs := []
	if not (d is Dictionary):
		return ["intervention must be an object"]
	if not _need(errs, d, ["reason", "kind", "kit", "archetype", "sprite", "position", "lifetime", "needs_help", "echo_source", "clip", "signature", "text", "where", "quote_id", "target", "tint", "swap_archetype", "bleed"], "intervention"):
		return errs
	check_text(errs, "reason", d["reason"], limit("reason"), true)
	var kind := String(d["kind"])
	check_enum(errs, "kind", kind, v("intervention_kinds", []))
	var kits: Dictionary = v("kits", {})
	match kind:
		"place_salient":
			var kit := String(d["kit"])
			check_enum(errs, "kit", kit, KITS_PLACE)
			if KITS_PLACE.has(kit):
				if kit == "pursuer":
					for field in ["archetype", "sprite"]:
						var hit := forbidden_hit(String(d[field]))
						if hit != "":
							errs.append("%s: forbidden: '%s' may never be a pursuer (%s)" % [field, d[field], hit])
					if String(d["position"]) == "near_player":
						errs.append("position: a pursuer may not be placed near_player")
				check_enum(errs, "archetype", d["archetype"], kits[kit]["archetypes"])
				var gen: Array = ctx.get("sprites", [])
				if not (String(d["sprite"]).begins_with("w_") and gen.has(String(d["sprite"]))):
					check_enum(errs, "sprite", d["sprite"], kits[kit]["sprites"])
			check_enum(errs, "position", d["position"], v("positions", []))
			check_range(errs, "lifetime", d["lifetime"], range_of("lifetime"))
			if not (d["needs_help"] is bool):
				errs.append("needs_help must be true or false")
			elif d["needs_help"] and kit != "bystander":
				errs.append("needs_help applies only to a bystander")
		"replay_echo":
			var src := String(d["echo_source"])
			check_enum(errs, "echo_source", src, ["clip", "signature"])
			if src == "clip":
				if not _num(d["clip"]) or not ctx.get("clips", []).has(int(d["clip"])):
					errs.append("clip: unknown primitive '%s' (not an available echo clip)" % str(d["clip"]))
			elif src == "signature":
				check_enum(errs, "signature", d["signature"], v("signatures", []).filter(func(s): return s != "none"))
			check_enum(errs, "position", d["position"], ["landmark", "ahead_unseen"])
			check_range(errs, "lifetime", d["lifetime"], range_of("lifetime"))
		"text":
			check_enum(errs, "where", d["where"], ["wall", "whisper"])
			var qid := int(d["quote_id"]) if _num(d["quote_id"]) else -1
			if qid > 0:
				if quote(qid).is_empty():
					errs.append("quote_id: unknown primitive %d" % qid)
			elif qid == 0:
				check_text(errs, "text", d["text"], limit("text"))
			else:
				errs.append("quote_id must be 0 or a listed quote id")
		"emphasise":
			check_enum(errs, "target", d["target"], v("targets", []).filter(func(s): return s != "none"))
			check_color(errs, "tint", d["tint"])
			var sw := String(d["swap_archetype"])
			if sw != "none" and sw != "":
				if String(d["target"]) != "nearest_lure":
					errs.append("swap_archetype applies only to a lure")
				check_enum(errs, "swap_archetype", sw, kits["lure"]["archetypes"])
		"bleed":
			check_enum(errs, "bleed", d["bleed"], ctx.get("bleeds", []))
	return errs

static func validate_noop(d) -> Array:
	if not (d is Dictionary) or not d.has("reason"):
		return ["no_op needs a reason"]
	var errs := []
	check_text(errs, "reason", d["reason"], limit("reason"), true)
	return errs

## Validate one tool call. Returns {ok, errors, tool, value (normalized)}.
static func validate_tool_call(tool: String, input, ctx: Dictionary = {}) -> Dictionary:
	if not (input is Dictionary):
		return {"ok": false, "errors": ["tool input is not an object"], "tool": tool, "value": {}}
	var val: Dictionary = input
	var errs: Array = []
	match tool:
		TOOL_VARIANT:
			val = normalize_variant(input)
			errs = validate_variant(val, ctx)
		TOOL_BODY:
			errs = validate_body_tool(input)
			val = body_from_tool(input)   # raw AnimalBodies format; register() normalizes
		TOOL_SYNC:
			val = normalize_intervention(input)
			errs = validate_intervention(val, ctx)
		TOOL_NOOP:
			errs = validate_noop(input)
		_:
			errs = ["unknown tool '%s'" % tool]
	return {"ok": errs.is_empty(), "errors": errs, "tool": tool, "value": val}

# --- tool definitions (sent to the API) ------------------------------------------

static func _s(desc: String) -> Dictionary:
	return {"type": "string", "description": desc}

static func _n(desc: String) -> Dictionary:
	return {"type": "number", "description": desc}

static func _i(desc: String) -> Dictionary:
	return {"type": "integer", "description": desc}

static func _e(values: Array, desc: String) -> Dictionary:
	return {"type": "string", "enum": values, "description": desc}

static func _obj(props: Dictionary) -> Dictionary:
	return {"type": "object", "properties": props, "required": props.keys(), "additionalProperties": false}

static func _rng(key: String) -> String:
	var r := range_of(key)
	return "%s..%s" % [str(r[0]), str(r[1])]

static func _tool(name: String, desc: String, props: Dictionary) -> Dictionary:
	return {"name": name, "description": desc, "strict": true, "input_schema": _obj(props)}

static func tool_noop() -> Dictionary:
	return _tool(TOOL_NOOP, "Do nothing this time. Use when nothing fitting comes to mind; this is a good and common answer.",
		{"reason": _s("One short sentence: why nothing now.")})

static func tool_variant() -> Dictionary:
	var kits: Dictionary = v("kits", {})
	var sprite_names := []
	for k in KITS_SPAWN:
		sprite_names.append("%s: %s" % [k, ", ".join(PackedStringArray(kits[k]["sprites"]))])
	var traps: Dictionary = v("traps", {})
	var trap_doc := PackedStringArray()
	for t in traps:
		trap_doc.append("%s (%s; amount %s..%s)" % [t, traps[t]["doc"], str(traps[t]["amount"][0]), str(traps[t]["amount"][1])])
	var exits: Dictionary = v("exits", {})
	var exit_doc := PackedStringArray()
	for t in exits:
		exit_doc.append("%s (%s; seconds %s..%s%s)" % [t, exits[t]["doc"], str(exits[t]["seconds"][0]), str(exits[t]["seconds"][1]),
			"; needs a " + String(exits[t]["needs"]) if String(exits[t]["needs"]) != "" else ""])
	return _tool(TOOL_VARIANT, "Author one new variant of a realm as data. The router still chooses the realm; this variant may be drawn at a later birth there.", {
		"reason": _s("One or two sentences: which habit in the digest this variant answers, and how."),
		"id": _s("New unique lowercase identifier, a-z 0-9 _, 3..%d chars, e.g. hell_ash_corridor." % limit("id")),
		"realm": _e(v("variant_realms", []), "Which realm this is a form of."),
		"name": _s("Short display name, at most %d chars." % limit("name")),
		"entry_text": _s("One line shown on arrival, second person, at most %d chars, no quotation marks." % limit("entry_text")),
		"profile": _obj({
			"palette": _e(v("palettes", []), "Colour palette; none = full colour."),
			"textures": _e(v("textures", []), "Existing wall/floor texture set."),
			"resolution": _e(v("resolutions", {}).keys(), "Internal render resolution: low is coarse pixels."),
			"fog_color": _s("Fog colour #rrggbb."),
			"fog_start": _n("Fog start in metres, %s." % _rng("fog_start")),
			"fog_end": _n("Fog end in metres, %s, at least fog_start + 2." % _rng("fog_end")),
			"dither": _n("Ordered dither strength, %s." % _rng("dither")),
			"light": _n("Light multiplier, %s." % _rng("light")),
			"grade": _s("Colour grade tint #rrggbb (#ffffff = none)."),
			"speed_scale": _n("Player movement speed scale, %s." % _rng("speed_scale")),
		}),
		"layout": _obj({
			"shape": _e(v("layouts", {}).keys(), "Fixed room layout: line (4 rooms), loop (6), tee (5), bend (5)."),
			"start": _e(v("chunks", {}).get("start", []), "Landmark room where the player starts. as_entry opens only east and west: use it with line or loop."),
			"exit": _e(v("chunks", {}).get("exit", []), "Landmark room holding the gate."),
			"middle": _e(v("chunks", {}).get("middle", []), "Optional landmark in the middle slot; none = a filler room."),
			"filler_tags": {"type": "array", "items": _e(v("filler_tags", []), "Filler room pool tag."), "minItems": 1, "description": "Pools the filler rooms are drawn from."},
		}),
		"spawns": {"type": "array", "minItems": 1, "description": "1..%d spawn groups, total count at most %d. Sprites by kit: %s. Or the id of a sprite you define in sprites." % [limit("spawns"), limit("spawn_total"), "; ".join(PackedStringArray(sprite_names))],
			"items": _obj({
				"kit": _e(KITS_SPAWN, "Shared-kit behaviour: pursuer approaches and dissolves under Hold; bystander walks and may need help; lure drifts and recedes under Pursue."),
				"archetype": _e(all_archetypes(), "Archetype; must belong to the kit (pursuer: %s; bystander: %s; lure: %s)." % [", ".join(PackedStringArray(kits["pursuer"]["archetypes"])), ", ".join(PackedStringArray(kits["bystander"]["archetypes"])), ", ".join(PackedStringArray(kits["lure"]["archetypes"]))]),
				"sprite": _s("Sprite name from the kit's list, or a sprite id you define (w_...)."),
				"marker": _e(v("markers", []), "Room marker to spawn at: m monster, b bystander, l lure, o object, x echo spot."),
				"count": _i("How many, %s." % _rng("count")),
				"speed": _n("Movement speed m/s, %s." % _rng("speed")),
				"damage": _n("Pursuer blow damage, %s (0 for other kits)." % _rng("damage")),
				"hold_seconds": _n("Pursuer: seconds of Hold that dissolve it, %s (use 1 for other kits)." % _rng("hold_seconds")),
				"needs_help": {"type": "boolean", "description": "Bystander starts in need of help (Tend). false for other kits."},
			})},
		"trap": _obj({
			"type": _e(traps.keys(), "Exactly one trap rule: " + "; ".join(trap_doc)),
			"amount": _n("Trap parameter within the trap's range."),
		}),
		"exits": {"type": "array", "minItems": 1, "description": "1..3 exits; at least one must not be reach. All lead to the gate in the exit room, then on to the bardo. " + "; ".join(exit_doc),
			"items": _obj({
				"type": _e(exits.keys(), "Exit rule."),
				"seconds": _n("Exit parameter within its range (0 where none)."),
			})},
		"karma": {"type": "array", "description": "0..%d karma-table overrides. event: one of %s, or stance:<attack|charge|retreat|pursue|hold|ignore|tend|absent>:<kit or archetype>. weight %s." % [limit("karma_rows"), ", ".join(PackedStringArray(v("karma_events", []))), _rng("weight")],
			"items": _obj({
				"event": _s("Event key."),
				"key": _e(Karma.KEYS, "Karma value moved."),
				"weight": _n("Push per event, %s." % _rng("weight")),
			})},
		"sprites": {"type": "array", "description": "0..%d new palette-grid sprites (abstract shapes, creatures, lights; never sacred figures or script)." % limit("sprites"),
			"items": _obj({
				"id": _s("Sprite id starting with w_."),
				"palette": {"type": "array", "items": _s("#rrggbb"), "description": "1..%d colours; index 0 is the first." % limit("sprite_colors")},
				"rows": {"type": "array", "items": _s("Row of '.' (transparent) and palette digits 0-7."), "description": "1..%d rows of equal width 1..%d, top to bottom." % [limit("sprite_h"), limit("sprite_w")]},
			})},
	})

static func tool_body() -> Dictionary:
	var ranges: Dictionary = AnimalBodies.RANGES
	var r := func(k: String) -> String: return "%s..%s" % [str(ranges[k][0]), str(ranges[k][1])]
	return _tool(TOOL_BODY, "Author one new animal body for the animal realm, as data. The body's sense is how the creature in trouble is found; its death rule ends the life suddenly.", {
		"reason": _s("One or two sentences: what this body teaches through its sense."),
		"id": _s("New unique lowercase identifier, e.g. hare."),
		"name": _s("Display name, at most %d chars." % limit("name")),
		"card": _e(["none", "card_bat", "card_dog", "card_moth"], "Silhouette card sprite, or none."),
		"life_min": _n("Shortest life in seconds, %s." % r.call("life")),
		"life_max": _n("Longest life in seconds, %s, >= life_min." % r.call("life")),
		"speed_scale": _n("Movement speed scale, %s." % r.call("speed_scale")),
		"fov_deg": _n("Field of view degrees, %s." % r.call("fov_deg")),
		"eye_height": _n("Eye height metres, %s." % r.call("eye_height")),
		"light": _n("Light multiplier, %s." % r.call("light")),
		"post": {"type": "array", "items": _e(AnimalBodies.POST_EFFECTS, "Post effect."), "description": "Render effects (the sense adds its own)."},
		"sense_type": _e(AnimalBodies.SENSES.keys(), "How the hidden creature is found: echo (clicks, value = range %s), scent (trails, value = radius %s), lamplight (by a lamp, value = radius), sight (value = radius)." % [r.call("range"), r.call("radius")]),
		"sense_value": _n("The sense's range or radius."),
		"steer_type": _e(AnimalBodies.STEERS.keys(), "none, or light: pulled toward the brightest light."),
		"steer_strength": _n("light steer strength %s (0 for none)." % r.call("strength")),
		"steer_max": _n("light steer max %s (0 for none)." % r.call("max")),
		"steer_falloff": _n("light steer falloff %s (use 6 for none)." % r.call("falloff")),
		"death_type": _e(AnimalBodies.DEATHS.keys(), "clock (lifespan runs out), meter (each primary action fills a hidden meter), contact (touching an archetype)."),
		"death_per_action": _n("meter: fill per action %s (0 otherwise)." % r.call("per_action")),
		"death_decay": _n("meter: decay per second %s (0 otherwise)." % r.call("decay")),
		"death_with": _e(["none"] + AnimalBodies.CONTACT_WITH, "contact: what kills on touch (none otherwise)."),
		"death_radius": _n("contact: radius %s (0 otherwise)." % r.call("radius")),
	})

static func tool_sync() -> Dictionary:
	var kits: Dictionary = v("kits", {})
	var sprite_doc := PackedStringArray()
	var arch_doc := PackedStringArray()
	for k in KITS_PLACE:
		sprite_doc.append("%s: %s" % [k, ", ".join(PackedStringArray(kits[k]["sprites"]))])
		arch_doc.append("%s: %s" % [k, ", ".join(PackedStringArray(kits[k]["archetypes"]))])
	var qdoc := PackedStringArray()
	for q in v("quotes", []):
		qdoc.append("%d: %s (%s)" % [int(q["id"]), q["text"], q["source"]])
	return _tool(TOOL_SYNC, "Place one small synchronicity in the current life, drawn from the player's own history in the digest. Only the fields of the chosen kind matter; give the others their neutral value.", {
		"reason": _s("One or two sentences: what in the digest this answers. Not shown to the player."),
		"kind": _e(v("intervention_kinds", []), "place_salient (a kit entity appears), replay_echo (an echo of the player plays), text (a short line), emphasise (tint an existing salient or turn a lure into another archetype), bleed (enable an authored bleed listed in the digest)."),
		"kit": _e(["none"] + KITS_PLACE, "place_salient: which kit. A pursuer may never be placed near_player."),
		"archetype": _s("place_salient: archetype from the kit (%s); otherwise none." % "; ".join(arch_doc)),
		"sprite": _s("place_salient: sprite from the kit (%s) or a generated w_ sprite listed in the digest; otherwise none." % "; ".join(sprite_doc)),
		"position": _e(["none"] + v("positions", []), "place_salient / replay_echo: where. ahead_unseen and behind_unseen are cells the player cannot see; landmark is the nearest landmark room; near_player is in view, close by."),
		"lifetime": _n("place_salient / replay_echo: seconds before it fades, %s (0 otherwise)." % _rng("lifetime")),
		"needs_help": {"type": "boolean", "description": "place_salient bystander: starts in need of help (Tend). false otherwise."},
		"echo_source": _e(v("echo_sources", []), "replay_echo: clip (a recorded echo clip id from the digest) or signature (one of the player's habits played back); none otherwise."),
		"clip": _i("replay_echo clip: clip id from the digest's echo_clips; 0 otherwise."),
		"signature": _e(v("signatures", []), "replay_echo signature: which habit; none otherwise."),
		"text": _s("text with quote_id 0: the line itself, at most %d chars, no quotation marks; empty otherwise." % limit("text")),
		"where": _e(v("text_where", []), "text: wall (written in the room) or whisper (a quiet caption); none otherwise."),
		"quote_id": _i("text: 0 for your own words, or a public-domain quotation id: " + "; ".join(qdoc)),
		"target": _e(v("targets", []), "emphasise: which existing salient; none otherwise."),
		"tint": _s("emphasise: tint #rrggbb; #ffffff otherwise."),
		"swap_archetype": _s("emphasise nearest_lure: new lure archetype (%s) or none." % ", ".join(PackedStringArray(kits["lure"]["archetypes"]))),
		"bleed": _s("bleed: an id from the digest's bleeds; none otherwise."),
	})

## Tools for a job kind: "synchronicity" or "author".
static func tools_for(job: String) -> Array:
	if job == "synchronicity":
		return [tool_sync(), tool_noop()]
	return [tool_variant(), tool_body(), tool_noop()]
