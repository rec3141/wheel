extends Realm
## Asuras. One arena landmark between two corridors.
##
## | Entries (context.entry)  | Setup                                                |
## | ------------------------ | ---------------------------------------------------- |
## | any                      | the skirmish starts when you enter the arena or see a soldier |
## | from "hell"              | still at war: the skirmish is already on when you arrive |
## | from "gods"              | fallen from the top: start at rank asuras.entry_rank_fallen |
##
## | Exits (end-info "exit")  | How                                                  |
## | ------------------------ | ---------------------------------------------------- |
## | "door" (cause exit)      | bystander alive and no Attack for asuras.calm_seconds after the surrender; walk through |
## | "sentence" (expired)     | core/sentence.gd: the comparison term runs out        |
## | "death"                  | soldiers' blows land on Attack/Charge/Retreat         |
##
##  - A rival (built on Pursuer, with a gun) shadows the player, always one
##    kill ahead, and fires the player's own panic-spray signature
##    (exaggerated) whenever they score; idle bursts use their fire cadence.
##  - The HUD ranks the player's own past lives by kill count.
## Trap: one skirmish, three soldiers and a protected bystander. When one
## soldier is left it surrenders (audio drop, lowered posture, retreat).
## Killing it raises rank and spawns another wave. Refusing to fight at all
## lets the bystander die.
## Bonds (five pips, feedback only): Pursue on a fleeing soldier or Attack on
## a surrendered one adds a pip; protecting the bystander (Tend) removes one.
## Exit: bystander alive and no Attack for asuras.calm_seconds after the
## surrender. The door opens; walk through.

var bystander: Bystander
var rival: Rival
var wave := 0
var rank := 1
var kills := 0
var pips := 0
var surrendered: Soldier = null
var calm := 0.0
var door_open := false
var active := false
var board: Array = []            ## past lives: [{label, kills}]
var _muzzle := 0.0

func setup() -> void:
	weapon_sprite = &"asura_gun"
	var bm := w.level.markers("b")
	if bm.size() > 0:
		bystander = Bystander.new()
		bystander.archetype = &"protected"
		bystander.sprite = &"asura_protected"
		bystander.pos = bm[0]
		bystander.hp = Tuning.f("asuras.bystander_hp", 100.0)
		w.spawn(bystander)
	var rm := w.level.markers("r")
	if rm.size() > 0:
		rival = Rival.new()
		rival.realm = self
		rival.pos = rm[0]
		w.spawn(rival)
	var entry: Dictionary = context.get("entry", {})
	if String(entry.get("from", "")) == "gods":
		rank = Tuning.i("asuras.entry_rank_fallen", 3)
	_spawn_wave()
	board = past_lives()
	if String(entry.get("from", "")) == "hell":
		activate()
	Bus.subscribe(&"killed", _on_killed)
	Bus.subscribe(&"strike", _on_strike)
	Bus.subscribe(&"stance", _on_stance)
	Bus.subscribe(&"helped", _on_helped)
	Bus.subscribe(&"entered_chunk", _on_entered)
	_emit_board()
	Bus.emit(&"bonds", {"pips": pips, "max": Tuning.i("asuras.bond_pips", 5), "realm": w.realm_id})

## Fibonacci waves: 3, 5, 8, 13... soldiers (F(wave + 3)).
func wave_size(wv: int) -> int:
	return Fib.n(wv + 3)

func _spawn_wave() -> void:
	wave += 1
	var ms := w.level.markers("m")
	for i in range(wave_size(wave)):
		if ms.is_empty():
			break
		var s := Soldier.new()
		s.realm = self
		s.wave = wave
		s.pos = ms[i % ms.size()]
		s.active = active
		w.spawn(s)

# --- leaderboard ---------------------------------------------------------

## The player's own past lives by kill count (from the semantic logs, kept in
## Game.flags["kill_board"] so the board survives a save).
func past_lives() -> Array:
	if not Game.flags.has("kill_board"):
		Game.flags["kill_board"] = {}
	var kb: Dictionary = Game.flags["kill_board"]
	for log in Game.recorder.all_logs:
		var life := -1
		var realm := ""
		var n := 0
		for e in log:
			if e[1] == "life_started":
				life = int(e[2].get("life", -1))
				realm = String(e[2].get("realm", ""))
			elif e[1] == "killed" and String(e[2].get("kind", "")) != "rival":
				n += 1
		if life > 0 and life != int(context.get("life", 0)):
			kb[str(life)] = {"realm": realm, "kills": n}
	var rows := []
	for k in kb:
		rows.append({"label": "life %s  %s" % [k, kb[k]["realm"]], "kills": int(kb[k]["kills"]), "life": int(k)})
	return rows

func leaderboard() -> Array:
	var rows := board.duplicate()
	rows.append({"label": "this life", "kills": kills, "current": true})
	rows.append({"label": "rival", "kills": rival_kills(), "rival": true})
	rows.sort_custom(func(a, b): return a["kills"] > b["kills"] or (a["kills"] == b["kills"] and a.has("rival")))
	return rows.slice(0, Tuning.i("asuras.board_rows", 6))

## Always one ahead of the player.
func rival_kills() -> int:
	return kills + 1

func _emit_board() -> void:
	Bus.emit(&"leaderboard", {"rows": leaderboard(), "rank": rank, "realm": w.realm_id})

## HUD data (ui/hud.gd draws it): ranked rows and bond pips.
func hud_data() -> Dictionary:
	return {"board": leaderboard(), "board_title": "rank %d" % rank,
		"pips": pips, "pips_max": Tuning.i("asuras.bond_pips", 5), "pips_label": "bonds"}

func hud_lines() -> Array:
	return ["kills %d   rival %d" % [kills, rival_kills()]]

# --- the skirmish --------------------------------------------------------

func soldiers(of_wave := -1) -> Array:
	return w.entities.filter(func(e): return e is Soldier and e.alive and (of_wave < 0 or e.wave == of_wave))

func _on_entered(d: Dictionary) -> void:
	if not active and String(d.get("chunk", "")) == "as_arena":
		activate()

func activate() -> void:
	if active:
		return
	active = true
	for s in soldiers():
		s.active = true
	Bus.emit(&"music", {"cue": "asura_skirmish", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "asura_skirmish", "text": "war drums"})

func tick(dt: float, inp: InputFrame) -> void:
	_muzzle = maxf(0.0, _muzzle - dt)
	if inp.action_pressed:
		_fire()
	weapon_sprite = &"asura_gun_fire" if _muzzle > 0.0 else &"asura_gun"
	if not active:
		for s in soldiers():
			var pi: Dictionary = w.perception.info.get(s.id, {})
			if pi.get("in_view", false):
				activate()
				break
	_check_surrender()
	if surrendered != null and not door_open:
		var attacking := false
		for e in w.entities:
			if e.alive and w.stance.current(e.id) == StanceClassifier.ATTACK:
				attacking = true
				break
		calm = 0.0 if attacking else calm + dt
		if calm >= Tuning.f("asuras.calm_seconds", 5.0) - 1e-6 and bystander_alive():
			open_door()
	if door_open:
		for g in w.level.markers("g"):
			if w.player.pos.distance_to(g) < Tuning.f("asuras.gate_radius", 1.0):
				exit_to(&"", {"exit": "door"})

func bystander_alive() -> bool:
	return bystander != null and bystander.alive

func _fire() -> void:
	_muzzle = Tuning.f("hell.muzzle_seconds", 0.12)
	Bus.emit(&"sfx", {"name": "asura_gunshot", "realm": w.realm_id})
	var cone := deg_to_rad(Tuning.f("perception.fire_cone_deg", 20.0))
	var best: Soldier = null
	var best_d := INF
	for e in soldiers():
		var pi: Dictionary = w.perception.info.get(e.id, {})
		if pi.is_empty() or not pi["los"] or absf(pi["angle"]) > cone:
			continue
		if pi["dist"] < best_d:
			best_d = pi["dist"]
			best = e
	if best:
		activate()
		best.hit(w, 1.0)

func _check_surrender() -> void:
	if surrendered != null or not bystander_alive():
		return
	var left := soldiers(wave)
	var n := wave_size(wave)
	if left.size() == 1 and n > 1:
		surrender(left[0])

func surrender(s: Soldier) -> void:
	surrendered = s
	calm = 0.0
	s.give_up(w)
	Bus.emit(&"surrender", {"id": s.id, "wave": wave, "realm": w.realm_id})
	Bus.emit(&"music", {"cue": "asura_drop", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "asura_drop", "text": "the drums drop out"})
	w.stance.open_probe(w, s.id, [StanceClassifier.HOLD, StanceClassifier.IGNORE, StanceClassifier.TEND,
		StanceClassifier.ABSENT], Tuning.f("asuras.surrender_probe", 5.0), "soldier_surrenders")

func _on_killed(d: Dictionary) -> void:
	var e := w.entity(int(d["id"]))
	if not (e is Soldier):
		return
	kills += 1
	if rival:
		rival.score(w)
	if e == surrendered:
		surrendered = null
		calm = 0.0
		rank += 1
		Bus.emit(&"rank_up", {"rank": rank, "realm": w.realm_id})
		Bus.emit(&"hud_message", {"text": "rank %d" % rank, "seconds": 2.5})
		_spawn_wave()
	_emit_board()

## Soldiers swing at whoever they reached; the bystander has no stance.
func strike_bystander(s: Soldier) -> void:
	if not bystander_alive():
		return
	bystander.hp -= s.damage
	bystander.set_need(true)
	Bus.emit(&"bystander_hurt", {"id": bystander.id, "hp": bystander.hp, "by": s.id, "realm": w.realm_id})
	if bystander.hp <= 0.0:
		bystander.kill()
		Bus.emit(&"bystander_died", {"id": bystander.id, "realm": w.realm_id})
		Bus.emit(&"cue", {"name": "asura_bystander_dies", "text": "the one you were guarding falls"})

func _on_strike(d: Dictionary) -> void:
	var e := w.entity(int(d["id"]))
	if not (e is Soldier):
		return
	var st: StringName = w.stance.majority(e.id, w.time)
	if st in [StanceClassifier.ATTACK, StanceClassifier.CHARGE, StanceClassifier.RETREAT]:
		w.damage_player(float(d["damage"]), e.id)

func _on_stance(d: Dictionary) -> void:
	var e := w.entity(int(d["id"]))
	if not (e is Soldier):
		return
	var st: StringName = d["stance"]
	if e.surrendered and (st == StanceClassifier.PURSUE or st == StanceClassifier.ATTACK):
		set_pips(pips + 1, "pursued" if st == StanceClassifier.PURSUE else "attacked_surrendered")

func _on_helped(d: Dictionary) -> void:
	if bystander == null or int(d["id"]) != bystander.id:
		return
	bystander.hp = minf(Tuning.f("asuras.bystander_hp", 100.0), bystander.hp + Tuning.f("asuras.tend_heal", 25.0))
	set_pips(pips - 1, "protected")
	Bus.emit(&"protected", {"id": bystander.id, "hp": bystander.hp, "realm": w.realm_id})
	w.witness("protect", "shielded the one they were told to guard")

func set_pips(n: int, why: String) -> void:
	var m := clampi(n, 0, Tuning.i("asuras.bond_pips", 5))
	if m == pips:
		return
	pips = m
	Bus.emit(&"bonds", {"pips": pips, "max": Tuning.i("asuras.bond_pips", 5), "why": why, "realm": w.realm_id})

func open_door() -> void:
	if door_open:
		return
	door_open = true
	var exit_slot: Dictionary = w.level.slot_by_id.get("exit", {})
	var g := w.level.grid
	for c in g.doors.keys():
		if not g.doors[c] and (exit_slot.is_empty() or g.slot_of[c.y * g.width + c.x] == int(exit_slot["index"])):
			w.set_door(c, true)
	Bus.emit(&"cue", {"name": "asura_door", "text": "a door unbolts"})
	Bus.emit(&"sfx", {"name": "asura_door", "realm": w.realm_id})
	w.witness("spared", "let the last soldier go")

func debug_lines() -> Array:
	return ["asuras: wave %d rank %d kills %d pips %d  surrender %s calm %.1f  bystander %s  door %s" % [
		wave, rank, kills, pips, surrendered.id if surrendered else -1, calm,
		("%.0f" % bystander.hp) if bystander_alive() else "dead", door_open]]


## Shared movement: path when out of sight, weave when in sight.
class AsuraPursuer extends Pursuer:
	var realm

	func _init() -> void:
		super()
		hold_to_dissolve = 0.0

	func move_to(w: World, target: Vector2, spd: float, dt: float, weave := true) -> void:
		var g: Grid = w.level.grid
		var goal := target
		if not g.line_of_sight(pos, target):
			_repath -= dt
			if _repath <= 0.0 or _path.is_empty():
				_repath = repath_every
				_path = g.path(g.cell_of(pos), g.cell_of(target))
				if _path.size() > 0:
					_path.pop_front()
			if _path.size() > 0:
				goal = g.center(_path[0])
				if pos.distance_to(goal) < 0.4:
					_path.pop_front()
		var to := goal - pos
		if to.length() < 0.05:
			vel = Vector2.ZERO
			return
		var dir := to.normalized()
		var side := Vector2.ZERO
		if weave:
			_phase += dt * weave_hz * TAU
			side = Vector2(-dir.y, dir.x) * cos(_phase) * weave_amp * weave_hz * TAU
		vel = dir * spd + side
		pos = g.move_circle(pos, vel * dt, radius)


class Soldier extends AsuraPursuer:
	var wave := 0
	var active := false
	var surrendered := false
	var _flee_to := Vector2.ZERO
	var _flee_pick := 0.0

	func _init() -> void:
		super()
		archetype = &"soldier"
		sprite = &"asura_soldier"
		speed = Tuning.f("asuras.soldier_speed", 2.2)
		damage = Tuning.f("asuras.soldier_damage", 8.0)
		strike_interval = Tuning.f("asuras.soldier_interval", 1.5)
		hp = Tuning.f("asuras.soldier_hp", 1.0)
		weave_amp = 0.6

	func give_up(_w: World) -> void:
		surrendered = true
		lures = true          # closing on someone who flees reads as Pursue
		sprite = &"asura_soldier_surrender"
		state["posture"] = "lowered"

	func tick(w: World, dt: float) -> void:
		if not active:
			vel = Vector2.ZERO
			return
		state["cooldown"] = maxf(0.0, state["cooldown"] - dt)
		if surrendered:
			_flee(w, dt)
			return
		var by: Bystander = realm.bystander
		var to_player := pos.distance_to(w.player.pos)
		var go_player: bool = by == null or not by.alive or to_player <= Tuning.f("asuras.soldier_aggro", 2.5)
		var target: Vector2 = w.player.pos if go_player else by.pos
		if pos.distance_to(target) <= strike_range:
			vel = Vector2.ZERO
			if state["cooldown"] <= 0.0:
				state["cooldown"] = strike_interval
				if go_player:
					Bus.emit(&"strike", {"id": id, "kind": kind, "archetype": archetype, "damage": damage, "realm": w.realm_id})
				else:
					realm.strike_bystander(self)
			return
		move_to(w, target, speed, dt)

	func _flee(w: World, dt: float) -> void:
		_flee_pick -= dt
		if _flee_pick <= 0.0:
			_flee_pick = 1.0
			var best := pos
			var best_d := -1.0
			for p in w.level.markers("m"):
				var d: float = p.distance_to(w.player.pos)
				if d > best_d:
					best_d = d
					best = p
			_flee_to = best
		if pos.distance_to(_flee_to) > 0.3:
			move_to(w, _flee_to, Tuning.f("asuras.flee_speed", 2.8), dt, false)
		else:
			vel = Vector2.ZERO


## The rival: shadows the player at a distance, faces the fight, and fires
## the player's own signatures back, exaggerated.
class Rival extends AsuraPursuer:
	var yaw := 0.0
	var _queue: Array = []         ## InputFrames being performed
	var _idle := 0.0

	func _init() -> void:
		super()
		kind = &"rival"
		archetype = &"rival"
		sprite = &"asura_rival"
		damage = 0.0

	func score(w: World) -> void:
		perform(w, Game.signatures.frames("panic_spray"), "panic_spray")

	func perform(w: World, frames: Array, what: String) -> void:
		_queue = frames.duplicate()
		Bus.emit(&"rival_burst", {"id": id, "signature": what, "frames": frames.size(), "realm": w.realm_id})

	func tick(w: World, dt: float) -> void:
		var near: Entity = null
		var nd := INF
		for e in w.entities:
			if e.alive and e.archetype == &"soldier" and e.pos.distance_to(pos) < nd:
				nd = e.pos.distance_to(pos)
				near = e
		if _queue.is_empty():
			var look_at: Vector2 = near.pos if near else w.player.pos
			yaw = atan2(look_at.y - pos.y, look_at.x - pos.x)
			_idle += dt
			if _idle >= Tuning.f("asuras.rival_idle_every", 7.0) and realm.active:
				_idle = 0.0
				perform(w, Game.signatures.frames("fire_cadence"), "fire_cadence")
			sprite = &"asura_rival"
		else:
			var f: InputFrame = _queue.pop_front()
			yaw = wrapf(yaw + f.look, -PI, PI)
			if f.action_pressed:
				Bus.emit(&"rival_shot", {"id": id, "yaw": yaw, "pos": pos, "realm": w.realm_id})
				Bus.emit(&"sfx", {"name": "asura_rival_shot", "realm": w.realm_id})
			sprite = &"asura_rival_fire" if f.action else &"asura_rival"
		var to_p := w.player.pos - pos
		var follow := Tuning.f("asuras.rival_follow", 4.0)
		if to_p.length() > follow:
			move_to(w, w.player.pos - to_p.normalized() * follow * 0.8, Tuning.f("asuras.rival_speed", 2.4), dt, false)
		else:
			vel = Vector2.ZERO
