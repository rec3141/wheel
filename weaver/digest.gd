class_name WeaverDigest
extends RefCounted
## Play -> a compact JSON digest: the only thing the Weaver ever sends.
## Stance counts and recent events of this life, the karma vector and merit,
## the five signatures, recent ledger lines, recent lives, echo clips that a
## synchronicity may replay, existing variants and bodies, and what is near
## the player. Never the save file, never paths, settings, the key or
## anything outside the game. Numbers are rounded; keys are sorted when
## serialised, so equal play gives equal bytes.

## game: the Game autoload (or anything with karma, recorder, ledger, echoes,
## signatures, life, realm_visits). w: the current World or null.
## extra: {job, lives (Array), registry, budget, likely_next}.
static func build(game, w, extra: Dictionary = {}) -> Dictionary:
	var d := {"v": 1, "job": String(extra.get("job", "synchronicity"))}
	var realm := String(w.realm_id) if w != null else String(game.realm_id)
	d["realm"] = realm
	d["life"] = int(game.life)
	d["visit"] = int(game.realm_visits.get(StringName(realm), game.realm_visits.get(realm, 0)))
	if w != null:
		d["t"] = roundi(w.time)
		d["hp"] = roundi(w.player.hp)
		if w.sentence and w.sentence.enabled:
			d["term_left"] = roundi(w.sentence.remaining)
	d["karma"] = _karma(game.karma)
	d["stances"] = _stance_counts(game.recorder.life_log)
	d["recent"] = _recent(game.recorder.life_log, Tuning.i("weaver.digest_events", 16))
	d["signatures"] = _signatures(game.signatures)
	d["ledger"] = _ledger(game.ledger, Tuning.i("weaver.digest_ledger", 6))
	d["lives"] = extra.get("lives", []).slice(-Tuning.i("weaver.digest_lives", 8))
	d["echo_clips"] = _clips(game.echoes, realm)
	var reg: WeaverRegistry = extra.get("registry", null)
	d["variants"] = reg.variant_ids() if reg else []
	d["sprites"] = reg.sprite_ids() if reg else []
	d["bodies"] = AnimalBodies.ids()
	if extra.has("budget"):
		d["budget"] = extra["budget"]
	if extra.has("likely_next"):
		d["likely_next"] = extra["likely_next"]
	if w != null:
		d["here"] = _here(w)
		d["bleeds"] = bleeds(w)
	return d

static func to_json(d: Dictionary) -> String:
	return JSON.stringify(d, "", true)

static func _r(x: float) -> float:
	return snappedf(x, 0.01)

static func _karma(k: Karma) -> Dictionary:
	var fast := {}
	var slow := {}
	for key in Karma.KEYS:
		fast[key] = _r(k.fast[key])
		slow[key] = _r(k.slow[key])
	var dom := k.dominant()
	return {"fast": fast, "slow": slow, "merit": _r(k.merit), "dominant": dom if dom != "" and k.blended(dom) > 0.0 else "none"}

## "stance:archetype" -> count, this life.
static func _stance_counts(log: Array) -> Dictionary:
	var out := {}
	for e in log:
		if e[1] == "stance":
			var p: Dictionary = e[2]
			var key := "%s:%s" % [p.get("stance", ""), p.get("archetype", p.get("kind", ""))]
			out[key] = int(out.get(key, 0)) + 1
	return out

const _RECENT_KEEP := ["stance", "killed", "helped", "tend", "dissolved", "player_hurt", "ledger_write",
	"entered_chunk", "responsive", "rigid", "open_gate", "lure_spent", "surrender", "bystander_died", "weaver_applied"]

static func _recent(log: Array, n: int) -> Array:
	var out := []
	for i in range(log.size() - 1, -1, -1):
		if out.size() >= n:
			break
		var e: Array = log[i]
		if not _RECENT_KEEP.has(e[1]):
			continue
		var p: Dictionary = e[2]
		var row := [snappedf(float(e[0]), 0.1), e[1]]
		for k in ["stance", "kind", "archetype", "chunk", "kind_", "text"]:
			if p.has(k) and (p[k] is String or p[k] is StringName):
				row.append(String(p[k]).substr(0, 60))
		out.push_front(row)
	return out

static func _signatures(s: Signatures) -> Dictionary:
	var out := {}
	for name in Signatures.NAMES:
		var n := s.count(name)
		if n <= 0:
			continue
		var row := {"count": n}
		var dd: Dictionary = s.data.get(name, {})
		match name:
			"favourite_lure":
				row["archetype"] = dd.get("archetype", "")
			"favourite_route":
				row["route"] = dd.get("route", [])
			"fire_cadence":
				row["interval"] = _r(float(dd.get("interval", 0.0)))
			"panic_spray":
				row["sweep"] = _r(float(dd.get("sweep", 0.0)))
		out[name] = row
	return out

static func _ledger(ledger: Array, n: int) -> Array:
	var out := []
	for e in ledger.slice(-n):
		out.append({"realm": String(e.get("realm", "")), "kind": String(e.get("kind", "")),
			"text": String(e.get("text", "")).substr(0, 80), "life": int(e.get("life", 0))})
	return out

static func _clips(store: EchoStore, realm: String) -> Array:
	var out := []
	for c in store.clips:
		if String(c.get("realm", "")) == realm:
			out.append({"id": int(c["id"]), "chunk": String(c.get("chunk", "")), "cause": String(c.get("cause", "")), "life": int(c.get("life", 0))})
	return out.slice(-8)

static func _here(w) -> Dictionary:
	var slot: Dictionary = w.current_slot()
	var near := []
	for e in w.entities:
		if e.alive and e.salient and e.kind != &"echo":
			var dist: float = e.pos.distance_to(w.player.pos)
			if dist < 24.0:
				near.append([String(e.kind), String(e.archetype), roundi(dist), String(w.stance.current(e.id))])
	near.sort_custom(func(a, b): return a[2] < b[2])
	return {"chunk": String(slot.get("chunk", "")), "landmark": bool(slot.get("landmark", false)), "near": near.slice(0, 8)}

## Authored bleed ids the current realm declares (realm JSON "bleed": {id: ...}).
static func bleeds(w) -> Array:
	var b = w.data.get("bleed", {})
	var out: Array = b.keys() if b is Dictionary else []
	out.sort()
	return out
