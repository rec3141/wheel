extends Realm
## Hell. One demon type, one gun (hitscan on the primary action, unlimited
## ammo).
##
## | Entries (context.entry -> arrival)  | Exits (end_info.exit)                       |
## |-------------------------------------|---------------------------------------------|
## | bardo roll on aversion ("rolled"):  | "gate": Hold a demon -> gate opens, walk    |
## |   start room, riff from the start   |   through (-> bardo)                        |
## | gods, exit "merit_spent" ("fallen"):| "harness": take a harnessed sufferer's      |
## |   land in the dead end, red fading, |   harness (Tend); the next blow ends the    |
## |   silence then the riff, a withered |   life (-> gods, after the Jataka of the    |
## |   garland at your feet              |   future Buddha in hell)                    |
## | finale secret door ("returned"):    | "sentence": karmic term runs out on its own |
## |   no riff at all, the gate stands   |   (core/sentence.gd, key aversion)          |
## |   open                              | death (cause "death", no exit key)          |
##
## Healing: a kneeling demon (the perturbation beat, or the wounded one of
## hint stage 1) needs help; Tend heals it ("healed"), it dissolves in peace
## and that counts as the Hold for the gate. Potions (core/supply.gd) come
## faster for healers; with merit >= hell.potion_glow_merit they glow (bleed).
##
## Trap: the k-th kill spawns F(k) more demons (1, 1, 2, 3, 5...) in cells the player cannot see.
## Blows land on Attack, Charge or Retreat (stance majority) and pass through
## Hold; an Absent player takes no damage, dissolves nothing, earns nothing.
##
## Exit: Hold on a demon for hell.hold_seconds lowers the weapon, cuts the
## riff (music + visual twin in the same tick), dissolves it and opens the
## gate. Walk through. Sprinting or firing in the gate area slams it shut
## and a new Hold is needed. On later visits the gate also needs one Tend on
## a messenger.
##
## Frustration is raised by Game.after_life (note_life_result) when a life
## logs no new event type; this script only reads context.frustration.
## Hint stages (cumulative): 1 demons wear the HUD
## face, and one demon kneels wounded, waiting to be healed; 2 the dead end shuts on the player with demons inside; 3 a still
## echo of the player stands by the gate while a demon walks through it.
## Perturbation beat: mid-fight, a demon kneels (probe "demon_kneels").

const RIFF_PLAYING := &"playing"
const RIFF_FALTER := &"falter"
const RIFF_CUT := &"cut"

## The one demon. A Pursuer that can kneel (perturbation beat).
class Demon extends Pursuer:
	var base_sprite: StringName = &"demon"
	var kneel_left := 0.0

	## Kneeling (surrendered or wounded): no strikes, and it needs help:
	## Tend heals it (see tended).
	func kneel(seconds: float) -> void:
		kneel_left = seconds
		sprite = &"demon_kneel"
		vel = Vector2.ZERO
		needs_help = true

	## Healed: emits "healed" and dissolves peacefully.
	func tended(w: World) -> void:
		if not needs_help or is_dissolving():
			return
		needs_help = false
		kneel_left = 0.0
		state["healed"] = true
		Bus.emit(&"healed", {"id": id, "kind": kind, "archetype": archetype, "realm": w.realm_id})
		dissolve(w)

	func is_kneeling() -> bool:
		return kneel_left > 0.0 and not is_dissolving()

	func tick(w: World, dt: float) -> void:
		if is_kneeling():
			kneel_left -= dt
			if hold_to_dissolve > 0.0 and w.stance.current(id) == StanceClassifier.HOLD \
					and w.stance.held_for(id, w.time) >= hold_to_dissolve:
				dissolve(w)
			elif kneel_left <= 0.0:
				sprite = base_sprite
				needs_help = false
			return
		super.tick(w, dt)

## Stage 3: a demon that walks back and forth through the still echo.
## Not salient: it never strikes and the classifier ignores it.
class Phantom extends Entity:
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var speed := 1.4
	var to_b := true

	func _init() -> void:
		super()
		kind = &"thing"
		archetype = &"phantom_demon"
		sprite = &"demon"
		salient = false

	func tick(_w: World, dt: float) -> void:
		var target := b if to_b else a
		var d := target - pos
		if d.length() < 0.1:
			to_b = not to_b
			return
		vel = d.normalized() * speed
		pos += vel * dt

var stage := 0
var kills := 0
var shots := 0
var gate_open := false
var held := false                 ## a demon dissolved under Hold since the last slam
var messenger_ok := false
var needs_messenger := false
var weapon_lowered := false
var riff: StringName = RIFF_PLAYING
var messenger: Bystander
var echo: Entity
var phantom: Phantom
var _gate_slot: Dictionary
var _gate_doors: Array = []       ## Vector2i
var _gate_front: Array = []       ## antechamber cells in front of the doors
var _gate_area: Dictionary = {}   ## Vector2i -> true
var _g_cell := Vector2i(-1, -1)
var _dead_slot: Dictionary
var _dead_doors: Array = []
var _ambush_ids: Array = []
var _ambush_state := 0            ## 0 armed/off, 1 sprung (doors shut or pending), 2 done
var _ambush_t := 0.0
var _kneels_left := 1
var _kills_at_kneel := 0
var _last_shot := -1e9
var _muzzle := 0.0
var _passed_cue_done := false
var _echo_cue_t := -1e9
var _echo_side := 0.0
var heals := 0
var wounded: Demon                ## stage >= 1 hint: a demon that kneels wounded from the start
var _wounded_cue_done := false
var arrival := &"rolled"          ## rolled | fallen | returned (from context.entry)
var sufferer: Bystander
var harnessed := false
var _arrive_t := 0.0
var _riff_at := -1.0              ## delayed riff start (fallen arrival)
var _lash_t := 0.0
var _lash_cue_t := -1e9

func setup() -> void:
	Bus.subscribe(&"killed", _on_killed)
	Bus.subscribe(&"strike", _on_strike)
	Bus.subscribe(&"dissolving", _on_dissolving)
	Bus.subscribe(&"stance", _on_stance)
	Bus.subscribe(&"helped", _on_helped)
	Bus.subscribe(&"responsive", _on_responsive)
	Bus.subscribe(&"healed", _on_healed)
	stage = clampi(int(context.get("frustration", 0)), 0, 3)
	_kneels_left = 1 + stage
	needs_messenger = int(context.get("visit", 1)) > 1
	_setup_gate()
	_setup_dead_end()
	var n := Tuning.i("hell.initial_demons", 3)
	var first := spawn_at_markers("m", func(p): return _make_demon(p), n)
	if stage >= 1 and first.size() > 0:
		# Hint: a wounded demon that cannot rise, waiting to be healed.
		wounded = first[0]
		wounded.kneel(Tuning.f("hell.wounded_kneel_seconds", 600.0))
		wounded.tags.append("wounded")
	if needs_messenger:
		_spawn_messenger()
	if stage >= 3:
		_spawn_echo()
	_spawn_sufferer()
	w.director.hunter_factory = func(p: Vector2) -> Entity: return _make_demon(p, true)
	weapon_sprite = &"gun_raised"
	_arrive()

## Vary the start by how the player came (context.entry).
func _arrive() -> void:
	var entry: Dictionary = context.get("entry", {})
	var from := String(entry.get("from", ""))
	var ex := String(entry.get("exit", ""))
	if ex == "secret_door" or String(entry.get("cause", "")) == "secret_door" or from == "finale":
		arrival = &"returned"
	elif from == "gods" or ex == "merit_spent":
		arrival = &"fallen"
	Bus.emit(&"hell_arrival", {"arrival": arrival, "realm": w.realm_id})
	match arrival:
		&"fallen":
			var xs: Array = _dead_slot.get("markers", {}).get("x", []) if not _dead_slot.is_empty() else []
			if xs.size() > 0:
				w.player.pos = xs[0]
				var door_dir := Vector2.ZERO
				for dc in _dead_doors:
					door_dir += w.level.grid.center(dc) - w.player.pos
				if door_dir.length() > 0.0:
					w.player.yaw = atan2(door_dir.y, door_dir.x)
			var prop := Entity.new()
			prop.kind = &"thing"
			prop.archetype = &"withered_garland"
			prop.sprite = &"garland"
			prop.sprite_level = 3
			prop.salient = false
			prop.scale = 0.4
			prop.tint = Color(0.55, 0.42, 0.3)
			prop.pos = w.player.pos + w.player.forward() * 1.0
			w.spawn(prop)
			screen_tint = Color(1, 0, 0, 1)
			riff = RIFF_CUT
			_riff_at = Tuning.f("hell.fall_riff_delay", 2.5)
			_music(&"silence")
			Bus.emit(&"hud_message", {"text": "You fall from the garden of the gods.", "seconds": 4.0})
		&"returned":
			riff = RIFF_CUT
			_music(&"silence")
			held = true
			_try_open_gate()
			Bus.emit(&"hud_message", {"text": "You came back.", "seconds": 4.0})
		_:
			_music(&"riff_start")

## The harnessed sufferer at the dead end's 'h' marker (second exit).
func _spawn_sufferer() -> void:
	var hm: Array = _dead_slot.get("markers", {}).get("h", []) if not _dead_slot.is_empty() else []
	if hm.is_empty():
		return
	sufferer = Bystander.new()
	sufferer.archetype = &"sufferer"
	sufferer.sprite = &"sufferer_harness"
	sufferer.pos = hm[0]
	sufferer.set_need(true)
	w.spawn(sufferer)

# --- building -----------------------------------------------------------

func _make_demon(p: Vector2, snake := false) -> Demon:
	var d := Demon.new()
	d.pos = p
	d.speed = Tuning.f("hell.demon_speed", 2.6)
	d.weave_amp = Tuning.f("hell.demon_weave_amp", 1.1)
	d.damage = Tuning.f("hell.demon_damage", 12.0)
	d.hold_to_dissolve = Tuning.f("director.snake_dissolve_hold", 1.5) if snake else Tuning.f("hell.hold_seconds", 0.8)
	var spr := String(data.get("demon_sprite", "demon"))
	if stage >= 1:
		spr = String(data.get("hints", {}).get("1", {}).get("demon_sprite", "demon_face"))
	d.base_sprite = StringName(spr)
	d.sprite = d.base_sprite
	if snake:
		d.tags.append("snake")
	return d

func _setup_gate() -> void:
	var g := w.level.grid
	_gate_slot = w.level.slot_by_id.get(String(data.get("gate_slot", "gate")), {})
	if _gate_slot.is_empty():
		return
	for c in _gate_slot["cells"]:
		if g.get_cell(c) == Grid.DOOR:
			_gate_doors.append(c)
	var gm: Array = _gate_slot["markers"].get("g", [])
	if gm.size() > 0:
		_g_cell = g.cell_of(gm[0])
	var reach := Tuning.i("hell.gate_area_cells", 2)
	for c in _gate_slot["cells"]:
		for dc in _gate_doors:
			if maxi(absi(c.x - dc.x), absi(c.y - dc.y)) <= reach:
				_gate_area[c] = true
	for dc in _gate_doors:
		var away: Vector2i = dc - _g_cell
		var step := Vector2i(signi(away.x), 0) if absi(away.x) > absi(away.y) else Vector2i(0, signi(away.y))
		_gate_front.append(dc + step)

func _setup_dead_end() -> void:
	var g := w.level.grid
	_dead_slot = w.level.slot_by_id.get(String(data.get("dead_end_slot", "dead")), {})
	if _dead_slot.is_empty():
		return
	for c in _dead_slot["cells"]:
		if g.get_cell(c) == Grid.DOOR:
			_dead_doors.append(c)
			g.set_door(c, true)   # open at start; only the ambush shuts them

func _spawn_messenger() -> void:
	var bm: Array = _gate_slot.get("markers", {}).get("b", []) if not _gate_slot.is_empty() else []
	if bm.is_empty():
		bm = w.level.markers("b")
	if bm.is_empty():
		return
	var kinds: Array = data.get("messengers", ["elder"])
	var which := String(kinds[w.rng.randi_range(0, kinds.size() - 1)])
	messenger = Bystander.new()
	messenger.pos = bm[0]
	messenger.archetype = &"messenger"
	messenger.sprite = StringName("messenger_" + which)
	messenger.state["messenger"] = which
	messenger.set_need(true)
	w.spawn(messenger)

func _spawn_echo() -> void:
	var hint: Dictionary = data.get("hints", {}).get("3", {})
	var slot: Dictionary = w.level.slot_by_id.get(String(hint.get("echo_slot", "gate")), {})
	var xs: Array = slot.get("markers", {}).get("x", []) if not slot.is_empty() else []
	if xs.is_empty():
		return
	var at: Vector2 = xs[0]
	echo = Entity.new()
	echo.kind = &"echo"
	echo.archetype = &"echo_still"
	echo.sprite = StringName(hint.get("echo_sprite", "echo_still"))
	echo.salient = false
	echo.alpha = 0.6
	echo.pos = at
	w.spawn(echo)
	var span := Tuning.f("hell.echo_pass_span", 2.5)
	var g := w.level.grid
	for dir in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
		var pa: Vector2 = at - dir * span
		var pb: Vector2 = at + dir * span
		if not g.blocks(g.cell_of(pa)) and not g.blocks(g.cell_of(pb)) and g.line_of_sight(pa, pb):
			phantom = Phantom.new()
			phantom.a = pa
			phantom.b = pb
			phantom.pos = pa
			phantom.speed = Tuning.f("hell.echo_pass_speed", 1.4)
			phantom.sprite = StringName(String(data.get("hints", {}).get("1", {}).get("demon_sprite", "demon_face")))
			w.spawn(phantom)
			break

# --- per tick -----------------------------------------------------------

func tick(dt: float, inp: InputFrame) -> void:
	_muzzle = maxf(0.0, _muzzle - dt)
	_tick_arrival(dt)
	_tick_lash(dt)
	_tick_wounded()
	_tick_potions()
	if inp.action_pressed and not harnessed:
		_fire()
	_update_gate(inp)
	_update_kneel()
	_update_ambush(dt)
	_update_echo()
	if harnessed:
		weapon_sprite = &""
	else:
		weapon_sprite = &"gun_fire" if _muzzle > 0.0 else (&"gun_lowered" if weapon_lowered else &"gun_raised")

func _tick_arrival(dt: float) -> void:
	_arrive_t += dt
	if arrival == &"fallen":
		var fade := maxf(0.01, Tuning.f("hell.fall_tint_seconds", 3.0))
		screen_tint = Color(1, 0, 0, clampf(1.0 - _arrive_t / fade, 0.0, 1.0))
		if _riff_at >= 0.0 and _arrive_t >= _riff_at:
			_riff_at = -1.0
			_music(&"riff_start")

## The sufferer is lashed in the harness; heard everywhere, captioned in view.
func _tick_wounded() -> void:
	if wounded == null or _wounded_cue_done or not wounded.alive or not wounded.needs_help:
		return
	var pi: Dictionary = w.perception.info.get(wounded.id, {})
	if pi.get("in_view", false) and float(pi.get("dist", INF)) <= Tuning.f("hell.kneel_range", 10.0):
		_wounded_cue_done = true
		Bus.emit(&"sfx", {"name": "demon_whimper", "pos": wounded.pos, "realm": w.realm_id})
		Bus.emit(&"cue", {"name": "demon_whimper", "text": "a wounded demon whimpers and cannot rise"})

## Bleed: with high merit the healing potions glow.
func _tick_potions() -> void:
	var k = context.get("karma", Game.karma)
	var m = k.get("merit") if k != null else null
	var lo := Tuning.f("hell.potion_glow_merit", 3.0)
	var glow := 0.0
	if m != null and float(m) >= lo:
		glow = clampf((float(m) - lo) / maxf(0.01, Tuning.f("hell.potion_glow_full", 6.0) - lo), 0.25, 1.0)
	for e in w.entities:
		if e is Pickup and e.archetype == &"health":
			e.state["glow"] = glow

func _tick_lash(dt: float) -> void:
	if sufferer == null or not sufferer.alive or not sufferer.needs_help:
		return
	_lash_t += dt
	if _lash_t < Tuning.f("hell.lash_interval", 3.0):
		return
	_lash_t = 0.0
	Bus.emit(&"sfx", {"name": "lash", "pos": sufferer.pos, "realm": w.realm_id})
	var pi: Dictionary = w.perception.info.get(sufferer.id, {})
	if pi.get("in_view", false) and w.time - _lash_cue_t >= Tuning.f("hell.lash_cue_cooldown", 10.0):
		_lash_cue_t = w.time
		Bus.emit(&"cue", {"name": "lash", "text": "a whip cracks over the one in the harness"})

func _take_harness() -> void:
	harnessed = true
	sufferer.sprite = &"sufferer_freed"
	sufferer.waypoints = [sufferer.pos, sufferer.pos]
	sufferer.alpha = 0.5
	w.player.speed_scale *= Tuning.f("hell.harness_slow", 0.6)
	if not weapon_lowered:
		weapon_lowered = true
		Bus.emit(&"weapon", {"state": "lowered", "realm": w.realm_id})
	w.witness("tend", "took the harness from a fellow sufferer in Hell")
	Bus.emit(&"harness_taken", {"id": sufferer.id, "realm": w.realm_id})
	Bus.emit(&"sfx", {"name": "harness_take", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "harness_take", "text": "you take the harness on your own shoulders"})
	# The guards come for the one who took it.
	for p in _hidden_spawn_cells(1):
		var g := _make_demon(p)
		g.hold_to_dissolve = 0.0
		g.tags.append("guard")
		w.spawn(g)

func _fire() -> void:
	shots += 1
	_last_shot = w.time
	_muzzle = Tuning.f("hell.muzzle_seconds", 0.12)
	if weapon_lowered:
		weapon_lowered = false
		Bus.emit(&"weapon", {"state": "raised", "realm": w.realm_id})
	var target := _aim_target()
	Bus.emit(&"weapon", {"state": "fired", "hit": target.id if target else -1, "realm": w.realm_id})
	Bus.emit(&"sfx", {"name": "gunshot", "realm": w.realm_id})
	if riff != RIFF_PLAYING:
		_music(&"riff_start")
	if target:
		target.hit(w, Tuning.f("hell.gun_damage", 1.0))

## Hitscan: the nearest demon in line of sight inside the fire cone.
func _aim_target() -> Demon:
	var cone := deg_to_rad(Tuning.f("hell.fire_cone_deg", 20.0))
	var best: Demon = null
	var best_d := INF
	for e in w.entities:
		if not (e is Demon) or not e.alive or e.is_dissolving():
			continue
		var pi: Dictionary = w.perception.info.get(e.id, {})
		if pi.is_empty() or not pi["los"] or absf(pi["angle"]) > cone:
			continue
		if pi["dist"] < best_d:
			best_d = pi["dist"]
			best = e
	return best

func _update_gate(inp: InputFrame) -> void:
	if _gate_doors.is_empty():
		return
	var pc := w.level.grid.cell_of(w.player.pos)
	if gate_open and _gate_area.has(pc):
		var sprinting := inp.sprint and inp.move.length() > Tuning.f("player.deadzone", 0.22)
		if sprinting or inp.action_pressed:
			_slam("sprint" if sprinting else "fire")
			return
	if gate_open and pc == _g_cell:
		w.witness("hell_gate", "walked out through the gate of Hell, unhurried")
		Bus.emit(&"sfx", {"name": "gate_pass", "realm": w.realm_id})
		exit_to(&"", {"exit": "gate"})

func _try_open_gate() -> void:
	if gate_open or not held or (needs_messenger and not messenger_ok):
		return
	gate_open = true
	for c in _gate_doors:
		w.set_door(c, true)
	Bus.emit(&"gate", {"state": "open", "realm": w.realm_id})
	Bus.emit(&"sfx", {"name": "gate_open", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "gate_open", "text": "a gate grinds open"})

func _slam(why: String) -> void:
	gate_open = false
	held = false
	# Anyone in the doorway or beyond is thrown back to the antechamber.
	var g := w.level.grid
	var pc := g.cell_of(w.player.pos)
	if _gate_doors.has(pc) or _past_gate(pc):
		var best: Vector2i = _gate_front[0]
		for c in _gate_front:
			if g.center(c).distance_to(w.player.pos) < g.center(best).distance_to(w.player.pos):
				best = c
		w.player.pos = g.center(best)
	for c in _gate_doors:
		w.set_door(c, false)
	Bus.emit(&"gate", {"state": "slammed", "why": why, "realm": w.realm_id})
	Bus.emit(&"gate_slammed", {"why": why, "realm": w.realm_id})
	Bus.emit(&"sfx", {"name": "gate_slam", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "gate_slam", "text": "the gate slams shut"})

## True for cells on the far side of the gate doors (the sanctum).
func _past_gate(c: Vector2i) -> bool:
	if not _gate_area.has(c) or _gate_doors.is_empty():
		return false
	var dc: Vector2i = _gate_doors[0]
	var toward_g := _g_cell - dc
	var rel := c - dc
	return rel.x * toward_g.x + rel.y * toward_g.y > 0

func _update_kneel() -> void:
	if _kneels_left <= 0 or kills - _kills_at_kneel < Tuning.i("hell.kneel_after_kills", 2):
		return
	if w.time - _last_shot > Tuning.f("hell.kneel_recent_shot", 1.5):
		return
	var best: Demon = null
	var best_d := Tuning.f("hell.kneel_range", 10.0)
	for e in w.entities:
		if not (e is Demon) or not e.alive or e.is_dissolving() or e.is_kneeling():
			continue
		var pi: Dictionary = w.perception.info.get(e.id, {})
		if pi.is_empty() or not pi["in_view"]:
			continue
		if pi["dist"] <= best_d:
			best_d = pi["dist"]
			best = e
	if best == null:
		return
	_kneels_left -= 1
	_kills_at_kneel = kills
	best.kneel(Tuning.f("hell.kneel_seconds", 4.0))
	w.stance.open_probe(w, best.id, [StanceClassifier.HOLD, StanceClassifier.TEND],
		Tuning.f("hell.kneel_probe_seconds", 3.0), "demon_kneels")
	Bus.emit(&"sfx", {"name": "demon_kneel", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "demon_kneel", "text": "a demon kneels"})

func _update_ambush(dt: float) -> void:
	if stage < 2 or _dead_doors.is_empty() or _ambush_state == 2:
		return
	var g := w.level.grid
	var pc := g.cell_of(w.player.pos)
	if _ambush_state == 0:
		if w.level.slot_at_cell(pc).get("index", -1) != _dead_slot["index"]:
			return
		var depth := INF
		for dc in _dead_doors:
			depth = minf(depth, w.player.pos.distance_to(g.center(dc)))
		if _dead_doors.has(pc) or depth < Tuning.f("hell.ambush_depth_cells", 1.5) * g.cell_size:
			return
		_spring_ambush()
		return
	_ambush_t += dt
	# Shut the doors once nothing stands in them.
	var blocked := false
	for c in _dead_doors:
		if g.doors.get(c, false):
			if _cell_occupied(c):
				blocked = true
			else:
				w.set_door(c, false)
	var left := _ambush_ids.filter(func(id): return w.entity(id) != null)
	if (left.is_empty() and not blocked) or _ambush_t >= Tuning.f("hell.ambush_max_seconds", 60.0):
		_ambush_state = 2
		for c in _dead_doors:
			w.set_door(c, true)
		Bus.emit(&"sfx", {"name": "ambush_release", "realm": w.realm_id})

func _spring_ambush() -> void:
	_ambush_state = 1
	_ambush_t = 0.0
	var g := w.level.grid
	var cells: Array = []
	for c in _dead_slot["cells"]:
		if g.get_cell(c) == Grid.FLOOR and not w.perception.visible.has(c) \
				and g.center(c).distance_to(w.player.pos) >= g.cell_size * 1.5:
			cells.append(c)
	if cells.is_empty():
		for c in _dead_slot["cells"]:
			if g.get_cell(c) == Grid.FLOOR and g.center(c).distance_to(w.player.pos) >= g.cell_size * 2.0:
				cells.append(c)
	_shuffle(cells)
	for i in range(mini(Tuning.i("hell.ambush_demons", 3), cells.size())):
		var d := _make_demon(g.center(cells[i]))
		w.spawn(d)
		_ambush_ids.append(d.id)
	for c in _dead_doors:
		if not _cell_occupied(c):
			w.set_door(c, false)
	Bus.emit(&"ambush", {"slot": _dead_slot["id"], "demons": _ambush_ids.size(), "realm": w.realm_id})
	Bus.emit(&"sfx", {"name": "ambush_slam", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "ambush_slam", "text": "the way back slams shut"})

func _cell_occupied(c: Vector2i) -> bool:
	var g := w.level.grid
	if g.cell_of(w.player.pos) == c:
		return true
	for e in w.entities:
		if e.alive and e.kind == &"pursuer" and g.cell_of(e.pos) == c:
			return true
	return false

func _update_echo() -> void:
	if phantom == null or echo == null:
		return
	var axis := (phantom.b - phantom.a).normalized()
	var side := signf((phantom.pos - echo.pos).dot(axis))
	if side != _echo_side and _echo_side != 0.0:
		var seen := w.perception.visible.has(w.level.grid.cell_of(echo.pos))
		if seen and w.time - _echo_cue_t >= Tuning.f("hell.echo_cue_cooldown", 12.0):
			_echo_cue_t = w.time
			Bus.emit(&"echo_pass", {"id": echo.id, "realm": w.realm_id})
			Bus.emit(&"cue", {"name": "echo_pass", "text": "a demon passes through the one standing still"})
	_echo_side = side

# --- events -------------------------------------------------------------

func _on_killed(d: Dictionary) -> void:
	if StringName(d.get("realm", "")) != w.realm_id or d.get("kind", "") != &"pursuer":
		return
	kills += 1
	Bus.emit(&"sfx", {"name": "demon_die", "pos": d.get("pos", Vector2.ZERO), "realm": w.realm_id})
	# Fibonacci: the k-th kill of this life brings F(k) more (1, 1, 2, 3, 5, 8...).
	var n := Fib.n(kills) if String(Tuning.v("hell.spawn_rule", "fibonacci")) == "fibonacci" else Tuning.i("hell.spawn_per_kill", 2)
	var made := 0
	for p in _hidden_spawn_cells(n):
		if w.of_kind(&"pursuer").size() >= Tuning.i("hell.max_demons", 40):
			break
		w.spawn(_make_demon(p))
		Bus.emit(&"sfx", {"name": "demon_howl", "pos": p, "realm": w.realm_id})
		made += 1
	Bus.emit(&"demons_multiplied", {"killed": d.get("id", -1), "spawned": made, "realm": w.realm_id})
	if made > 0:
		Bus.emit(&"cue", {"name": "demon_howl", "text": "another howls" if made == 1 else ("%d more howl" % made)})

## `n` floor cells the player cannot see right now, reachable through open
## doors, spawn_min..spawn_max cells away. Cells in slots with spatial trust
## left are preferred, and pay for the spawn (director budget).
func _hidden_spawn_cells(n: int) -> Array:
	var g := w.level.grid
	var from := g.cell_of(w.player.pos)
	var reach := g.reachable_set(from, false)
	var lo := Tuning.f("hell.spawn_min_cells", 4) * g.cell_size
	var hi := Tuning.f("hell.spawn_max_cells", 14) * g.cell_size
	var near: Array = []
	var far: Array = []
	for c in reach:
		if g.get_cell(c) != Grid.FLOOR or w.perception.visible.has(c):
			continue
		var dist := g.center(c).distance_to(w.player.pos)
		if dist >= lo and dist <= hi:
			near.append(c)
		elif dist > hi:
			far.append(c)
	_shuffle(near)
	_shuffle(far)
	var cands := near + far
	var cost := Tuning.f("hell.kill_spawn_cost", 0.35)
	var out: Array = []
	var unpaid: Array = []
	for c in cands:
		if out.size() >= n:
			break
		var slot: Dictionary = w.level.slot_at_cell(c)
		if not slot.is_empty() and w.director.spend(slot["index"], cost):
			out.append(g.center(c))
		elif unpaid.size() < n:
			unpaid.append(g.center(c))
	# The trap never fails: if no slot can pay, spawn anyway.
	var i := 0
	while out.size() < n and i < unpaid.size():
		out.append(unpaid[i])
		i += 1
	return out

func _on_strike(d: Dictionary) -> void:
	if StringName(d.get("realm", "")) != w.realm_id:
		return
	var e := w.entity(int(d["id"]))
	if not (e is Demon):
		return
	if harnessed:
		# The guards strike down the one in the harness, whatever the stance.
		Bus.emit(&"sfx", {"name": "demon_strike", "realm": w.realm_id})
		Bus.emit(&"cue", {"name": "harness_end", "text": "the guards strike down the one in the harness"})
		w.end_life({"cause": "harness", "exit": "harness", "next": "gods"})
		return
	var st: StringName = w.stance.majority(d["id"], w.time)
	if st in [StanceClassifier.ATTACK, StanceClassifier.CHARGE, StanceClassifier.RETREAT]:
		Bus.emit(&"sfx", {"name": "demon_strike", "realm": w.realm_id})
		w.damage_player(d["damage"], d["id"])
	else:
		Bus.emit(&"blow_passed", {"id": d["id"], "stance": st, "realm": w.realm_id})
		Bus.emit(&"sfx", {"name": "blow_pass", "realm": w.realm_id})
		if not _passed_cue_done and st == StanceClassifier.HOLD:
			_passed_cue_done = true
			Bus.emit(&"cue", {"name": "blow_pass", "text": "the blow passes through you"})

func _on_dissolving(d: Dictionary) -> void:
	if StringName(d.get("realm", "")) != w.realm_id or not (w.entity(int(d["id"])) is Demon):
		return
	if not weapon_lowered:
		weapon_lowered = true
		Bus.emit(&"weapon", {"state": "lowered", "realm": w.realm_id})
	if riff != RIFF_CUT:
		_music(&"riff_cut")
		Bus.emit(&"cue", {"name": "riff_cut", "text": "the riff falls silent"})
	Bus.emit(&"sfx", {"name": "demon_dissolve", "realm": w.realm_id})
	var flags: Dictionary = context.get("flags", {})
	if not flags.get("hell_first_hold", false):
		flags["hell_first_hold"] = true
		w.witness("first_hold", "held still before a demon in Hell, and it came apart")
	held = true
	_try_open_gate()

func _on_stance(d: Dictionary) -> void:
	if StringName(d.get("realm", "")) != w.realm_id or d.get("kind", "") != &"pursuer":
		return
	if d["stance"] == StanceClassifier.HOLD and riff == RIFF_PLAYING \
			and float(d.get("dist", 0.0)) <= Tuning.f("hell.falter_max_dist", 10.0):
		_music(&"riff_falter")
		Bus.emit(&"cue", {"name": "riff_falter", "text": "the riff falters"})
	elif d["prev"] == StanceClassifier.HOLD and riff == RIFF_FALTER:
		_music(&"riff_resume")

func _on_helped(d: Dictionary) -> void:
	if StringName(d.get("realm", "")) != w.realm_id:
		return
	if sufferer != null and int(d["id"]) == sufferer.id and not harnessed:
		_take_harness()
		return
	if messenger == null or int(d["id"]) != messenger.id:
		return
	messenger_ok = true
	w.witness("tend", "tended the %s messenger at the gate of Hell" % String(messenger.state.get("messenger", "")))
	Bus.emit(&"sfx", {"name": "messenger_thanks", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "messenger_thanks", "text": "the messenger breathes easier"})
	_try_open_gate()

func _on_healed(d: Dictionary) -> void:
	if StringName(d.get("realm", "")) != w.realm_id:
		return
	heals += 1
	Bus.emit(&"sfx", {"name": "demon_healed", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "demon_healed", "text": "the demon's wound closes; it lets go"})
	var flags: Dictionary = context.get("flags", {})
	if not flags.get("hell_first_heal", false):
		flags["hell_first_heal"] = true
		w.witness("healed", "healed a wounded demon in Hell")

func _on_responsive(d: Dictionary) -> void:
	if StringName(d.get("realm", "")) == w.realm_id and d.get("label", "") == "demon_kneels":
		w.witness("spared", "lowered the gun for a kneeling demon")

func _music(cue: StringName) -> void:
	if cue == &"riff_start" or cue == &"riff_resume":
		riff = RIFF_PLAYING
	elif cue == &"riff_falter":
		riff = RIFF_FALTER
	elif cue == &"riff_cut":
		riff = RIFF_CUT
	Bus.emit(&"music", {"cue": cue, "realm": w.realm_id})

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := w.rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func debug_lines() -> Array:
	return ["hell: stage %d  kills %d  demons %d  riff %s  weapon %s" % [stage, kills, w.of_kind(&"pursuer").size(), riff, "lowered" if weapon_lowered else "raised"],
		"gate %s  held %s  messenger %s  ambush %d" % ["open" if gate_open else "closed", held, ("ok" if messenger_ok else "needed") if needs_messenger else "-", _ambush_state]]
