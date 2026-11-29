extends Realm
## Beneath the tree. Lalitavistara order: army, challenge, earth.
##  approach  the player sits (no movement, look allowed); Mara's army, the
##            pursuer and lure sprites of all six realms, closes in and
##            throws. Every weapon turns to flowers as it reaches the
##            seated one (Buddhacarita XIII, Nidanakatha).
##  challenge "Who is your witness?" Touching the earth (primary: reach
##            down) answers; so does simply waiting.
##  earth     the earth rings like struck bronze; the earth rises.
##  witness   the earth speaks the witness ledger as its testimony, giving
##            and tending first, then firsts, in ledger order. Each line
##            emits earth_speaks and, where the entry has a clip,
##            play_clip (echo playback; a no-op if nobody listens). With
##            each line part of the army flees.
##  image     the morning star rises over the tree.
##  door      the player may stand. Unmarked, a wall cell behind them opens
##            onto a dark alcove: walking into it ends the life with
##            next = "hell" and flags.secret_door. Otherwise the run ends
##            (cause "finale") after finale.door_window_seconds.

class Member extends Entity:
	var start := Vector2.ZERO
	var target := Vector2.ZERO
	var approach := 9.0
	var weave := 0.35
	var fleeing := -1.0
	var flee_time := 1.2
	var _t := 0.0

	func tick(w: World, dt: float) -> void:
		_t += dt
		if fleeing >= 0.0:
			fleeing += dt / flee_time
			alpha = clampf(1.0 - fleeing, 0.0, 1.0)
			pos += (pos - w.player.pos).normalized() * 2.5 * dt
			if fleeing >= 1.0:
				kill()
			return
		var k := smoothstep(0.0, 1.0, _t / maxf(0.01, approach))
		var base := start.lerp(target, k)
		var side := (target - start).orthogonal().normalized() * sin(_t * 1.7 + float(id)) * weave
		var p := base + side
		pos = p if not w.level.grid.blocks(w.level.grid.cell_of(p)) else base

	func flee() -> void:
		if fleeing < 0.0:
			fleeing = 0.0

	func arrived() -> bool:
		return fleeing < 0.0 and _t >= approach

## A thrown weapon. Within `flower_radius` of the seated player it becomes
## flowers and drifts to the ground.
class Missile extends Entity:
	var speed := 4.5
	var flower_radius := 1.8
	var fall := 1.6
	var flower_sprite: StringName = &"lotus_petals"
	var flower_tint := Color.WHITE
	var flowered := -1.0

	func tick(w: World, dt: float) -> void:
		if flowered >= 0.0:
			flowered += dt / fall
			height = maxf(0.0, height - dt * 0.6)
			pos += vel * dt
			vel *= 0.95
			alpha = clampf(1.6 - flowered * 1.6, 0.0, 1.0)
			if flowered >= 1.0:
				kill()
			return
		var to := w.player.pos - pos
		if to.length() <= flower_radius:
			flowered = 0.0
			sprite = flower_sprite
			tint = flower_tint
			scale = 0.6
			vel = to.normalized().orthogonal() * 0.4
			Bus.emit(&"weapon_flowered", {"id": id, "realm": w.realm_id})
			return
		vel = to.normalized() * speed
		pos += vel * dt

var phase := "approach"
var members: Array = []
var entries: Array = []          ## ledger entries in reading order
var entry_index := 0
var tree: Entity
var star: Entity
var earth: Entity
var door_cell := Vector2i(-1, -1)
var exit_pos := Vector2.INF
var _t := 0.0                    ## seconds in the current phase
var _throw := 0.0
var _flee_acc := 0.0

func setup() -> void:
	var g := w.level.grid
	var hs := w.level.markers("h")
	if hs.size() > 0:
		door_cell = g.cell_of(hs[0])
		g.set_cell(door_cell, Grid.WALL)   # unmarked: indistinguishable from wall until it opens
	var gs := w.level.markers("g")
	if gs.size() > 0:
		exit_pos = gs[0]
	var ts := w.level.markers("t")
	if ts.size() > 0:
		var td: Dictionary = data.get("tree", {})
		tree = _thing(&"tree", StringName(td.get("sprite", "bodhi_tree")), ts[0])
		tree.scale = float(td.get("scale", 2.6))
	_spawn_army()
	entries = reading_order(Game.ledger, data.get("compassionate_kinds", ["tend"]))
	Bus.emit(&"hud_message", {"text": line("sit"), "seconds": 6.0})
	Bus.emit(&"music", {"state": "mara", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "mara_army", "text": "an army approaches"})

func _thing(arch: StringName, spr: StringName, at: Vector2) -> Entity:
	var e := Entity.new()
	e.kind = &"thing"
	e.archetype = arch
	e.salient = false
	e.sprite = spr
	e.pos = at
	return w.spawn(e)

## Compassionate acts first (ledger order), then everything else (ledger
## order). An empty ledger cannot happen (the human gate writes entries),
## but reads as one line from the earth itself.
func reading_order(ledger: Array, kinds: Array) -> Array:
	var first := []
	var rest := []
	for e in ledger:
		if e is Dictionary:
			if kinds.has(String(e.get("kind", ""))):
				first.append(e)
			else:
				rest.append(e)
	var out := first + rest
	if out.is_empty():
		out.append({"kind": "earth", "text": "", "empty": true})
	return out

func _spawn_army() -> void:
	var g := w.level.grid
	var specs: Array = data.get("army", [])
	if specs.is_empty():
		return
	var n := Tuning.i("finale.army_count", 20)
	var r0 := Tuning.f("finale.army_start_radius", 7.0)
	var r1 := Tuning.f("finale.army_stop_radius", 2.6)
	var spread := Tuning.f("finale.army_stop_spread", 1.2)
	var fwd := w.player.forward()
	for i in range(n):
		var spec: Dictionary = specs[i % specs.size()]
		var a := lerpf(-PI * 0.47, PI * 0.47, float(i) / maxf(1.0, n - 1.0))
		var dir := fwd.rotated(a)
		var m := Member.new()
		m.kind = StringName(spec.get("kind", "pursuer"))
		m.archetype = &"mara_army"
		m.sprite = _sprite_or_fallback(String(spec.get("sprite", "demon")), String(spec.get("fallback", "demon")))
		m.lures = m.kind == &"lure"
		m.height = 0.3 if m.lures else 0.0
		m.start = _fit(dir, r0)
		m.target = _fit(dir, r1 + spread * float(i % 3) * 0.5)
		m.pos = m.start
		m.approach = Tuning.f("finale.approach_seconds", 9.0) * (0.8 + 0.2 * float(i % 4) / 3.0)
		m.weave = Tuning.f("finale.army_weave", 0.35)
		m.flee_time = Tuning.f("finale.army_dissolve_seconds", 1.2)
		members.append(w.spawn(m))

## The farthest open point along `dir` within `radius` of the player, in
## plain sight (so nobody starts inside a wall or the hidden alcove).
func _fit(dir: Vector2, radius: float) -> Vector2:
	var g := w.level.grid
	var r := radius
	while r > 0.6:
		var p: Vector2 = w.player.pos + dir * r
		if not g.blocks(g.cell_of(p)) and g.line_of_sight(w.player.pos, p) \
				and not g.blocks(g.cell_of(p + dir * 0.4)):
			return p
		r -= 0.25
	return w.player.pos + dir * 0.6

static func _sprite_or_fallback(name: String, fallback: String) -> StringName:
	var path := "res://assets/sprites/%s.png" % name
	return StringName(name) if ResourceLoader.exists(path) or FileAccess.file_exists(path) else StringName(fallback)

func line(key: String) -> String:
	return RealmText.line(data, key)

func tick(dt: float, inp: InputFrame) -> void:
	if w.ended:
		return
	_t += dt
	if phase in ["approach", "challenge"]:
		_throw_weapons(dt)
	match phase:
		"approach":
			if _t >= Tuning.f("finale.approach_seconds", 9.0):
				_enter("challenge")
				Bus.emit(&"hud_message", {"text": line("challenge"), "seconds": Tuning.f("finale.wait_seconds", 10.0)})
				Bus.emit(&"mara_challenge", {"realm": w.realm_id})
		"challenge":
			if inp.action_pressed or _t >= Tuning.f("finale.wait_seconds", 10.0):
				_enter("earth")
				Bus.emit(&"touch_earth", {"by_player": inp.action_pressed, "realm": w.realm_id})
				Bus.emit(&"cue", {"name": "earth_rings", "text": line("earth_rings")})
				Bus.emit(&"music", {"state": "earth", "realm": w.realm_id})
				_raise_earth()
		"earth":
			var rise := Tuning.f("finale.earth_rise_seconds", 4.0)
			if earth:
				earth.height = lerpf(-float(data.get("earth", {}).get("depth", 1.8)), 0.0, clampf(_t / rise, 0.0, 1.0))
			if _t >= rise:
				_enter("witness")
				_read_next()
		"witness":
			if _t >= Tuning.f("finale.entry_seconds", 4.5):
				_t = 0.0
				if entry_index < entries.size():
					_read_next()
				else:
					_enter("close")
					Bus.emit(&"earth_speaks", {"text": line("earth_close"), "index": -1, "kind": "close", "realm": w.realm_id})
					Bus.emit(&"hud_message", {"text": line("earth_close"), "seconds": Tuning.f("finale.close_seconds", 4.0)})
					for m in members:
						m.flee()
		"close":
			if _t >= Tuning.f("finale.close_seconds", 4.0):
				_enter("image")
				_ending_image()
		"image":
			if star:
				star.height += Tuning.f("finale.star_rise", 0.15) * dt
			if earth:
				earth.alpha = clampf(1.0 - _t / 3.0, 0.0, 1.0)
			if _t >= Tuning.f("finale.image_seconds", 10.0):
				_enter("door")
				_open_door()
		"door":
			if exit_pos != Vector2.INF and w.player.pos.distance_to(exit_pos) <= 1.0:
				Game.flags["secret_door"] = true
				Bus.emit(&"secret_door", {"realm": w.realm_id})
				exit_to(&"hell", {"cause": "secret_door"})
			elif _t >= Tuning.f("finale.door_window_seconds", 30.0):
				w.end_life({"cause": "finale"})

func _enter(p: String) -> void:
	phase = p
	_t = 0.0

func _throw_weapons(dt: float) -> void:
	_throw += dt
	if _throw < Tuning.f("finale.throw_every", 0.7):
		return
	_throw = 0.0
	var pool := members.filter(func(m): return m.alive and m.arrived())
	if pool.is_empty():
		pool = members.filter(func(m): return m.alive and m.fleeing < 0.0)
	if pool.is_empty():
		return
	var from: Member = pool[w.rng.randi_range(0, pool.size() - 1)]
	var md: Dictionary = data.get("missile", {})
	var sprites: Array = md.get("sprites", ["mara_weapon"])
	var ms := Missile.new()
	ms.kind = &"thing"
	ms.archetype = &"mara_weapon"
	ms.salient = false
	ms.sprite = StringName(sprites[w.rng.randi_range(0, sprites.size() - 1)])
	ms.scale = 0.4
	ms.height = 0.9
	ms.speed = Tuning.f("finale.throw_speed", 4.5)
	ms.flower_radius = Tuning.f("finale.flower_radius", 1.8)
	ms.fall = Tuning.f("finale.flower_fall_seconds", 1.6)
	ms.flower_sprite = StringName(md.get("flower", "lotus_petals"))
	ms.flower_tint = Color(String(md.get("flower_tint", "#ff8a8a")))
	ms.pos = from.pos
	w.spawn(ms)
	Bus.emit(&"weapon_thrown", {"id": ms.id, "from": from.id, "realm": w.realm_id})

func _raise_earth() -> void:
	var ed: Dictionary = data.get("earth", {})
	var at: Vector2 = w.player.pos + w.player.forward() * float(ed.get("distance", 1.8))
	if w.level.grid.blocks(w.level.grid.cell_of(at)):
		at = w.player.pos + w.player.forward() * 0.9
	earth = _thing(&"earth", StringName(ed.get("sprite", "earth_witness")), at)
	earth.tint = Color(String(ed.get("tint", "#c8a070")))
	earth.scale = float(ed.get("scale", 1.4))
	earth.height = -float(ed.get("depth", 1.8))

## One line of testimony. The earth speaks it (earth_speaks for the voice or
## rumble; the caption is its visual twin) and any echo clip plays.
func _read_next() -> void:
	var e: Dictionary = entries[entry_index]
	var text := line("empty") if e.get("empty", false) else line("testimony") % String(e.get("text", ""))
	Bus.emit(&"earth_speaks", {"text": text, "index": entry_index, "count": entries.size(),
		"kind": String(e.get("kind", "")), "realm": String(e.get("realm", "")), "life": e.get("life", 0)})
	Bus.emit(&"hud_message", {"text": text, "seconds": Tuning.f("finale.entry_seconds", 4.5)})
	var clip = e.get("clip", null)
	if clip != null and String(clip) != "":
		Bus.emit(&"play_clip", {"clip": clip, "index": entry_index, "realm": String(e.get("realm", ""))})
	entry_index += 1
	# A share of the army flees with each line.
	_flee_acc += float(members.size()) / float(entries.size() + 1)
	var alive := members.filter(func(m): return m.alive and m.fleeing < 0.0)
	while _flee_acc >= 1.0 and alive.size() > 0:
		_flee_acc -= 1.0
		var m: Member = alive.pop_at(w.rng.randi_range(0, alive.size() - 1))
		m.flee()

func _ending_image() -> void:
	for m in members:
		m.flee()
	var sd: Dictionary = data.get("star", {})
	var at: Vector2 = tree.pos if tree else w.player.pos + w.player.forward() * 4.0
	star = _thing(&"morning_star", StringName(sd.get("sprite", "morning_star")), at)
	star.tint = Color(String(sd.get("tint", "#fff4d8")))
	star.scale = float(sd.get("scale", 0.5))
	star.height = float(sd.get("height", 2.2))
	star.state["glow"] = 1.0
	Bus.emit(&"ending_image", {"realm": w.realm_id})
	Bus.emit(&"music", {"state": "dawn", "realm": w.realm_id})
	Bus.emit(&"hud_message", {"text": line("image"), "seconds": Tuning.f("finale.image_seconds", 10.0)})

## The secret ending. No cue, no caption: the door is unmarked.
func _open_door() -> void:
	w.player.speed_scale = 1.0
	Bus.emit(&"music", {"state": "silence", "realm": w.realm_id})
	if door_cell.x >= 0:
		w.set_door(door_cell, true)

func debug_lines() -> Array:
	var alive := members.filter(func(m): return m.alive).size()
	return ["finale: %s %.1fs  testimony %d/%d  army %d  door %s" % [phase, _t, entry_index, entries.size(), alive, door_cell]]
