extends T
## The finale: Mara's army, flowers, the earth's testimony, the secret door.

func _ledger(entries: Array) -> void:
	Game.ledger.clear()
	for e in entries:
		Game.ledger.append(e)

func test_one_entry_ledger_completes() -> void:
	_ledger([{"kind": "first", "text": "you held the white light", "realm": "bardo", "life": 2, "clip": "clip_7"}])
	var w := world(&"finale", 9)
	var spoke := []
	var clips := []
	var flowers := [0]
	Bus.subscribe(&"earth_speaks", func(d): spoke.append(d["text"]))
	Bus.subscribe(&"play_clip", func(d): clips.append(d["clip"]))
	Bus.subscribe(&"weapon_flowered", func(_d): flowers[0] += 1)
	var hp := w.player.hp
	var start := w.player.pos
	run(w, 120.0, T.alive_still)
	check(w.ended, "the finale completes")
	eq(w.end_info.get("cause", ""), "finale", "and ends the run")
	eq(spoke.size(), 2, "one line of testimony, then the earth's closing words")
	check(String(spoke[0]).contains("white light"), "the entry is read")
	eq(clips, ["clip_7"], "its echo clip is asked for")
	check(flowers[0] > 0, "weapons turn to flowers")
	eq(w.player.hp, hp, "nothing harms the seated one")
	check(w.player.pos.distance_to(start) < 0.01, "the player sits")
	eq(Game.after_life(w.end_info), &"", "the run is over")
	w.teardown()

func test_empty_ledger_still_reads() -> void:
	_ledger([])
	var w := world(&"finale", 9)
	var spoke := []
	Bus.subscribe(&"earth_speaks", func(d): spoke.append(d["text"]))
	run(w, 120.0, InputFrame.new())
	check(w.ended, "completes with no entries")
	check(spoke.size() >= 1 and String(spoke[0]).contains("earth"), "the earth itself bears witness")
	w.teardown()

func test_reading_order_compassion_first() -> void:
	_ledger([{"kind": "first", "text": "a"}, {"kind": "tend", "text": "b"}, {"kind": "first", "text": "c"}, {"kind": "tend", "text": "d"}])
	var w := world(&"finale", 9)
	var order: Array = w.realm.entries.map(func(e): return e["text"])
	eq(order, ["b", "d", "a", "c"], "tending first, then firsts, each in ledger order")
	w.teardown()

func test_touch_earth_answers_challenge() -> void:
	_ledger([{"kind": "tend", "text": "you helped"}])
	var w := world(&"finale", 9)
	var touched := [false]
	Bus.subscribe(&"touch_earth", func(d): touched[0] = d.get("by_player", false))
	run(w, Tuning.f("finale.approach_seconds", 9.0) + 0.5, T.alive_still)
	eq(w.realm.phase, "challenge", "the challenge follows the army")
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, true))
	check(touched[0], "reaching down touches the earth")
	eq(w.realm.phase, "earth", "the earth answers")
	w.teardown()

func test_army_from_six_realms() -> void:
	_ledger([{"kind": "tend", "text": "x"}])
	var w := world(&"finale", 9)
	var realms := {}
	for spec in w.data.get("army", []):
		realms[spec.get("realm", "")] = true
	for r in ["hell", "ghosts", "animals", "asuras", "gods", "humans"]:
		check(realms.has(r), "the army draws on %s" % r)
	eq(w.realm.members.size(), Tuning.i("finale.army_count", 20), "the army is on screen at once")
	w.teardown()

func test_secret_door() -> void:
	_ledger([{"kind": "tend", "text": "you helped"}])
	var w := world(&"finale", 9)
	var g := w.level.grid
	check(g.blocks(w.realm.door_cell), "the door is unmarked wall until the end")
	for i in range(int(90.0 / w.dt)):
		if w.realm.phase == "door":
			break
		w.tick(T.alive_still(w.time))
	eq(w.realm.phase, "door", "the door phase comes after the image")
	check(not g.blocks(w.realm.door_cell), "the door is open")
	var exit_pos: Vector2 = w.realm.exit_pos
	for i in range(int(10.0 / w.dt)):
		if w.ended:
			break
		w.tick(_walk(w, exit_pos))
	check(w.ended, "walking through ends the life")
	eq(w.end_info.get("next", ""), &"hell", "back to Hell")
	check(Game.flags.get("secret_door", false), "the secret is remembered")
	eq(Game.after_life(w.end_info), &"hell", "Game goes straight to Hell")
	w.teardown()

static func _walk(w: World, target: Vector2) -> InputFrame:
	var g := w.level.grid
	var aim := target
	if not g.line_of_sight(w.player.pos, target):
		var p := g.path(g.cell_of(w.player.pos), g.cell_of(target))
		if p.size() > 1:
			aim = g.center(p[1])
	var d := aim - w.player.pos
	w.player.yaw = atan2(d.y, d.x)
	return InputFrame.make(Vector2(0, 1))
