extends Realm
## Generated realm: a data-driven interpreter that runs a validated Weaver
## variant spec (data.variant, see docs/WEAVER_SCHEMA.md) on the chassis
## with no realm-specific code. World loads it when Game hands a variant in
## the life's context (context.realm_data / realm_script); w.realm_id stays the
## realm the router picked, so the sentence, karma defaults and routing apply
## as usual.
##
## | Primitive        | What it does                                                    |
## |------------------|-----------------------------------------------------------------|
## | spawns           | kit entities (Pursuer, Bystander, Lure) at room markers, else   |
## |                  | at seeded floor cells outside the start room                    |
## | blows            | land on Attack, Charge or Retreat (stance majority), pass       |
## |                  | through Hold; the primary action hits a pursuer under Attack    |
## | trap             | multiply_on_kill | snake (Director) | lure_drain | shifting (Pig)|
## | exits            | hold_pursuer (a pursuer dissolves under Hold) | tend (a          |
## |                  | bystander is helped) | hold_lure (Hold a lure N s) | reach.       |
## |                  | Any met exit opens the gate; walking onto a gate marker ends    |
## |                  | the life (end_info.exit = the exit type, .variant = spec id)    |
## | sentence         | core/sentence.gd by realm id (expiry: cause "expired")          |

var spec: Dictionary = {}
var gate_open := false
var opened_by := ""
var drained := 0
var _pursuer_spec: Dictionary = {}
var _exits: Dictionary = {}       ## type -> seconds
var _trap := ""
var _trap_amount := 0.0
var _spawn_rng := RandomNumberGenerator.new()

func setup() -> void:
	spec = data.get("variant", {})
	_spawn_rng.seed = hash([w.life_seed, "generated"])
	_trap = String(spec.get("trap", {}).get("type", ""))
	_trap_amount = float(spec.get("trap", {}).get("amount", 0.0))
	for e in spec.get("exits", []):
		_exits[String(e["type"])] = float(e.get("seconds", 0.0))
	Bus.subscribe(&"strike", _on_strike)
	Bus.subscribe(&"killed", _on_killed)
	Bus.subscribe(&"dissolved", _on_dissolved)
	Bus.subscribe(&"helped", _on_helped)
	Bus.subscribe(&"stance", _on_stance)
	for s in spec.get("spawns", []):
		if String(s["kit"]) == "pursuer" and _pursuer_spec.is_empty():
			_pursuer_spec = s
		var pts := _positions(String(s["marker"]), int(s["count"]))
		for p in pts:
			w.spawn(make(s, p))
	if not _pursuer_spec.is_empty():
		w.director.hunter_factory = func(p: Vector2) -> Entity: return make(_pursuer_spec, p)
	if String(spec.get("realm", "")) == "hell" and not _pursuer_spec.is_empty():
		weapon_sprite = &"gun_raised"
	if _exits.has("reach"):
		_open("reach")
	var line := String(spec.get("entry_text", ""))
	if line != "":
		Bus.emit(&"hud_message", {"text": line, "seconds": 4.0})

## Build a kit entity from a spawn spec.
func make(s: Dictionary, p: Vector2) -> Entity:
	var e: Entity
	match String(s["kit"]):
		"pursuer":
			var pu := Pursuer.new()
			pu.speed = float(s["speed"])
			pu.damage = float(s["damage"])
			pu.hold_to_dissolve = _exits.get("hold_pursuer", float(s["hold_seconds"]))
			e = pu
		"bystander":
			var b := Bystander.new()
			b.speed = float(s["speed"])
			b.set_need(bool(s["needs_help"]))
			b.waypoints = [p, p + Vector2(w.level.grid.cell_size * 1.5, 0.0)]
			e = b
		_:
			var l := Lure.new()
			l.recede_speed = float(s["speed"]) * 3.0
			e = l
	e.archetype = StringName(s["archetype"])
	e.sprite = StringName(s["sprite"])
	e.pos = p
	return e

## Marker positions first (level order), then seeded floor cells outside the
## start room.
func _positions(marker: String, n: int) -> Array:
	var out := []
	for p in w.level.markers(marker):
		if out.size() >= n:
			return out
		out.append(p)
	var g := w.level.grid
	var start_slot: int = w.level.slot_at_cell(g.cell_of(w.player.pos)).get("index", -1)
	var reach := g.reachable_set(g.cell_of(w.player.pos), true)
	var cells := []
	for c in reach:
		if g.slot_of[c.y * g.width + c.x] != start_slot and not g.blocks(c):
			cells.append(c)
	cells.sort()
	while out.size() < n and not cells.is_empty():
		out.append(g.center(cells[_spawn_rng.randi_range(0, cells.size() - 1)]))
	return out

func _open(by: String) -> void:
	if gate_open:
		return
	gate_open = true
	opened_by = by
	Bus.emit(&"gate_opened", {"by": by, "variant": spec.get("id", ""), "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "gate_open", "text": "a way opens"})

func _on_strike(d: Dictionary) -> void:
	var st: StringName = w.stance.majority(d["id"], w.time)
	if st in [StanceClassifier.ATTACK, StanceClassifier.CHARGE, StanceClassifier.RETREAT]:
		w.damage_player(float(d["damage"]), d["id"])

func _on_killed(_d: Dictionary) -> void:
	if _trap != "multiply_on_kill" or _pursuer_spec.is_empty():
		return
	for i in range(int(_trap_amount)):
		if w.of_kind(&"pursuer").size() >= Tuning.i("weaver.max_pursuers", 12):
			return
		var p = Weaver.cell_for(w, w.rng, "behind_unseen")
		if p == null:
			p = Weaver.cell_for(w, w.rng, "ahead_unseen")
		if p != null:
			w.spawn(make(_pursuer_spec, p))

func _on_dissolved(d: Dictionary) -> void:
	if _exits.has("hold_pursuer") and d.get("kind", &"") == &"pursuer":
		_open("hold_pursuer")

func _on_helped(_d: Dictionary) -> void:
	if _exits.has("tend"):
		_open("tend")

func _on_stance(d: Dictionary) -> void:
	if _trap == "lure_drain" and d["stance"] == StanceClassifier.PURSUE and d.get("kind", &"") == &"lure":
		drained += 1
		w.player.max_hp = maxf(10.0, w.player.max_hp * (1.0 - _trap_amount))
		w.player.hp = minf(w.player.hp, w.player.max_hp)
		Bus.emit(&"cue", {"name": "drain", "text": "something thins"})

func tick(_dt: float, inp: InputFrame) -> void:
	if inp.action_pressed:
		for e in w.of_kind(&"pursuer"):
			if w.stance.current(e.id) == StanceClassifier.ATTACK:
				e.hit(w, 1.0)
				break
	if _exits.has("hold_lure") and not gate_open:
		for e in w.of_kind(&"lure"):
			if w.stance.current(e.id) == StanceClassifier.HOLD and w.stance.held_for(e.id, w.time) >= _exits["hold_lure"]:
				_open("hold_lure")
				break
	if gate_open:
		for g in w.level.markers("g"):
			if w.player.pos.distance_to(g) < Tuning.f("weaver.gate_radius", 1.0):
				exit_to(&"", {"exit": opened_by, "variant": String(spec.get("id", ""))})
				return

func debug_lines() -> Array:
	return ["variant %s (%s): trap %s, exits %s, gate %s" % [spec.get("id", "?"), spec.get("realm", "?"), _trap,
		",".join(PackedStringArray(_exits.keys())), opened_by if gate_open else "shut"]]
