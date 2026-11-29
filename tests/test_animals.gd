extends T
## Animals: body selection, the three sudden deaths, the leash, the hidden
## creature and the exit.

const Animals := preload("res://realms/animals.gd")

func _animal(body: String, seed_value := 7) -> World:
	Game.flags["animals_body"] = body
	var w := world(&"animals", seed_value)
	Game.flags.erase("animals_body")
	return w

## A floor position about `want` metres from p with a clear line to it.
static func _near(w: World, p: Vector2, want: float) -> Vector2:
	var g := w.level.grid
	var best := w.player.pos
	var best_d := INF
	for c in g.reachable_set(g.cell_of(w.player.pos)).keys():
		var q: Vector2 = g.center(c)
		var d := absf(q.distance_to(p) - want)
		if d < best_d and g.line_of_sight(q, p):
			best_d = d
			best = q
	return best

func test_body_selection_seeded() -> void:
	var seen := {}
	for s in range(1, 16):
		var w := world(&"animals", s)
		var body: String = w.realm.body
		check(AnimalBodies.has(body), "body is a registered body")
		seen[body] = true
		check(w.realm.lifespan >= 60.0 and w.realm.lifespan <= 120.0, "life lasts 60-120 s")
		w.teardown()
		Game.flags.erase("animals")
		var again := world(&"animals", s)
		eq(again.realm.body, body, "same seed, same body")
		again.teardown()
		Game.flags.erase("animals")
	eq(seen.size(), 3, "all three bodies occur across seeds")

func test_body_is_a_profile() -> void:
	var bat := _animal("bat")
	check(bat.data["profile"]["post"].has("echo"), "bat renders by echo")
	check(absf(bat.player.speed_scale - 1.2) < 1e-4, "bat movement profile")
	bat.teardown()
	var dog := _animal("dog")
	check(dog.data["profile"]["post"].has("scent"), "dog renders scent")
	check(dog.data["profile"]["post"].has("dichromat"), "dog sees blue-yellow")
	dog.teardown()
	var moth := _animal("moth")
	check(moth.data["profile"]["post"].has("bloom"), "moth blooms lights")
	check(bool(moth.data["profile"].get("dynamic_lights", false)), "moth lights the walls")
	moth.teardown()

func test_card_names_next_body() -> void:
	var w := _animal("dog")
	var card := [""]
	Bus.subscribe(&"animal_card", func(d): card[0] = d["body"])
	var next: String = w.realm.next_body
	w.end_life({"cause": "death"})
	eq(card[0], next, "card shows the next body")
	w.teardown()
	var w2 := world(&"animals", 99)
	eq(w2.realm.body, next, "the next animal life is that body")
	w2.teardown()

func test_bat_clicks_fill_predator_meter() -> void:
	var w := _animal("bat")
	var clicks := [0]
	var deaths := []
	Bus.subscribe(&"echo_click", func(_d): clicks[0] += 1)
	Bus.subscribe(&"animal_death", func(d): deaths.append(d["cause"]))
	var click := func(t: float) -> InputFrame:
		return InputFrame.make(Vector2.ZERO, 0.002, int(t * 60.0) % 20 == 0)
	run(w, 3.0, click)
	check(clicks[0] > 0, "primary action clicks")
	eq(w.player.hp, w.player.max_hp, "no warning: health untouched while the meter fills")
	check(w.realm.meter > 0.0, "clicks fill the predator meter")
	run(w, 20.0, click)
	check(w.ended, "enough clicks bring the predator")
	eq(deaths, ["meter"], "death by the predator meter")
	eq(w.end_info.get("cause"), "death", "life ends as a death")
	eq(w.end_info.get("death"), "meter", "the death rule is named")
	w.teardown()

func test_bat_click_reveals_creature() -> void:
	var w := _animal("bat")
	var t: Entity = w.realm.target
	w.player.pos = _near(w, t.pos, 5.0)
	check(t.hidden_from_player(w), "the creature is imperceptible before a click")
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, true))
	check(not t.hidden_from_player(w), "a click within range reveals it")
	run(w, Tuning.f("render.echo_fade") + 1.0, T.alive_still)
	check(t.hidden_from_player(w), "the outline fades")
	w.teardown()

func test_dog_clock_runs_out() -> void:
	Tuning.set_override("animals.life_override", [2.0, 3.0])
	var w := _animal("dog")
	run(w, 2.0 - 0.1, T.alive_still)
	check(not w.ended and w.player.hp == w.player.max_hp, "nothing warns of the end")
	run(w, 1.5, T.alive_still)
	check(w.ended, "the dog's clock runs out")
	eq(w.realm.death_cause, "clock", "death by the clock")
	w.teardown()

func test_dog_smells_creature() -> void:
	var w := _animal("dog")
	var t: Entity = w.realm.target
	var trail: Array = t.state.get("trail", [])
	check(trail.size() >= 2, "the creature leaves a scent trail")
	var last: Vector3 = trail[trail.size() - 1]
	check(Vector2(last.x, last.y).distance_to(t.pos) < w.level.grid.cell_size, "the trail ends at the creature")
	w.player.pos = _near(w, t.pos, 12.0)
	run(w, 0.5, T.alive_still)
	check(t.hidden, "out of nose range it is not drawn")
	run(w, 1.0, T.alive_still)
	var wtrail: Array = w.realm.wanderers[0].state.get("trail", [])
	check(wtrail.size() > 0, "other creatures lay recent paths")
	w.player.pos = _near(w, t.pos, 2.0)
	run(w, 0.2, T.alive_still)
	check(not t.hidden and not t.hidden_from_player(w), "close by, the nose finds it")
	w.teardown()

func test_moth_steered_into_flame() -> void:
	var w := _animal("moth")
	var f: Entity = w.realm.flame
	check(f != null, "there is a flame")
	w.player.pos = _near(w, f.pos, 6.0)
	face(w, f)
	w.tick(InputFrame.new())
	w.tick(InputFrame.new())
	var s: Vector2 = w.player.steer
	check(s.length() > 0.1, "a light in view pulls")
	check(s.normalized().dot((f.pos - w.player.pos).normalized()) > 0.95, "toward the brightest light")
	w.player.yaw += PI
	w.tick(InputFrame.new())
	w.tick(InputFrame.new())
	check(w.player.steer.length() < 0.5 or w.player.steer.normalized().dot((f.pos - w.player.pos).normalized()) < 0.9, "looking away frees it from the flame")
	face(w, f)
	var deaths := []
	Bus.subscribe(&"animal_death", func(d): deaths.append(d["cause"]))
	run(w, 8.0, func(_t): return T.alive_still(_t))
	check(w.ended, "held still facing it, the moth is drawn into the flame")
	eq(deaths, ["contact"], "death by touching the flame")
	w.teardown()

func test_moth_sees_creature_by_lamplight() -> void:
	var w := _animal("moth")
	var t: Entity = w.realm.target
	check(w.realm.target_lamp.pos.distance_to(t.pos) < 3.0, "the creature shelters by a lamp")
	w.player.pos = _near(w, t.pos, 14.0)
	run(w, 0.2, InputFrame.new())
	check(t.hidden, "away from the light it is not seen")
	w.player.pos = _near(w, t.pos, 2.5)
	run(w, 0.1, InputFrame.new())
	check(not t.hidden, "in the lamplight it is a shape")
	w.teardown()

func test_leash_choice() -> void:
	var spec: Dictionary = JsonUtil.load_dict("res://data/realms/animals.json")["level"]
	eq(Animals.choose_removal(spec, [], {"nest": 50.0, "a": 40.0}), "d", "farthest from the route goes first")
	eq(Animals.choose_removal(spec, ["d"], {"nest": 50.0, "a": 40.0}), "b", "then the next farthest")
	eq(Animals.choose_removal(spec, ["d", "b"], {"nest": 50.0, "a": 40.0}), "c", "down to the minimum")
	eq(Animals.choose_removal(spec, ["d", "b", "c"], {"nest": 50.0, "a": 40.0}), "", "never below min_slots")
	eq(Animals.choose_removal(spec, [], {"b": 100.0, "d": 100.0}), "c", "never cuts the map apart")

func test_leash_keeps_exit_reachable() -> void:
	var removed_count := 0
	for life in range(5):
		var w := world(&"animals", 30 + life)
		var g := w.level.grid
		var st: Dictionary = Game.flags["animals"]
		eq(st["removed"].size(), removed_count, "one chunk removed per life (life %d)" % life)
		for id in st["removed"]:
			var slot: Dictionary = w.level.slot_by_id[id]
			check(not slot["landmark"], "only filler is removed")
			for c in slot["cells"]:
				check(g.blocks(c), "removed chunk is walled off")
		var reach := g.reachable_set(g.cell_of(w.player.pos))
		check(reach.has(g.cell_of(w.realm.target.pos)), "creature (the exit) reachable, life %d" % life)
		# wander a little so the route has a shape, then die
		run(w, 1.0, InputFrame.make(Vector2(0, 1)))
		w.end_life({"cause": "death"})
		w.teardown()
		removed_count = mini(removed_count + 1, 3)
	eq(Game.flags["animals"]["removed"].size(), 3, "the leash stops at min_slots")

func test_tend_hidden_creature_exits() -> void:
	var w := _animal("dog")
	var t: Entity = w.realm.target
	w.player.pos = _near(w, t.pos, 1.5)
	face(w, t)
	run(w, 0.2, T.alive_still)
	var before := Game.ledger.size()
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(not t.needs_help, "tended")
	check(Game.ledger.size() > before, "the tend is witnessed")
	run(w, Tuning.f("animals.exit_delay") + 0.2, T.alive_still)
	check(w.ended, "tending the creature ends the life")
	eq(w.end_info.get("cause"), "exit", "as an exit")
	eq(w.end_info.get("exit"), "tend", "the exit is named")
	w.teardown()

func test_bodies_are_data() -> void:
	eq(AnimalBodies.ids(), ["bat", "dog", "moth"], "three bodies ship as files")
	check(AnimalBodies.validate({"id": "x"}).size() > 0, "a body needs a sense and a death")
	var bad := {"id": "eel", "sense": {"type": "electric"}, "death": {"type": "clock"}}
	check(not AnimalBodies.register(bad).is_empty(), "unknown sense is refused")
	check(not AnimalBodies.has("eel"), "a refused body is not registered")
	var hare := {"id": "hare", "name": "hare", "life": [20, 30],
		"profile": {"fov_deg": 140, "eye_height": 0.4, "post": ["fisheye"], "post_params": {"fisheye": 0.6}},
		"movement": {"speed_scale": 1.6},
		"sense": {"type": "sight", "radius": 6.0},
		"death": {"type": "meter", "per_action": 0.25, "decay": 0.0}}
	eq(AnimalBodies.register(hare), [], "a valid body registers")
	var w := _animal("hare")
	eq(w.realm.body, "hare", "a registered body can be born into")
	check(absf(w.player.speed_scale - 1.6) < 1e-4, "its movement applies")
	check(w.data["profile"]["post"].has("fisheye"), "its render profile applies")
	run(w, 1.0, func(t): return InputFrame.make(Vector2.ZERO, 0.002, int(t * 60.0) % 10 == 0))
	check(w.ended and w.end_info.get("death") == "meter", "its death rule applies")
	w.teardown()
	AnimalBodies.unregister("hare")
	check(not AnimalBodies.ids().has("hare"), "unregister removes it")
