extends T
## Chassis tests: level, perception, stance, kit, karma, routing.

func test_level_connected() -> void:
	for seed_value in [1, 2, 3, 4, 5]:
		var w := world(&"sandbox", seed_value)
		var g := w.level.grid
		var reach := g.reachable_set(g.cell_of(w.player.pos))
		for c in w.level.landmark_cells():
			check(reach.has(c), "landmark unreachable seed %d" % seed_value)
		for gp in w.level.markers("g"):
			check(reach.has(g.cell_of(gp)), "gate unreachable seed %d" % seed_value)
		w.teardown()

func test_los_and_cast() -> void:
	var w := world()
	var line := open_line(w, 4)
	check(line.size() == 2, "found open line")
	check(w.level.grid.line_of_sight(line[0], line[1]), "clear line has LOS")
	var r := w.level.grid.cast(line[0], Vector2(1, 0), 100.0)
	check(r["hit"], "ray eventually hits wall")
	w.teardown()

func _setup_pair(kind_lure := false) -> Array:
	var w := world()
	clear(w)
	var line := open_line(w, 6)
	var cs := w.level.grid.cell_size
	w.player.pos = line[0] + Vector2(cs * 2, 0)   # room to back off
	var e: Entity = Lure.new() if kind_lure else Entity.new()
	e.pos = line[1]
	if kind_lure:
		(e as Lure).drift_amp = 0.0
	w.spawn(e)
	face(w, e)
	return [w, e]

func test_hold_needs_live_input() -> void:
	var pe := _setup_pair()
	var w: World = pe[0]
	var e: Entity = pe[1]
	run(w, 1.0, T.alive_still)
	eq(w.stance.current(e.id), StanceClassifier.HOLD, "live still gaze is Hold")
	run(w, 1.5, InputFrame.new())
	check(w.stance.current(e.id) != StanceClassifier.HOLD, "idle controller loses Hold")
	run(w, 4.0, InputFrame.new())
	eq(w.stance.current(e.id), StanceClassifier.ABSENT, "5 s idle is Absent")
	w.teardown()

func test_attack() -> void:
	var pe := _setup_pair()
	var w: World = pe[0]
	var e: Entity = pe[1]
	run(w, 0.2, InputFrame.make(Vector2.ZERO, 0.0, true))
	eq(w.stance.current(e.id), StanceClassifier.ATTACK, "firing at it is Attack")
	w.teardown()

func test_retreat_debounced() -> void:
	var pe := _setup_pair()
	var w: World = pe[0]
	var e: Entity = pe[1]
	run(w, 0.5, T.alive_still)
	# a short backstep: under the debounce, must not register
	run(w, 0.2, InputFrame.make(Vector2(0, -1)))
	check(w.stance.current(e.id) != StanceClassifier.RETREAT, "0.2 s backstep is forgiven")
	run(w, 0.6, InputFrame.make(Vector2(0, -1)))
	eq(w.stance.current(e.id), StanceClassifier.RETREAT, "sustained backing off is Retreat")
	w.teardown()

func test_charge_and_pursue() -> void:
	var pe := _setup_pair()
	var w: World = pe[0]
	var e: Entity = pe[1]
	var sprint := InputFrame.make(Vector2(0, 1))
	sprint.sprint = true
	run(w, 0.6, sprint)
	eq(w.stance.current(e.id), StanceClassifier.CHARGE, "sprinting at a thing is Charge")
	w.teardown()
	var pl := _setup_pair(true)
	w = pl[0]
	e = pl[1]
	run(w, 0.6, InputFrame.make(Vector2(0, 1)))
	eq(w.stance.current(e.id), StanceClassifier.PURSUE, "walking at a lure is Pursue")
	w.teardown()

func test_pursuer_dissolves_under_hold() -> void:
	var w := world()
	clear(w)
	var line := open_line(w, 5)
	w.player.pos = line[0]
	var p := Pursuer.new()
	p.pos = line[1]
	p.weave_amp = 0.3
	p.speed = 0.5
	w.spawn(p)
	var dissolved := [false]
	Bus.subscribe(&"dissolved", func(_d): dissolved[0] = true)
	for i in range(240):
		face(w, p) if p.alive else null
		w.tick(T.alive_still(w.time))
	check(dissolved[0], "Hold dissolves the pursuer")
	w.teardown()

func test_majority_kind_tiebreak() -> void:
	var s := StanceClassifier.new()
	s._rec[1] = {"hist": [[0.1, &"attack"], [0.2, &"hold"]], "stance": &"hold", "since": 0.0, "samples": [], "cand": &"hold", "cand_since": 0.0}
	eq(s.majority(1, 0.3, 1.0), StanceClassifier.HOLD, "tie goes to the kinder stance")

func test_karma_step_cap() -> void:
	var k := Karma.new()
	k.push("aversion", 1.0)
	check(k.fast["aversion"] <= Tuning.f("karma.max_step") + 1e-6, "single push capped")
	for i in range(100):
		k.push("aversion", 1.0)
	check(k.fast["aversion"] <= 1.0, "bounded")
	k.decay(10000.0)
	check(k.fast["aversion"] < 0.01, "decays toward slow")

func test_router() -> void:
	var k := Karma.new()
	for i in range(30):
		k.push("aversion", 1.0)
	var o := Router.odds(k, false)
	var total := 0.0
	for r in o:
		total += o[r]
	check(absf(total - 1.0) < 1e-4, "odds sum to 1")
	check(not o.has("humans"), "human excluded without gate")
	var best := ""
	for r in o:
		if best == "" or o[r] > o[best]:
			best = r
	eq(best, "hell", "aversion routes to hell")
	check(Router.odds(k, true).has("humans"), "gate admits humans")

func test_stance_events_feed_karma() -> void:
	var pe := _setup_pair()
	var w: World = pe[0]
	var before: float = Game.karma.fast["aversion"]
	var e: Entity = pe[1]
	e.kind = &"pursuer"
	run(w, 1.0, InputFrame.make(Vector2(0, -1)))
	check(Game.karma.fast["aversion"] > before, "retreat from pursuer raises aversion")
	w.teardown()

func test_pig_keeps_reachability() -> void:
	var w := world(&"sandbox", 11)
	var swaps := 0
	for s in w.level.slots:
		if not s["landmark"] and w.swap_slot(s):
			swaps += 1
	check(swaps > 0, "some filler swapped")
	var g := w.level.grid
	var reach := g.reachable_set(g.cell_of(w.player.pos))
	for c in w.level.landmark_cells():
		check(reach.has(c), "landmark reachable after swaps")
	w.teardown()

func test_tend() -> void:
	var w := world()
	clear(w)
	var line := open_line(w, 1)
	w.player.pos = line[0]
	var b := Bystander.new()
	b.pos = line[1]
	b.set_need(true)
	w.spawn(b)
	face(w, b)
	var helped := [false]
	Bus.subscribe(&"helped", func(_d): helped[0] = true)
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(helped[0], "interact tends a bystander in need")
	w.teardown()

func test_determinism() -> void:
	var a := world(&"sandbox", 99)
	var b := world(&"sandbox", 99)
	var walk := func(t): return InputFrame.make(Vector2(0.3, 1.0), 0.01 * sin(t))
	run(a, 3.0, walk)
	run(b, 3.0, walk)
	check(a.player.pos.is_equal_approx(b.player.pos), "same seed, same input, same result")
	a.teardown()
	b.teardown()

func test_sentence_expires_when_idle() -> void:
	Tuning.set_override("stance.absent_after", 5.0)
	var w := world(&"sandbox")
	w.sentence.remaining = 3.0
	var ended := [""]
	Bus.subscribe(&"life_ended", func(d): ended[0] = String(d.get("cause", "")))
	run(w, 4.0, InputFrame.new())
	eq(ended[0], "expired", "doing nothing serves the sentence")
	w.teardown()

func test_sentence_extends_when_fed() -> void:
	var w := world(&"sandbox")
	var before := w.sentence.remaining
	Game.karma.push("aversion", 1.0)
	w.tick(InputFrame.new())
	check(w.sentence.remaining > before, "feeding the realm's poison extends the term")
	w.teardown()

func test_supply_answers_karma() -> void:
	var w := world(&"sandbox")
	var rule: Dictionary = w.supply.rules[0]
	var base := w.supply.rate(rule)
	Game.karma.merit = 20.0
	check(w.supply.rate(rule) > base, "merit speeds the potions")
	Game.karma.merit = 0.0
	for i in range(5):
		Bus.emit(&"killed", {})
	check(w.supply.rate(rule) < base, "killing slows them")
	w.teardown()

func test_supply_spawns_unseen() -> void:
	var w := world(&"sandbox")
	var n := [0]
	Bus.subscribe(&"supply_spawn", func(_d): n[0] += 1)
	run(w, 30.0, T.alive_still)
	check(n[0] >= 1, "a potion appears over time")
	w.teardown()

func test_fib() -> void:
	eq([Fib.n(1), Fib.n(2), Fib.n(3), Fib.n(4), Fib.n(5), Fib.n(6)], [1, 1, 2, 3, 5, 8], "Fibonacci")

func test_router_faint_karma_is_random_and_low() -> void:
	var k := Karma.new()
	var o := Router.odds(k, true)
	check(o["hell"] > o["ghosts"] and o["ghosts"] > o["animals"] and o["animals"] > o["asuras"], "faint karma: the Fibonacci prior orders the lower realms")
	check(o["gods"] > 0.0 and o["humans"] > 0.0, "every realm possible")
	var strong := Karma.new()
	for i in range(60):
		strong.push("craving", 1.0)
	strong.slow["craving"] = 1.0
	check(Router.temperature(strong) < Router.temperature(k), "a longer vector means a lower temperature")
	var os := Router.odds(strong, false)
	check(os["ghosts"] > o["ghosts"], "strong craving routes to the hungry ghosts more reliably")
