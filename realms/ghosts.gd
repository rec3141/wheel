extends Realm
## Hungry ghosts (preta).
##
## | Entries (context.entry)  | Setup                                               |
## | ------------------------ | --------------------------------------------------- |
## | any                      | start hp ghosts.start_hp_frac, lures by temptation  |
## | cause "expired"          | the last term was served: less hunger (entry_hp_frac_expired) |
## | from "gods"              | fell from plenty: one more pickup spot, more hunger |
##
## | Exits (end-info "exit")  | How                                                 |
## | ------------------------ | --------------------------------------------------- |
## | "release" (cause exit)   | Hold a drifting lure ghosts.exit_hold s without Pursue; side passage opens; walk through |
## | "generosity" (cause exit)| Tend the hungry ghost, or give it a pickup you carried (interact on a pickup picks it up); side passage opens; walk through |
## | "sentence" (expired)     | core/sentence.gd: the craving term runs out          |
## | "death"                  | none here (no damage), only if another rule kills    |
##
## Three lures, drawn per spot by adaptive temptation (a weighted draw by
## per-tag dwell/pursue score with some exploration):
##  - a figure in the wall: sharpens with greedy gaze into plain wall
##  - a health pickup: heals less each time and shaves max health
##  - an inviting archway: recedes; in the corridor, pursuing it stretches
##    the corridor (segments appended at the far end, up to a cap)
## No timer, no damage. The whispers soften when the way opens, and the
## corridor stops stretching.
## Content toggle accessibility.figure_lures=false swaps figures for "glint".

var lures: Dictionary = {}          ## archetype -> spec (data "lures")
var spots: Array = []               ## [{pos, slot}] lure spots ('l')
var opened := false
var stretch_cols := 0
var _stretch_acc := 0.0
var _corridor: Dictionary = {}
var _archway: GhostLure = null
var _pending: Array = []            ## [{at: time, spot}] respawns
var _taken := 0                     ## pickups eaten this life
var ghost: Bystander = null         ## the hungry ghost who can be given to
var carrying := false               ## holding a pickup to give away
var exit_kind := ""                 ## "release" | "generosity"

func setup() -> void:
	lures = data.get("lures", {})
	var entry: Dictionary = context.get("entry", {})
	var frac := Tuning.f("ghosts.start_hp_frac", 0.55)
	if String(entry.get("cause", "")) == "expired":
		frac = Tuning.f("ghosts.entry_hp_frac_expired", 0.8)
	elif String(entry.get("from", "")) == "gods":
		frac = Tuning.f("ghosts.entry_hp_frac_fallen", 0.35)
	w.player.hp = w.player.max_hp * frac
	var hm := w.level.markers("h")
	if hm.size() > 0:
		ghost = Bystander.new()
		ghost.archetype = &"preta"
		ghost.sprite = &"hungry_ghost"
		ghost.pos = hm[0]
		ghost.set_need(true)
		w.spawn(ghost)
	Bus.subscribe(&"helped", _on_helped)
	var st: Dictionary = data.get("stretch", {})
	_corridor = w.level.slot_by_id.get(String(st.get("slot", "corridor")), {})
	for s in w.level.slots:
		for p in s["markers"].get("l", []):
			spots.append({"pos": p, "slot": s["index"]})
	for sp in spots:
		_spawn_lure(sp, draw_archetype(w.rng))
	if String(entry.get("from", "")) == "gods" and spots.size() > 0:
		_spawn_lure(spots[0], "pickup")
	var am := w.level.markers("A")
	if am.size() > 0:
		_archway = _make("archway", {"pos": am[0], "slot": _corridor.get("index", -1)}, true)
		_archway.recede_speed = 0.0
		_archway.pos = _corridor_end()
		w.spawn(_archway)
	var cells := []
	for p in w.level.markers("w"):
		cells.append(p)
	Bus.emit(&"whispers", {"level": 1.0, "positions": cells, "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "ghost_whispers", "text": "whispers from the walls"})
	Bus.subscribe(&"chunk_swapped", _on_swap)

# --- adaptive temptation -------------------------------------------------

## The three archetypes in play (figure swapped by the content toggle).
func archetypes() -> Array:
	var figures := bool(Tuning.v("accessibility.figure_lures", true))
	var replaced := {}
	for k in lures:
		if lures[k].has("replaces"):
			replaced[String(lures[k]["replaces"])] = true
	var out := []
	for k in lures:
		var is_swap: bool = lures[k].has("replaces")
		if figures and not is_swap:
			out.append(k)
		elif not figures and (is_swap or not replaced.has(k)):
			out.append(k)
	out.sort()
	return out

static func scores() -> Dictionary:
	if not Game.flags.has("temptation"):
		Game.flags["temptation"] = {}
	return Game.flags["temptation"]

func _tags(arch: String) -> Array:
	var spec: Dictionary = lures.get(arch, {})
	return spec.get("tags", [arch])

func weight(arch: String) -> float:
	var sc := scores()
	var wgt := Tuning.f("ghosts.base_weight", 1.0)
	for t in _tags(arch):
		wgt += float(sc.get(t, 0.0))
	var fav: String = Game.signatures.behaviour("favourite_lure").get("archetype", "")
	if fav == arch or String(lures.get(arch, {}).get("replaces", "")) == fav:
		wgt += Tuning.f("ghosts.favourite_bonus", 1.0)
	return wgt

## Weighted draw by tag score; director.temptation_explore of draws uniform.
func draw_archetype(rng: RandomNumberGenerator) -> String:
	var arch := archetypes()
	if arch.is_empty():
		return "figure"
	if rng.randf() < Tuning.f("director.temptation_explore", 0.2):
		return arch[rng.randi_range(0, arch.size() - 1)]
	var total := 0.0
	for a in arch:
		total += weight(a)
	var r := rng.randf() * total
	for a in arch:
		r -= weight(a)
		if r <= 0.0:
			return a
	return arch[arch.size() - 1]

func _feed(arch: String, amount: float) -> void:
	var sc := scores()
	for t in _tags(arch):
		sc[t] = minf(Tuning.f("ghosts.score_cap", 20.0), float(sc.get(t, 0.0)) + amount)

## Greedy attention to an archetype makes it sharpen faster.
func greed(arch: String) -> float:
	var s := 0.0
	for t in _tags(arch):
		s += float(scores().get(t, 0.0))
	return 1.0 + Tuning.f("ghosts.greed_rate", 0.1) * minf(s, Tuning.f("ghosts.greed_cap", 10.0))

# --- spawning ------------------------------------------------------------

func _make(arch: String, spot: Dictionary, corridor := false) -> GhostLure:
	var spec: Dictionary = lures.get(arch, {})
	var e := GhostLure.new()
	e.realm = self
	e.archetype = StringName(arch)
	e.sprite = StringName(spec.get("sprite", "lure"))
	e.spec = spec
	e.spot = spot
	e.tags = _tags(arch).duplicate()
	e.in_corridor = corridor
	e.pos = spot["pos"]
	e.drift_amp = Tuning.f("ghosts.drift_amp", 0.35)
	e.recede_speed = Tuning.f("ghosts.recede_speed", 2.5) if spec.get("recedes", false) else 0.0
	if spec.get("pickup", false):
		e.kind = &"lure"
		e.drift_amp = Tuning.f("ghosts.pickup_drift", 0.12)
		e.scale = 0.5
	if spec.get("wall", false):
		e.pos = _against_wall(spot["pos"])
		e.drift_amp = Tuning.f("ghosts.figure_drift", 0.2)
	return e

func _spawn_lure(spot: Dictionary, arch: String) -> GhostLure:
	var e := _make(arch, spot)
	w.spawn(e)
	return e

## Push a spot toward its nearest wall face so a figure reads as in the wall.
func _against_wall(p: Vector2) -> Vector2:
	var g := w.level.grid
	var c := g.cell_of(p)
	for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		if g.blocks(c + d):
			return g.center(c) + Vector2(d) * (g.cell_size * 0.5 - Tuning.f("ghosts.wall_inset", 0.45))
	return p

func _on_swap(d: Dictionary) -> void:
	for e in w.entities:
		if e is GhostLure and e.alive and int(e.spot.get("slot", -1)) == int(d["index"]):
			e.kill()
	spots = spots.filter(func(sp): return int(sp["slot"]) != int(d["index"]))
	var s: Dictionary = w.level.slots[d["index"]]
	for p in s["markers"].get("l", []):
		var sp := {"pos": p, "slot": s["index"]}
		spots.append(sp)
		_spawn_lure(sp, draw_archetype(w.rng))

# --- the stretching corridor ---------------------------------------------

func _stretch_rows() -> Array:
	return data.get("stretch", {}).get("rows", [3, 4])

func _col_x(k: int) -> int:
	return int(_corridor["at"].x) * w.level.chunk_n + int(data.get("stretch", {}).get("first_col", 6)) + k

## World position of the corridor's far end (where the archway stands).
func _corridor_end() -> Vector2:
	var g := w.level.grid
	var rows := _stretch_rows()
	var y0 := int(_corridor["at"].y) * w.level.chunk_n
	var x := _col_x(stretch_cols - 1)
	var a := g.center(Vector2i(x, y0 + int(rows[0])))
	var b := g.center(Vector2i(x, y0 + int(rows[rows.size() - 1])))
	return (a + b) * 0.5

func stretch_cap() -> int:
	var room := w.level.grid.width - 1 - _col_x(0)
	return mini(Tuning.i("ghosts.stretch_cap", 9), room)

## Append one segment at the far end. Only ever opens wall inside the
## corridor's reserved slots (never swapped by the Pig), so reachability can
## only grow.
func stretch() -> bool:
	if opened or _corridor.is_empty() or stretch_cols >= stretch_cap():
		return false
	var g := w.level.grid
	var y0 := int(_corridor["at"].y) * w.level.chunk_n
	var x := _col_x(stretch_cols)
	var touched := {}
	for r in _stretch_rows():
		var c := Vector2i(x, y0 + int(r))
		g.set_cell(c, Grid.FLOOR)
		touched[g.slot_of[c.y * g.width + c.x]] = true
		var left := c + Vector2i(-1, 0)
		touched[g.slot_of[left.y * g.width + left.x]] = true
	stretch_cols += 1
	if _archway and _archway.alive:
		_archway.anchor = _corridor_end()
	Bus.emit(&"level_changed", {"slots": touched.keys(), "realm": w.realm_id})
	Bus.emit(&"corridor_stretched", {"segments": stretch_cols, "cap": stretch_cap(), "realm": w.realm_id})
	return true

# --- tick ----------------------------------------------------------------

func tick(dt: float, inp: InputFrame) -> void:
	var pursuing_arch := false
	if inp.interact_pressed and not carrying:
		_try_pick_up()
	for e in w.entities:
		if not (e is GhostLure) or not e.alive or e.spent:
			continue
		var st: StringName = w.stance.current(e.id)
		var pi: Dictionary = w.perception.info.get(e.id, {})
		if pi.get("in_gaze", false):
			_feed(String(e.archetype), dt * Tuning.f("ghosts.dwell_score", 0.05))
		if st == StanceClassifier.PURSUE:
			_feed(String(e.archetype), dt * Tuning.f("ghosts.pursue_score", 0.15))
			# stretch only while actually closing on it this tick
			var to_e: Vector2 = (e.pos - w.player.pos).normalized()
			if e == _archway and w.player.vel.dot(to_e) > Tuning.f("stance.pursue_speed", 1.0):
				pursuing_arch = true
		if e.spec.get("pickup", false) and w.player.pos.distance_to(e.pos) <= Tuning.f("ghosts.pickup_radius", 0.9):
			eat(e)
		elif e == _archway and w.player.pos.distance_to(e.pos) <= Tuning.f("ghosts.archway_close", 1.4):
			e.spend(w)   # reached: it was only wall
		if not opened and st == StanceClassifier.HOLD and w.stance.held_for(e.id, w.time) >= Tuning.f("ghosts.exit_hold", 4.0) - 1e-6:
			open_passage(e)
	if pursuing_arch and not opened:
		_stretch_acc += dt
		if _stretch_acc >= Tuning.f("ghosts.segment_seconds", 0.4):
			_stretch_acc = 0.0
			stretch()
	_respawns()
	if opened:
		for g in w.level.markers("g"):
			if w.player.pos.distance_to(g) < Tuning.f("ghosts.gate_radius", 1.0):
				exit_to(&"", {"exit": exit_kind})

func _respawns() -> void:
	for e in w.entities:
		if e is GhostLure and e.alive and e.spent and not e.queued:
			e.queued = true
			_pending.append({"at": w.time + Tuning.f("ghosts.respawn_seconds", 12.0), "spot": e.spot, "id": e.id, "corridor": e == _archway})
	for p in _pending.duplicate():
		if w.time < p["at"]:
			continue
		_pending.erase(p)
		var old: Entity = w.entity(p["id"])
		if old:
			old.kill()
		if p["corridor"]:
			_archway = _make("archway", p["spot"], true)
			_archway.recede_speed = 0.0
			_archway.pos = _corridor_end()
			w.spawn(_archway)
		elif spots.has(p["spot"]):
			_spawn_lure(p["spot"], draw_archetype(w.rng))

## A pickup: heals less every time and shaves max health.
func eat(e: GhostLure) -> void:
	var n := int(Game.flags.get("ghost_pickups", 0))
	var heal := Tuning.f("ghosts.pickup_heal", 30.0) * pow(Tuning.f("ghosts.pickup_decay", 0.6), n)
	var p := w.player
	p.max_hp = maxf(Tuning.f("ghosts.min_max_hp", 10.0), p.max_hp * (1.0 - Tuning.f("ghosts.pickup_max_cut", 0.1)))
	p.hp = minf(p.max_hp, p.hp + heal)
	Game.flags["ghost_pickups"] = n + 1
	_taken += 1
	_feed(String(e.archetype), Tuning.f("ghosts.eat_score", 1.0))
	Bus.emit(&"ghost_pickup", {"id": e.id, "heal": heal, "max_hp": p.max_hp, "hp": p.hp, "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "ghost_eat", "text": "it tastes of ash"})
	e.spend(w)

## Interact on a pickup in reach picks it up (to give away) instead of eating.
func _try_pick_up() -> void:
	var reach := Tuning.f("perception.interact_range", 2.4)
	for e in w.entities:
		if e is GhostLure and e.alive and not e.spent and e.spec.get("pickup", false):
			var pi: Dictionary = w.perception.info.get(e.id, {})
			if pi.get("in_view", false) and float(pi.get("dist", INF)) <= reach:
				carrying = true
				e.spend(w)
				Bus.emit(&"ghost_carry", {"id": e.id, "realm": w.realm_id})
				Bus.emit(&"cue", {"name": "ghost_carry", "text": "you hold it without eating"})
				return

func _on_helped(d: Dictionary) -> void:
	if ghost == null or int(d.get("id", -1)) != ghost.id:
		return
	var gave := carrying
	carrying = false
	ghost.tint = Color(1.0, 0.95, 0.8)
	Bus.emit(&"ghost_given", {"id": ghost.id, "food": gave, "realm": w.realm_id})
	w.witness("give", "gave food to a hungry ghost" if gave else "tended a hungry ghost", {"food": gave})
	open_passage(ghost, "generosity")

func open_passage(by: Entity = null, how := "release") -> void:
	if opened:
		return
	opened = true
	exit_kind = how
	var g := w.level.grid
	var side_cells := []
	for c in g.doors.keys():
		if not g.doors[c] and g.slot_of[c.y * g.width + c.x] == int(_corridor.get("index", -2)):
			side_cells.append(c)
	for c in side_cells:
		w.set_door(c, true)
	Bus.emit(&"whispers", {"level": Tuning.f("ghosts.whisper_soft", 0.25), "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "whispers_soften", "text": "the whispers soften"})
	Bus.emit(&"side_passage_opened", {"by": by.id if by else -1, "archetype": by.archetype if by else &"", "how": how, "realm": w.realm_id})
	if how == "release":
		w.witness("first", "let a hunger pass without reaching for it", {"archetype": String(by.archetype) if by else ""})

func debug_lines() -> Array:
	var parts := []
	for a in archetypes():
		parts.append("%s %.1f" % [a, weight(a)])
	return ["ghosts: open %s (%s) carrying %s  stretch %d/%d  eaten %d  max hp %.0f" % [opened, exit_kind, carrying, stretch_cols, stretch_cap(), _taken, w.player.max_hp],
		"temptation: " + "  ".join(parts)]


## A lure that sharpens with greedy attention: Pursue sharpens fastest,
## plain gaze slower, Hold barely at all. The last level is plain wall:
## then it is spent (not salient) until the realm respawns its spot.
class GhostLure extends Lure:
	var realm
	var spec: Dictionary = {}
	var spot: Dictionary = {}
	var in_corridor := false
	var hunger := 0.0
	var spent := false
	var queued := false

	func tick(w: World, dt: float) -> void:
		if spent:
			return
		super.tick(w, dt)
		var pi: Dictionary = w.perception.info.get(id, {})
		var st: StringName = w.stance.current(id)
		var rate := 0.0
		if st == StanceClassifier.PURSUE:
			rate = Tuning.f("ghosts.sharpen_pursue", 0.8)
		elif pi.get("in_gaze", false):
			rate = Tuning.f("ghosts.sharpen_hold", 0.05) if st == StanceClassifier.HOLD else Tuning.f("ghosts.sharpen_gaze", 0.35)
		if spec.get("sharpens", false):
			hunger += dt * rate * realm.greed(String(archetype))
			sprite_level = clampi(int(hunger), 0, 3)
			if sprite_level >= 3:
				spend(w)
		else:
			sprite_level = 0

	func spend(w: World) -> void:
		if spent:
			return
		spent = true
		sprite_level = 3
		salient = false
		lures = false
		Bus.emit(&"lure_spent", {"id": id, "archetype": archetype, "realm": w.realm_id})
		if spec.get("pickup", false):
			hidden = true
