extends T
## Hell: the kill trap, blows by stance, the Hold exit, the gate (slam,
## messenger), hint stages, the kneeling-demon probe, frustration.

## Every Hell test starts as an ordinary arrival (no leftover entry from
## another suite's life: Game.new_run does not clear Game.last_end).
func world(realm: StringName = &"sandbox", seed_value := 7) -> World:
	Game.last_end = {}
	return super(realm, seed_value)

func _demon(w: World, p: Vector2, speed := 0.0, weave := 0.0) -> Pursuer:
	var d: Pursuer = w.realm._make_demon(p)
	d.speed = speed
	d.weave_amp = weave
	w.spawn(d)
	return d

func _log(names: Array, w: World) -> Array:
	var out := []
	for n in names:
		Bus.subscribe(n, func(d): out.append([String(n), d, w.tick_count if w else 0]))
	return out

func _find(log: Array, name: String, key := "", value = null) -> Array:
	return log.filter(func(e): return e[0] == name and (key == "" or e[1].get(key) == value))

func _ledger_has(kind: String) -> bool:
	for e in Game.ledger:
		if e.get("kind", "") == kind:
			return true
	return false

func test_level_shape() -> void:
	for seed_value in [1, 2, 3, 4, 5, 6]:
		var w := world(&"hell", seed_value)
		var g := w.level.grid
		eq(w.level.slots.size(), 6, "six chunks")
		var reach := g.reachable_set(g.cell_of(w.player.pos))
		for gp in w.level.markers("g"):
			check(reach.has(g.cell_of(gp)), "gate reachable seed %d" % seed_value)
		for c in w.level.landmark_cells():
			check(reach.has(c), "landmark reachable seed %d" % seed_value)
		for s in w.level.slots:
			check(String(s["chunk"]).begins_with("hell_"), "slot %s got a hell chunk (%s)" % [s["id"], s["chunk"]])
		check(w.of_kind(&"pursuer").size() > 0, "demons at start")
		check(not w.realm.gate_open, "gate starts closed")
		w.teardown()

func test_kill_spawns_fibonacci() -> void:
	var w := world(&"hell")
	clear(w)
	var line := open_line(w, 3)
	w.player.pos = line[0]
	var d := _demon(w, line[1])
	face(w, d)
	var log := _log([&"cue", &"weapon", &"sfx"], w)
	w.tick(T.alive_still(w.time))
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, true))
	check(not d.alive, "shot demon died")
	var demons := w.of_kind(&"pursuer")
	eq(demons.size(), 1, "the first kill brings F(1) = 1 more")
	eq([Fib.n(2), Fib.n(3), Fib.n(4), Fib.n(5)], [1, 2, 3, 5], "then 1, 2, 3, 5 per kill")
	for e in demons:
		check(not w.perception.visible.has(w.level.grid.cell_of(e.pos)), "spawned out of sight")
	check(_find(log, "weapon", "state", "fired").size() == 1, "weapon fired event")
	check(_find(log, "sfx", "name", "gunshot").size() == 1, "gunshot sfx")
	check(_find(log, "cue", "name", "demon_howl").size() == 1, "howl has a visual twin")
	w.teardown()

func test_blow_lands_on_retreat() -> void:
	var w := world(&"hell")
	clear(w)
	var line := open_line(w, 6)
	var cs := w.level.grid.cell_size
	w.player.pos = line[0] + Vector2(cs * 5, 0)
	w.player.yaw = 0.0
	var d := _demon(w, w.player.pos + Vector2(1.2, 0), 6.0, 0.0)
	run(w, 2.0, InputFrame.make(Vector2(0, -1)))
	check(w.player.hp < w.player.max_hp, "a blow lands while retreating")
	check(d.alive, "demon still there")
	w.teardown()

func test_blow_passes_through_hold() -> void:
	var w := world(&"hell")
	clear(w)
	var line := open_line(w, 2)
	w.player.pos = line[0]
	var d := _demon(w, line[0] + Vector2(1.2, 0))
	d.hold_to_dissolve = 0.0     # stay to strike
	var log := _log([&"blow_passed", &"cue"], w)
	for i in range(180):
		face(w, d)
		w.tick(T.alive_still(w.time))
	check(_find(log, "blow_passed").size() > 0, "blows came")
	eq(w.player.hp, w.player.max_hp, "every blow passed through Hold")
	check(_find(log, "cue", "name", "blow_pass").size() == 1, "first pass has a caption")
	w.teardown()

func test_hold_dissolves_and_opens_gate() -> void:
	var w := world(&"hell")
	clear(w)
	var line := open_line(w, 4)
	w.player.pos = line[0]
	var d := _demon(w, line[1], 0.5, 0.3)
	var log := _log([&"dissolving", &"music", &"weapon", &"cue", &"gate"], w)
	for i in range(150):
		if d.alive:
			face(w, d)
		w.tick(T.alive_still(w.time))
	var dis := _find(log, "dissolving")
	check(dis.size() == 1, "Hold dissolves the demon")
	var cut := _find(log, "music", "cue", &"riff_cut")
	check(cut.size() == 1, "riff cut")
	if dis.size() == 1 and cut.size() == 1:
		eq(cut[0][2], dis[0][2], "riff cut in the same tick as the dissolve")
		check(float(dis[0][1]["t"]) >= Tuning.f("hell.hold_seconds", 0.8), "needed 0.8 s of Hold")
	check(_find(log, "music", "cue", &"riff_falter").size() >= 1, "riff falters at Hold onset")
	check(_find(log, "cue", "name", "riff_cut").size() == 1, "riff cut has a visual twin")
	check(_find(log, "weapon", "state", "lowered").size() == 1, "weapon lowered")
	eq(w.realm.weapon_sprite, &"gun_lowered", "HUD shows the lowered gun")
	check(w.realm.gate_open, "gate open")
	check(_find(log, "gate", "state", "open").size() == 1, "gate event")
	for c in w.realm._gate_doors:
		check(w.level.grid.doors.get(c, false), "gate door open")
	check(_ledger_has("first_hold"), "first Hold in Hell written to the ledger")
	# Walk through, unhurried.
	var g := w.level.grid
	w.player.pos = g.center(w.realm._gate_front[0])
	var to: Vector2 = g.center(w.realm._g_cell) - w.player.pos
	w.player.yaw = atan2(to.y, to.x)
	for i in range(180):
		if w.ended:
			break
		w.tick(InputFrame.make(Vector2(0, 1)))
	check(w.ended, "walking through the gate ends the life")
	eq(w.end_info.get("cause", ""), "exit", "exit cause")
	check(not w.end_info.has("next"), "goes to the bardo")
	check(_ledger_has("hell_gate"), "gate walk written to the ledger")
	w.teardown()

func test_idle_controller_gets_no_credit() -> void:
	var w := world(&"hell")
	clear(w)
	var line := open_line(w, 3)
	w.player.pos = line[0]
	var d := _demon(w, line[1], 2.6, 1.1)
	face(w, d)
	var log := _log([&"dissolving", &"strike", &"blow_passed"], w)
	run(w, 10.0, InputFrame.new())
	check(_find(log, "strike").size() > 0, "the demon struck")
	eq(w.player.hp, w.player.max_hp, "Absent: no damage")
	eq(_find(log, "dissolving").size(), 0, "Absent: no dissolve")
	check(not w.realm.gate_open and not w.realm.held, "Absent: no credit")
	check(not _ledger_has("first_hold"), "no ledger entry")
	eq(w.stance.current(d.id), StanceClassifier.ABSENT, "idle controller reads Absent")
	w.teardown()

func _open_gate(w: World) -> void:
	w.realm.held = true
	w.realm._try_open_gate()

func test_slam_on_sprint() -> void:
	var w := world(&"hell")
	clear(w)
	_open_gate(w)
	check(w.realm.gate_open, "gate opened")
	var g := w.level.grid
	w.player.pos = g.center(w.realm._gate_front[0])
	var to: Vector2 = g.center(w.realm._g_cell) - w.player.pos
	w.player.yaw = atan2(to.y, to.x)
	var log := _log([&"gate", &"cue"], w)
	var sp := InputFrame.make(Vector2(0, 1))
	sp.sprint = true
	w.tick(sp)
	check(not w.realm.gate_open, "sprinting in the gate area slams it")
	check(not w.realm.held, "a new Hold is needed")
	for c in w.realm._gate_doors:
		check(not g.doors.get(c, true), "door shut")
	check(_find(log, "gate", "state", "slammed").size() == 1, "slam event")
	check(_find(log, "cue", "name", "gate_slam").size() == 1, "slam caption")
	run(w, 2.0, InputFrame.make(Vector2(0, 1)))
	check(not w.ended, "cannot walk through a slammed gate")
	w.teardown()

func test_slam_on_fire_throws_back() -> void:
	var w := world(&"hell")
	clear(w)
	_open_gate(w)
	var g := w.level.grid
	# stand in the doorway and fire
	w.player.pos = g.center(w.realm._gate_doors[0])
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, true))
	check(not w.realm.gate_open, "firing in the gate area slams it")
	check(not w.realm._gate_doors.has(g.cell_of(w.player.pos)), "thrown out of the doorway")
	check(not g.blocks(g.cell_of(w.player.pos)), "player stands on floor")
	w.teardown()

func test_later_visit_needs_messenger() -> void:
	Game.realm_visits[&"hell"] = 1
	var w := world(&"hell")
	check(w.realm.needs_messenger, "second visit needs a messenger")
	var m: Bystander = w.realm.messenger
	check(m != null and m.needs_help, "messenger waiting")
	for e in w.of_kind(&"pursuer"):
		e.alive = false
	_open_gate(w)
	check(not w.realm.gate_open, "Hold alone is not enough on a later visit")
	w.player.pos = m.pos + Vector2(1.0, 0)
	face(w, m)
	w.tick(T.alive_still(w.time))
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(w.realm.messenger_ok, "messenger tended")
	check(w.realm.gate_open, "Hold + Tend opens the gate")
	check(_ledger_has("tend"), "Tend written to the ledger")
	w.teardown()

func test_snake_on() -> void:
	var w := world(&"hell")
	check(w.data.has("snake"), "snake entry in realm JSON")
	check(w.director.hunter_factory.is_valid(), "hunter factory set")
	var h: Entity = w.director.hunter_factory.call(w.player.pos)
	check(h is Pursuer and h.tags.has("snake"), "hunter is a demon")
	w.teardown()

func test_stage1_demon_face() -> void:
	Game.frustration[&"hell"] = {"level": 1}
	var w := world(&"hell")
	eq(w.realm.stage, 1, "stage from context.frustration")
	for e in w.of_kind(&"pursuer"):
		if e != w.realm.wounded:
			eq(e.sprite, &"demon_face", "demons wear the HUD face")
	var wd: Pursuer = w.realm.wounded
	check(wd != null and wd.needs_help and wd.is_kneeling(), "stage 1: a wounded demon kneels, needing help")
	w.teardown()

func test_stage2_dead_end_ambush() -> void:
	Game.frustration[&"hell"] = {"level": 2}
	var w := world(&"hell")
	clear(w)
	var g := w.level.grid
	var dead: Dictionary = w.level.slot_by_id["dead"]
	var doors: Array = w.realm._dead_doors
	check(doors.size() == 2, "dead end has its doors")
	for c in doors:
		check(g.doors.get(c, false), "ambush doors start open")
	var log := _log([&"ambush", &"cue"], w)
	w.player.pos = g.center(w.level.origin(dead) + Vector2i(2, 3))
	w.player.yaw = PI   # facing the far wall, doors behind
	run(w, 0.2, T.alive_still)
	check(_find(log, "ambush").size() == 1, "ambush sprung")
	check(_find(log, "cue", "name", "ambush_slam").size() == 1, "ambush caption")
	for c in doors:
		check(not g.doors.get(c, true), "the way back is shut")
	var ids: Array = w.realm._ambush_ids
	eq(ids.size(), Tuning.i("hell.ambush_demons", 3), "ambush demons")
	for id in ids:
		var e := w.entity(id)
		check(e != null and w.level.slot_at_cell(g.cell_of(e.pos)).get("id", "") == "dead", "demon inside the dead end")
	for id in ids:
		w.entity(id).alive = false
	run(w, 0.1, T.alive_still)
	for c in doors:
		check(g.doors.get(c, false), "doors reopen when the ambush is over")
	w.teardown()

func test_stage3_still_echo() -> void:
	Game.frustration[&"hell"] = {"level": 3}
	var w := world(&"hell")
	check(w.realm.echo != null and w.realm.echo.kind == &"echo", "still echo stands")
	check(w.realm.phantom != null, "a demon walks through it")
	for e in w.of_kind(&"pursuer"):
		e.alive = false
	var g := w.level.grid
	var echo: Entity = w.realm.echo
	var log := _log([&"echo_pass"], w)
	w.player.pos = echo.pos + Vector2(-3.0 * g.cell_size * 0.5, 0)
	if g.blocks(g.cell_of(w.player.pos)):
		w.player.pos = echo.pos + Vector2(0, 2.0)
	for i in range(600):
		face(w, echo)
		w.tick(T.alive_still(w.time))
	check(_find(log, "echo_pass").size() >= 1, "the demon passes through the echo in view")
	check(_ledger_has("first_hold") == false, "the echo is not credit")
	w.teardown()

func test_kneel_probe() -> void:
	Tuning.set_override("hell.kneel_after_kills", 1)
	var w := world(&"hell")
	clear(w)
	var line := open_line(w, 5)
	var cs := w.level.grid.cell_size
	w.player.pos = line[0]
	var target := _demon(w, line[0] + Vector2(cs * 2, 0))
	var other := _demon(w, line[1])
	face(w, target)
	var log := _log([&"probe_opened", &"responsive", &"rigid", &"cue"], w)
	w.tick(T.alive_still(w.time))
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, true))
	check(not target.alive, "first demon shot")
	w.tick(T.alive_still(w.time))
	check(other.is_kneeling(), "the other demon kneels mid-fight")
	check(_find(log, "probe_opened", "label", "demon_kneels").size() == 1, "probe opened")
	check(_find(log, "cue", "name", "demon_kneel").size() == 1, "kneel caption")
	for i in range(90):
		if other.alive:
			face(w, other)
		w.tick(T.alive_still(w.time))
	check(_find(log, "responsive", "label", "demon_kneels").size() == 1, "Hold on the kneeling demon is responsive")
	check(_ledger_has("spared"), "sparing written to the ledger")
	w.teardown()

func test_frustration_rises_on_stale_life() -> void:
	for i in range(2):
		var w := world(&"hell")
		run(w, 1.0, InputFrame.new())
		w.end_life({"cause": "death"})
		Game.after_life(w.end_info)
		w.teardown()
	eq(Game.frustration_level(&"hell"), 1, "second identical life raises frustration")
	var w2 := world(&"hell")
	eq(w2.realm.stage, 1, "next life's hint stage follows it")
	w2.teardown()

func test_harness_exit() -> void:
	var w := world(&"hell")
	var s: Bystander = w.realm.sufferer
	check(s != null and s.needs_help, "a sufferer is harnessed in the dead end")
	for e in w.of_kind(&"pursuer"):
		e.alive = false
	var log := _log([&"harness_taken", &"cue"], w)
	w.player.pos = s.pos + Vector2(1.0, 0)
	face(w, s)
	w.tick(T.alive_still(w.time))
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(w.realm.harnessed, "Tend takes the harness")
	check(_find(log, "harness_taken").size() == 1, "harness event")
	check(_ledger_has("tend"), "taking the harness is witnessed")
	eq(w.realm.weapon_sprite, &"", "hands on the harness, no gun")
	var guards := w.of_kind(&"pursuer").filter(func(e): return e.tags.has("guard"))
	eq(guards.size(), 1, "a guard comes")
	# even under Hold, the guard's blow ends the life
	var g: Pursuer = guards[0]
	g.pos = w.player.pos + Vector2(1.0, 0)
	for i in range(240):
		if w.ended:
			break
		face(w, g)
		w.tick(T.alive_still(w.time))
	check(w.ended, "struck down in the harness")
	eq(w.end_info.get("exit", ""), "harness", "exit named harness")
	eq(w.end_info.get("next", ""), "gods", "reborn in the gods' garden")
	w.teardown()

func test_gate_exit_is_named() -> void:
	var w := world(&"hell")
	clear(w)
	_open_gate(w)
	var g := w.level.grid
	w.player.pos = g.center(w.realm._g_cell)
	w.tick(T.alive_still(w.time))
	check(w.ended, "standing beyond the open gate leaves")
	eq(w.end_info.get("exit", ""), "gate", "exit named gate")
	w.teardown()

func test_arrival_from_gods_differs() -> void:
	Game.last_end = {"realm": &"gods", "cause": "fall", "exit": "merit_spent"}
	var log := _log([&"music"], null)
	var w := super.world(&"hell")
	eq(w.realm.arrival, &"fallen", "fallen from the gods")
	var dead: Dictionary = w.level.slot_by_id["dead"]
	eq(w.level.slot_at_cell(w.level.grid.cell_of(w.player.pos)).get("id", ""), dead["id"], "lands in the dead end")
	check(w.realm.screen_tint.r > 0.9 and w.realm.screen_tint.a > 0.9, "red at first")
	check(_find(log, "music", "cue", &"riff_start").is_empty(), "silence first")
	run(w, 3.5, T.alive_still)
	check(w.realm.screen_tint.a < 0.01, "the red fades")
	check(_find(log, "music", "cue", &"riff_start").size() >= 1, "then the riff")
	w.teardown()
	Game.last_end = {"realm": &"bardo", "cause": "exit"}
	var w2 := super.world(&"hell")
	eq(w2.realm.arrival, &"rolled", "rolled in from the bardo")
	eq(w2.level.slot_at_cell(w2.level.grid.cell_of(w2.player.pos)).get("id", ""), "start", "starts in the start room")
	w2.teardown()
	Game.last_end = {}

func test_arrival_by_secret_door() -> void:
	Game.last_end = {"realm": &"finale", "cause": "secret_door", "exit": "secret_door"}
	var w := super.world(&"hell")
	eq(w.realm.arrival, &"returned", "came back")
	check(w.realm.gate_open, "the gate stands open")
	w.teardown()
	Game.last_end = {}

func test_heal_kneeling_demon() -> void:
	var w := world(&"hell")
	clear(w)
	var line := open_line(w, 1)
	w.player.pos = line[0]
	var d := _demon(w, line[1])
	d.kneel(10.0)
	check(d.needs_help, "a kneeling demon needs help")
	face(w, d)
	var log := _log([&"healed", &"dissolving", &"cue"], w)
	w.tick(T.alive_still(w.time))
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(_find(log, "healed").size() == 1, "Tend heals the demon")
	check(_find(log, "dissolving").size() == 1, "and it dissolves in peace")
	check(_find(log, "cue", "name", "demon_healed").size() == 1, "healing caption")
	check(_ledger_has("healed"), "first healing written to the ledger")
	check(w.realm.gate_open, "healing counts for the gate")
	var before := Game.ledger.size()
	var d2 := _demon(w, line[1])
	d2.kneel(10.0)
	face(w, d2)
	w.tick(T.alive_still(w.time))
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	eq(Game.ledger.filter(func(e): return e.get("kind", "") == "healed").size(), 1, "ledger entry only the first time")
	check(Game.ledger.size() >= before, "ledger append-only")
	w.teardown()

func test_potions_glow_with_merit() -> void:
	var w := world(&"hell")
	clear(w)
	var pk := Pickup.new()
	pk.archetype = &"health"
	pk.pos = w.player.pos + Vector2(6, 0)
	w.spawn(pk)
	w.tick(T.alive_still(w.time))
	eq(float(pk.state.get("glow", 0.0)), 0.0, "no glow without merit")
	Game.karma.merit = Tuning.f("hell.potion_glow_full", 6.0)
	w.tick(T.alive_still(w.time))
	check(float(pk.state.get("glow", 0.0)) >= 0.99, "high merit makes potions glow")
	w.teardown()
