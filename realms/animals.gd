extends Realm
## Animals. One shared five-chunk map. Each life is a body drawn from the seed
## (the card shown at the end of the previous animal life names it). Bodies
## are data (data/bodies/*.json via AnimalBodies; the Weaver can add more at
## runtime): a render profile merged into this life's profile, movement, a
## sense, an optional steer and a death rule, from a fixed vocabulary:
##   sense: echo (primary clicks; the ring reveals), scent (trails, nose
##          radius), lamplight (a shape by a lamp), sight (plain radius)
##   steer: light (pull toward the brightest light in view)
##   death: clock (the lifespan), meter (each action fills a hidden meter),
##          contact (touching a flame...)
## Lives last the body's "life" range (default animals.life_min..life_max).
##
## Trap: death is sudden and teaches nothing (bat: clicks fill a predator
## meter; dog: the clock runs out; moth: steered into the flame). A
## silhouette card shows the next body (Bus animal_card).
##
## Leash: each life walls off one filler chunk, the one farthest from the
## player's most-used route, never cutting the map apart (Game.flags.animals).
##
## Ways out (end_info "exit"): "tend" - the one creature in trouble,
## perceptible only through the body's sense; "sentence" - the karmic term
## (core/sentence.gd). Deaths carry end_info "death" (the rule) and "body".

const TARGET_SCENT := Color(1.0, 0.82, 0.2, 0.95)
const WANDER_SCENT := Color(0.35, 0.55, 1.0, 0.75)

## The creature in trouble.
class Creature extends Bystander:
	var revealed_until := -1.0

	func _init() -> void:
		super()
		archetype = &"creature"
		sprite = &"animal_trapped"
		scale = 0.5

	func hidden_from_player(w: World) -> bool:
		return w.time > revealed_until

	func revealed(w: World) -> bool:
		return w.time <= revealed_until

var body := ""
var bd: Dictionary = {}          ## the body's data (AnimalBodies)
var next_body := ""
var lifespan := 90.0
var meter := 0.0                 ## bat predator meter, 0..1
var target: Creature
var target_lamp: Entity
var flame: Entity
var lights: Array = []           ## every light entity (lamps + flame)
var wanderers: Array = []
var removed: Array = []          ## slot ids walled off by the leash
var death_cause := ""
var _use: Dictionary = {}        ## slot id -> seconds spent this life
var _trail_t := 0.0
var _helped_at := -1.0

func _state() -> Dictionary:
	if not Game.flags.has("animals") or not (Game.flags["animals"] is Dictionary):
		Game.flags["animals"] = {"removed": [], "use": {}, "next_body": ""}
	return Game.flags["animals"]

func setup() -> void:
	var st := _state()
	var ids := AnimalBodies.ids()
	var forced := String(Game.flags.get("animals_body", ""))
	if AnimalBodies.has(forced):
		body = forced
	elif AnimalBodies.has(String(st.get("next_body", ""))):
		body = String(st["next_body"])
	else:
		body = ids[w.rng.randi_range(0, ids.size() - 1)]
	next_body = ids[w.rng.randi_range(0, ids.size() - 1)]
	bd = AnimalBodies.get_body(body)
	_apply_body()
	var life: Array = bd.get("life", [Tuning.f("animals.life_min", 60.0), Tuning.f("animals.life_max", 120.0)])
	if Tuning.v("animals.life_override") != null:
		life = Tuning.v("animals.life_override")
	lifespan = w.rng.randf_range(float(life[0]), float(life[1]))
	removed = st.get("removed", []).duplicate()
	for id in removed:
		if w.level.slot_by_id.has(id):
			wall_off(w.level, w.level.slot_by_id[id])
	_spawn_target()
	_spawn_lights()
	_spawn_wanderers()
	_debug_place(String(Game.flags.get("animals_debug", "")))
	Bus.subscribe(&"helped", _on_helped)
	Bus.subscribe(&"life_ended", _on_life_ended)
	Bus.emit(&"animal_body", {"body": body, "name": bd.get("name", body), "card": bd.get("card", ""), "lifespan": lifespan, "realm": w.realm_id})

## Merge the body's profile over the realm's and apply its movement.
func _apply_body() -> void:
	var prof: Dictionary = data.get("profile", {}).duplicate(true)
	var bp: Dictionary = bd.get("profile", {})
	for k in bp:
		if bp[k] is Dictionary and prof.get(k) is Dictionary:
			var merged: Dictionary = prof[k].duplicate(true)
			merged.merge(bp[k], true)
			prof[k] = merged
		else:
			prof[k] = bp[k]
	data["profile"] = prof
	w.data["profile"] = prof
	w.player.speed_scale = float(prof.get("movement", {}).get("speed_scale", 1.0))
	w.fov_scale = float(prof.get("fov_deg", 75.0)) / Tuning.f("perception.fov_deg", 75.0)

# --- the leash ---------------------------------------------------------------

## Wall a slot off: every cell solid, and the neighbours' sockets into it closed.
static func wall_off(level: Level, slot: Dictionary) -> void:
	var g := level.grid
	for c in slot["cells"]:
		g.set_cell(c, Grid.WALL)
		g.doors.erase(c)
	slot["markers"] = {}
	for k in slot["sockets"].keys():
		var other: Dictionary = level.slot_by_id[slot["sockets"][k]]
		var back := Level._opposite(k)
		for sc in Level.SOCKETS[back]:
			g.set_cell(level.origin(other) + sc, Grid.WALL)
		other["sockets"].erase(back)
	slot["sockets"] = {}
	slot["removed"] = true

## The filler slot to remove after this life, or "" if none may go.
## Farthest (in links) from the most-used route; never disconnects the map.
static func choose_removal(spec: Dictionary, removed: Array, use: Dictionary) -> String:
	var slots: Array = spec.get("slots", [])
	var alive := []
	var landmark := {}
	for s in slots:
		var id := String(s["id"])
		landmark[id] = s.has("chunk")
		if not removed.has(id):
			alive.append(id)
	if alive.size() <= Tuning.i("animals.min_slots", 2):
		return ""
	var adj := {}
	for id in alive:
		adj[id] = []
	for l in spec.get("links", []):
		var a := String(l[0])
		var b := String(l[1])
		if adj.has(a) and adj.has(b):
			adj[a].append(b)
			adj[b].append(a)
	var maxu := 0.0
	for id in alive:
		maxu = maxf(maxu, float(use.get(id, 0.0)))
	var route := []
	for id in alive:
		var u := float(use.get(id, 0.0))
		if u > 0.0 and u >= maxu * Tuning.f("animals.route_fraction", 0.5):
			route.append(id)
	if route.is_empty():
		for id in alive:
			if landmark[id]:
				route.append(id)
	var dist := _bfs(adj, route)
	var keyed := []
	for id in alive:
		if not landmark[id]:
			keyed.append([-int(dist.get(id, 999)), float(use.get(id, 0.0)), id])
	keyed.sort()
	var cands := keyed.map(func(k): return k[2])
	for id in cands:
		var rest := alive.filter(func(x): return x != id)
		var adj2 := {}
		for x in rest:
			adj2[x] = adj[x].filter(func(y): return y != id)
		if _bfs(adj2, [rest[0]]).size() == rest.size():
			return id
	return ""

static func _bfs(adj: Dictionary, from: Array) -> Dictionary:
	var dist := {}
	var q := []
	for f in from:
		if adj.has(f):
			dist[f] = 0
			q.append(f)
	var head := 0
	while head < q.size():
		var c: String = q[head]
		head += 1
		for n in adj[c]:
			if not dist.has(n):
				dist[n] = dist[c] + 1
				q.append(n)
	return dist

# --- spawning -----------------------------------------------------------------

func _start_slot() -> Dictionary:
	return w.level.slot_at_cell(w.level.grid.cell_of(w.player.pos))

func _open_slots() -> Array:
	var start: Dictionary = _start_slot()
	return w.level.slots.filter(func(s): return not s.get("removed", false) and s["index"] != start.get("index", -1))

func _floor_cells(slot: Dictionary) -> Array:
	return slot["cells"].filter(func(c): return not w.level.grid.blocks(c))

func _spawn_target() -> void:
	var slots := _open_slots()
	if slots.is_empty():
		slots = [_start_slot()]
	var slot: Dictionary = slots[w.rng.randi_range(0, slots.size() - 1)]
	var spots: Array = slot["markers"].get("b", [])
	var p: Vector2
	if spots.size() > 0:
		p = spots[w.rng.randi_range(0, spots.size() - 1)]
	else:
		var cells := _floor_cells(slot)
		p = w.level.grid.center(cells[w.rng.randi_range(0, cells.size() - 1)])
	target = Creature.new()
	target.pos = p
	target.set_need(true)
	target.state["mark"] = 1.0
	target.state["scent"] = TARGET_SCENT
	target.state["scent_width"] = 0.4
	target.state["scent_height"] = 0.3
	target.hidden = _sense() != "echo"
	w.spawn(target)
	_lay_target_trail()

## The creature's recent path: from a cell some way off to where it hides.
func _lay_target_trail() -> void:
	var g := w.level.grid
	var tc := g.cell_of(target.pos)
	var reach := g.reachable_set(tc).keys()
	var far := []
	var min_cells := Tuning.i("animals.target_trail_min_cells", 10)
	for c in reach:
		if absi(c.x - tc.x) + absi(c.y - tc.y) >= min_cells:
			far.append(c)
	if far.is_empty():
		far = reach
	far.sort()
	var from: Vector2i = far[w.rng.randi_range(0, far.size() - 1)]
	var path := g.path(from, tc)
	var trail := []
	for c in path:
		trail.append(Vector3(g.center(c).x, g.center(c).y, 0.0))
	target.state["trail"] = trail
	_restamp_target_trail()

func _restamp_target_trail() -> void:
	var trail: Array = target.state.get("trail", [])
	var step := Tuning.f("animals.target_trail_step", 0.4)
	for i in range(trail.size()):
		var v: Vector3 = trail[i]
		trail[i] = Vector3(v.x, v.y, w.time - (trail.size() - 1 - i) * step)

func _light(p: Vector2, arche: StringName, intensity: float, col: Color) -> Entity:
	var e := Entity.new()
	e.kind = &"light"
	e.archetype = arche
	e.sprite = arche
	e.pos = p
	e.tint = col
	e.scale = 0.5 if arche == &"lamp" else 0.45
	e.height = 0.9
	e.state["light"] = intensity
	e.state["glow"] = 1.0
	lights.append(w.spawn(e))
	return e

func _spawn_lights() -> void:
	var g := w.level.grid
	# the lamp the creature shelters by
	var tc := g.cell_of(target.pos)
	var best := Vector2i(-1, -1)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		if not g.blocks(tc + d):
			best = tc + d
			break
	var lp: Vector2 = g.center(best) if best.x >= 0 else target.pos + Vector2(0.6, 0.0)
	target_lamp = _light(lp, &"lamp", Tuning.f("animals.lamp_light", 1.2), Color(1.0, 0.95, 0.82))
	# other lights at 'o' markers: the flame first, nearest the start, then lamps
	var tslot: int = w.level.slot_at_cell(tc).get("index", -1)
	var spots := []
	for s in w.level.slots:
		if s.get("removed", false):
			continue
		for p in s["markers"].get("o", []):
			if s["index"] != tslot:
				spots.append(p)
	var start: Vector2 = w.player.pos
	spots.sort_custom(func(a, b): return a.distance_to(start) < b.distance_to(start))
	if spots.size() > 0:
		# not right on top of the nest: the second-nearest if there is one
		var fi := 1 if spots.size() > 1 else 0
		flame = _light(spots[fi], &"flame", Tuning.f("animals.flame_light", 3.0), Color(1.0, 0.6, 0.25))
		spots.remove_at(fi)
	for i in range(mini(spots.size(), Tuning.i("animals.max_lamps", 3))):
		_light(spots[i], &"lamp", Tuning.f("animals.lamp_light", 1.2), Color(1.0, 0.95, 0.82))

func _spawn_wanderers() -> void:
	var g := w.level.grid
	var reach := g.reachable_set(g.cell_of(w.player.pos)).keys()
	reach.sort()
	if reach.size() < 4:
		return
	for i in range(Tuning.i("animals.wanderers", 3)):
		var b := Bystander.new()
		b.archetype = &"animal"
		b.sprite = &"animal_creature"
		b.scale = 0.45
		b.speed = Tuning.f("animals.wanderer_speed", 1.1)
		b.salient = false
		for k in range(4):
			b.waypoints.append(g.center(reach[w.rng.randi_range(0, reach.size() - 1)]))
		b.pos = b.waypoints[0]
		b.state["scent"] = WANDER_SCENT
		b.state["scent_height"] = 0.25
		b.state["trail"] = []
		wanderers.append(w.spawn(b))

## Screenshot/debug placement (Game.flags.animals_debug, e.g. --flag
## animals_debug=trail): trail | target | lamp | flame.
func _debug_place(where: String) -> void:
	var at := Vector2.INF
	var look := Vector2.INF
	match where:
		"trail":
			var tr: Array = target.state.get("trail", [])
			if tr.size() > 3:
				at = Vector2(tr[0].x, tr[0].y)
				look = Vector2(tr[3].x, tr[3].y)
		"target":
			look = target.pos
		"lamp":
			look = target_lamp.pos
		"flame":
			if flame:
				look = flame.pos
	if look == Vector2.INF:
		return
	if at == Vector2.INF:
		# stand a few metres off, in sight of it
		var g := w.level.grid
		var best := w.player.pos
		var best_d := INF
		for c in g.reachable_set(g.cell_of(w.player.pos)).keys():
			var p: Vector2 = g.center(c)
			var d := absf(p.distance_to(look) - 5.0)
			if d < best_d and g.line_of_sight(p, look):
				best_d = d
				best = p
		at = best
	w.player.pos = at
	w.player.yaw = (look - at).angle()

# --- the life -----------------------------------------------------------------

func tick(dt: float, inp: InputFrame) -> void:
	var slot := w.current_slot()
	if not slot.is_empty():
		_use[slot["id"]] = float(_use.get(slot["id"], 0.0)) + dt
	_lay_trails(dt)
	if _helped_at >= 0.0:
		w.player.steer = Vector2.ZERO
		if w.time - _helped_at >= Tuning.f("animals.exit_delay", 1.5):
			exit_to(&"", {"exit": "tend", "body": body})
		return
	if inp.action_pressed:
		_on_action()
	var dr: Dictionary = bd.get("death", {})
	match String(dr.get("type", "clock")):
		"meter":
			meter = maxf(0.0, meter - float(dr.get("decay", 0.0)) * dt)
			if meter >= 1.0:
				_die("meter")
				return
		"contact":
			var r := float(dr.get("radius", 0.7))
			for e in w.entities:
				if e.alive and e.archetype == StringName(dr.get("with", "flame")) and w.player.pos.distance_to(e.pos) <= r:
					_die("contact")
					return
	if String(bd.get("steer", {}).get("type", "none")) == "light":
		w.player.steer = light_steer()
	else:
		w.player.steer = Vector2.ZERO
	_tick_sense()
	if w.time >= lifespan and death_cause == "":
		_die("clock")

func _sense() -> String:
	return String(bd.get("sense", {}).get("type", "sight"))

## Primary action: an echo click for echo senses; fills a meter death.
func _on_action() -> void:
	var dr: Dictionary = bd.get("death", {})
	if String(dr.get("type", "")) == "meter":
		meter += float(dr.get("per_action", 0.0))
	if _sense() == "echo":
		var rng := float(bd["sense"].get("range", Tuning.f("animals.echo_reveal_range", 22.0)))
		Bus.emit(&"echo_click", {"pos": w.player.pos, "range": rng, "realm": w.realm_id})
		Bus.emit(&"sfx", {"name": "bat_click", "realm": w.realm_id})   # its visual twin is the ring
		var d := w.player.pos.distance_to(target.pos)
		if d <= rng and w.level.grid.line_of_sight(w.player.pos, target.pos):
			target.revealed_until = w.time + d / Tuning.f("render.echo_speed", 12.0) + Tuning.f("render.echo_fade", 2.0)

## Non-echo senses: the creature shows within the sense's radius, in sight.
func _tick_sense() -> void:
	var s := _sense()
	if s == "echo":
		return
	var r := float(bd["sense"].get("radius", 3.5))
	if w.player.pos.distance_to(target.pos) <= r and w.level.grid.line_of_sight(w.player.pos, target.pos):
		target.revealed_until = w.time + 0.5
	target.hidden = not target.revealed(w)

## Pull toward the brightest light in view (intensity over distance).
func light_steer() -> Vector2:
	var best: Entity = null
	var best_s := 0.0
	var sp: Dictionary = bd.get("steer", {})
	var fall := float(sp.get("falloff", Tuning.f("animals.steer_falloff", 6.0)))
	for e in lights:
		if not e.alive:
			continue
		var pi: Dictionary = w.perception.info.get(e.id, {})
		if not pi.get("in_view", false):
			continue
		var d: float = pi["dist"]
		var s := float(e.state.get("light", 0.0)) / (1.0 + (d / fall) * (d / fall))
		if s > best_s:
			best_s = s
			best = e
	if best == null:
		return Vector2.ZERO
	var dir := (best.pos - w.player.pos).normalized()
	return dir * minf(float(sp.get("max", Tuning.f("animals.steer_max", 2.6))), float(sp.get("strength", Tuning.f("animals.steer", 3.0))) * best_s)

## Recent paths for the dog's nose: wanderers lay points as they move; the
## creature in trouble keeps its trail fresh.
func _lay_trails(dt: float) -> void:
	_trail_t += dt
	if target and target.alive:
		_restamp_target_trail()
	if _trail_t < Tuning.f("animals.trail_sample", 0.25):
		return
	_trail_t = 0.0
	var keep := Tuning.f("render.scent_seconds", 20.0)
	var cap := Tuning.i("animals.trail_points", 120)
	for b in wanderers:
		if not b.alive:
			continue
		var trail: Array = b.state["trail"]
		if trail.is_empty() or Vector2(trail[-1].x, trail[-1].y).distance_to(b.pos) > 0.3:
			trail.append(Vector3(b.pos.x, b.pos.y, w.time))
		while trail.size() > 0 and (trail.size() > cap or w.time - float(trail[0].z) > keep):
			trail.pop_front()

## Sudden death by the body's rule ("meter", "contact", "clock").
func _die(rule: String) -> void:
	if death_cause != "":
		return
	death_cause = rule
	w.player.steer = Vector2.ZERO
	var dr: Dictionary = bd.get("death", {})
	Bus.emit(&"animal_death", {"body": body, "cause": rule, "realm": w.realm_id})
	var sound := String(dr.get("sound", ""))
	if sound != "":
		Bus.emit(&"sfx", {"name": sound, "realm": w.realm_id})
		Bus.emit(&"cue", {"name": sound, "text": String(dr.get("text", sound))})
	w.damage_player(w.player.hp + 1.0)
	w.end_life({"cause": "death", "death": rule, "body": body})

func _on_helped(d: Dictionary) -> void:
	if target == null or int(d.get("id", -1)) != target.id or _helped_at >= 0.0:
		return
	_helped_at = w.time
	target.revealed_until = 1e9
	target.hidden = false
	w.witness("tend", "tended a creature in trouble, as a %s" % body)
	Bus.emit(&"cue", {"name": "creature_settles", "text": "the creature settles"})

func _on_life_ended(d: Dictionary) -> void:
	if String(d.get("realm", "")) != String(w.realm_id):
		return
	var st := _state()
	var use: Dictionary = st.get("use", {})
	for id in _use:
		use[id] = float(use.get(id, 0.0)) + float(_use[id])
	st["use"] = use
	var gone := choose_removal(data.get("level", {}), st.get("removed", []), use)
	if gone != "":
		st["removed"].append(gone)
		Bus.emit(&"leash", {"slot": gone, "realm": w.realm_id})
	st["next_body"] = next_body
	var nb := AnimalBodies.get_body(next_body)
	Bus.emit(&"animal_card", {"body": next_body, "name": nb.get("name", next_body), "card": nb.get("card", ""), "next": true, "realm": w.realm_id})

func debug_lines() -> Array:
	return ["animals: %s  life %.0f/%.0fs  meter %.2f  steer %s  removed %s%s" % [
		body, w.time, lifespan, meter, w.player.steer.snapped(Vector2(0.1, 0.1)), removed,
		"  target revealed" if target and target.revealed(w) else ""]]
