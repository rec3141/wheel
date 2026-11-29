class_name Supply
extends RefCounted
## The world answers karma. Each supply rule spawns something over time
## (healing potions, offerings, ammo glitter...) at a rate scaled by the
## player's karma vector, their merit, and what they have done this life:
##
##   rate = clamp(exp( sum(karma_coef * blended value)
##                   + merit_coef * min(merit / merit_ref, 3)
##                   + sum(event_coef * count of event this life) ), min_rate, max_rate)
##
## e.g. Hell's potions come faster with merit and dissolved/healed demons,
## slower with aversion and kills. Rules: data/supply.json by realm, or a realm
## JSON "supply" list (overrides). Spawns respect the director's spatial trust
## lightly (never in view) and a max alive count.

var w: World
var rules: Array = []
var _acc: Dictionary = {}       ## rule id -> progress toward next spawn
var _alive: Dictionary = {}     ## rule id -> Array of entity ids
var counts: Dictionary = {}     ## event name -> count this life

func _init(world: World) -> void:
	w = world
	var table: Dictionary = JsonUtil.load_dict("res://data/supply.json").get("realms", {})
	var r = w.data.get("supply", table.get(String(w.realm_id), []))
	if r is Array:
		rules = r
	var evs := {}
	for rule in rules:
		_acc[rule["id"]] = float(rule.get("start", 0.0))
		_alive[rule["id"]] = []
		for e in rule.get("events", {}):
			evs[e] = true
	for e in evs:
		Bus.subscribe(StringName(e), _counter(e))

func _counter(e: String) -> Callable:
	return func(_d): counts[e] = counts.get(e, 0) + 1

func rate(rule: Dictionary) -> float:
	var k: Karma = w.context.get("karma", Game.karma)
	var s := 0.0
	var kc: Dictionary = rule.get("karma", {})
	for key in kc:
		if key == "merit":
			s += float(kc[key]) * minf(k.merit / Tuning.f("supply.merit_ref", 10.0), 3.0)
		elif k.fast.has(key):
			s += float(kc[key]) * k.blended(key)
	var ec: Dictionary = rule.get("events", {})
	for e in ec:
		s += float(ec[e]) * counts.get(e, 0)
	return clampf(exp(s), float(rule.get("min_rate", 0.1)), float(rule.get("max_rate", 4.0)))

func tick(dt: float) -> void:
	for rule in rules:
		var id: String = rule["id"]
		_alive[id] = _alive[id].filter(func(eid): return w.entity(eid) != null)
		if _alive[id].size() >= int(rule.get("max_alive", 3)):
			continue
		_acc[id] += dt * rate(rule) / maxf(1.0, float(rule.get("every", 30.0)))
		if _acc[id] >= 1.0:
			var p = _place(rule)
			if p != null:
				_acc[id] = 0.0
				var e := _make(rule)
				e.pos = p
				e.state["source"] = "supply:" + id
				w.spawn(e)
				_alive[id].append(e.id)
				Bus.emit(&"supply_spawn", {"rule": id, "id": e.id, "rate": rate(rule), "realm": w.realm_id})

func _make(rule: Dictionary) -> Entity:
	var e: Entity
	match String(rule.get("kind", "pickup")):
		"pickup":
			var pk := Pickup.new()
			pk.heal = float(rule.get("heal", 0.0))
			e = pk
		"lure":
			e = Lure.new()
		"bystander":
			e = Bystander.new()
		_:
			e = Entity.new()
	e.archetype = StringName(rule.get("archetype", e.archetype))
	e.sprite = StringName(rule.get("sprite", e.sprite))
	return e

## A floor position out of the player's sight: a marker if the rule names
## one, otherwise any reachable unseen floor cell.
func _place(rule: Dictionary):
	var g: Grid = w.level.grid
	var cands: Array = []
	var mk := String(rule.get("markers", ""))
	if mk != "":
		cands = w.level.markers(mk).duplicate()
	if cands.is_empty():
		for s in w.level.slots:
			for c in s["cells"]:
				if not g.blocks(c):
					cands.append(g.center(c))
	var tries := 0
	while tries < 20 and cands.size() > 0:
		tries += 1
		var p: Vector2 = cands[w.rng.randi_range(0, cands.size() - 1)]
		var c := g.cell_of(p)
		if not w.perception.visible.has(c) and p.distance_to(w.player.pos) > 4.0:
			return p
	return null

func debug_lines() -> Array:
	var out := []
	for rule in rules:
		out.append("supply %s x%.2f alive %d" % [rule["id"], rate(rule), _alive[rule["id"]].size()])
	return out
