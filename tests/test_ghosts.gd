extends T
## Hungry ghosts: the stretching corridor, the pickup trap, the Hold exit,
## adaptive temptation and the content toggle.

func _only(w: World, keep: Array) -> void:
	for e in w.entities:
		if not keep.has(e):
			e.alive = false
	w.entities = w.entities.filter(func(e): return e.alive)

func _reach_ok(w: World) -> bool:
	var g := w.level.grid
	var reach := g.reachable_set(g.cell_of(w.player.pos))
	for c in w.level.landmark_cells():
		if not reach.has(c):
			return false
	for gp in w.level.markers("g"):
		if not reach.has(g.cell_of(gp)):
			return false
	return true

func test_level_builds() -> void:
	for s in [1, 2, 3]:
		var w := world(&"ghosts", s)
		check(_reach_ok(w), "ghosts level connected seed %d" % s)
		check(w.realm._archway != null, "archway spawned")
		check(w.entities.filter(func(e): return e.kind == &"lure").size() >= 4, "lures spawned")
		w.teardown()

func test_corridor_stretches_under_pursue() -> void:
	var w := world(&"ghosts", 3)
	var r = w.realm
	var arch: Entity = r._archway
	_only(w, [arch])
	var cor: Dictionary = w.level.slot_by_id["corridor"]
	var g := w.level.grid
	w.player.pos = g.center(w.level.origin(cor) + Vector2i(1, 3)) + Vector2(0, g.cell_size * 0.5)
	face(w, arch)
	var start_x := arch.pos.x
	run(w, 1.6, func(_t): return InputFrame.make(Vector2(0, 1)))
	var cols: int = r.stretch_cols
	check(cols >= 2, "corridor stretched while pursuing (%d)" % cols)
	check(arch.pos.x > start_x + 2.0, "archway receded with the far end")
	check(_reach_ok(w), "landmarks and exit still reachable")
	check(g.reachable_set(g.cell_of(w.player.pos)).has(g.cell_of(arch.pos)), "far end reachable")
	run(w, 2.0, T.alive_still)
	eq(r.stretch_cols, cols, "stops when pursuit stops")
	# the Pig still works around it
	var swapped := false
	for s in w.level.slots:
		if not s["landmark"] and w.swap_slot(s):
			swapped = true
	check(swapped, "filler still swappable")
	check(_reach_ok(w), "reachable after swaps")
	# never past the cap
	for i in range(30):
		r.stretch()
	eq(r.stretch_cols, r.stretch_cap(), "capped")
	check(_reach_ok(w), "reachable at the cap")
	w.teardown()

func _figure_in_front(w: World) -> Entity:
	var r = w.realm
	_only(w, [])
	var line := open_line(w, 3)
	w.player.pos = line[0]
	var e: Entity = r._make("figure", {"pos": line[1], "slot": -1})
	e.pos = line[1]
	w.spawn(e)
	face(w, e)
	return e

func test_hold_opens_side_passage() -> void:
	var w := world(&"ghosts", 2)
	var r = w.realm
	var e := _figure_in_front(w)
	for i in range(int(3.0 / w.dt)):
		face(w, e)
		w.tick(T.alive_still(w.time))
	check(not r.opened, "not yet at 3 s")
	for i in range(int(1.5 / w.dt)):
		face(w, e)
		w.tick(T.alive_still(w.time))
	check(r.opened, "4 s of Hold opens the side passage")
	var g := w.level.grid
	var cor: int = w.level.slot_by_id["corridor"]["index"]
	var open_doors := 0
	for c in g.doors:
		if g.slot_of[c.y * g.width + c.x] == cor and g.doors[c]:
			open_doors += 1
	check(open_doors > 0, "side passage door open")
	var before: int = r.stretch_cols
	check(not r.stretch(), "corridor no longer stretches")
	eq(r.stretch_cols, before, "unchanged")
	check(Game.ledger.size() > 0, "witness entry written")
	# walk through it
	w.player.pos = w.level.markers("g")[0]
	w.tick(InputFrame.new())
	check(w.ended, "stepping through ends the life")
	eq(String(w.end_info.get("exit", "")), "release", "exit named")
	w.teardown()

func test_generosity_tend_opens_passage() -> void:
	var w := world(&"ghosts", 2)
	var r = w.realm
	var gh: Bystander = r.ghost
	check(gh != null and gh.needs_help, "a hungry ghost waits")
	_only(w, [gh])
	w.player.pos = gh.pos + Vector2(1.2, 0)
	face(w, gh)
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(r.opened, "tending the hungry ghost opens the side passage")
	eq(r.exit_kind, "generosity", "by generosity")
	check(Game.ledger.any(func(e): return e.get("kind", "") == "give"), "the gift is witnessed")
	w.player.pos = w.level.markers("g")[0]
	w.tick(InputFrame.new())
	check(w.ended, "walk through")
	eq(String(w.end_info.get("exit", "")), "generosity", "exit named generosity")
	w.teardown()

func test_give_a_pickup() -> void:
	var w := world(&"ghosts", 2)
	var r = w.realm
	var gh: Bystander = r.ghost
	_only(w, [gh])
	var line := open_line(w, 1)
	w.player.pos = line[0]
	var pk: Entity = r._make("pickup", {"pos": line[1], "slot": -1})
	pk.pos = line[1]
	w.spawn(pk)
	face(w, pk)
	var max_before: float = w.player.max_hp
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(r.carrying, "interact picks the pickup up")
	eq(w.player.max_hp, max_before, "carrying costs nothing")
	var gave := []
	Bus.subscribe(&"ghost_given", func(d): gave.append(d["food"]))
	w.player.pos = gh.pos + Vector2(1.2, 0)
	face(w, gh)
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(gave.size() == 1 and gave[0], "the food is given away")
	check(r.opened and not r.carrying, "the passage opens")
	w.teardown()

func test_entry_varies_setup() -> void:
	Game.last_end = {"realm": "hell", "cause": "expired", "exit": "sentence"}
	var w := world(&"ghosts", 2)
	check(w.player.hp > w.player.max_hp * 0.7, "a served term arrives less hungry")
	w.teardown()
	Game.last_end = {"realm": "gods", "cause": "exit"}
	var w2 := world(&"ghosts", 2)
	check(w2.player.hp < w2.player.max_hp * 0.5, "fallen from plenty arrives hungrier")
	w2.teardown()

func test_pursue_breaks_the_hold() -> void:
	var w := world(&"ghosts", 2)
	var r = w.realm
	var e := _figure_in_front(w)
	for i in range(int(2.5 / w.dt)):
		face(w, e)
		w.tick(T.alive_still(w.time))
	run(w, 0.5, InputFrame.make(Vector2(0, 1)))
	for i in range(int(2.0 / w.dt)):
		face(w, e)
		w.tick(T.alive_still(w.time))
	check(not r.opened, "a Pursue in the middle resets the 4 s")
	w.teardown()

func test_figure_sharpens_into_wall_under_pursue() -> void:
	var w := world(&"ghosts", 2)
	var r = w.realm
	_only(w, [])
	var line := open_line(w, 7)
	w.player.pos = line[0]
	var e: Entity = r._make("figure", {"pos": line[1], "slot": -1})
	e.pos = line[1]
	w.spawn(e)
	var levels := {}
	for i in range(int(6.0 / w.dt)):
		face(w, e)
		w.tick(InputFrame.make(Vector2(0, 0.4)) if not e.spent else T.alive_still(w.time))
		levels[e.sprite_level] = true
	check(e.spent, "greedy attention turns it to wall")
	eq(e.sprite_level, 3, "last level is the wall texture")
	check(not e.salient, "spent lure is no longer salient")
	w.teardown()

func test_pickups_lower_max_health() -> void:
	var w := world(&"ghosts", 2)
	var r = w.realm
	_only(w, [])
	var p := w.player
	p.hp = 20.0
	var heals := []
	Bus.subscribe(&"ghost_pickup", func(d): heals.append(float(d["heal"])))
	for i in range(2):
		var e: Entity = r._make("pickup", {"pos": p.pos + Vector2(0.3, 0), "slot": -1})
		w.spawn(e)
		w.tick(InputFrame.new())
	eq(heals.size(), 2, "both pickups eaten")
	check(absf(p.max_hp - 100.0 * 0.9 * 0.9) < 0.01, "each pickup shaves 10%% off max health (%.1f)" % p.max_hp)
	check(heals.size() == 2 and heals[1] < heals[0], "the second heals less")
	check(p.hp <= p.max_hp, "hp capped at the new max")
	w.teardown()

func test_adaptive_temptation() -> void:
	var w := world(&"ghosts", 2)
	var r = w.realm
	var sc: Dictionary = r.scores()
	sc.clear()
	sc["passage"] = 15.0
	sc["beyond"] = 15.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var n := {}
	for i in range(1000):
		var a: String = r.draw_archetype(rng)
		n[a] = int(n.get(a, 0)) + 1
	check(int(n.get("archway", 0)) > 700, "the pursued archetype dominates (%s)" % str(n))
	check(int(n.get("figure", 0)) + int(n.get("pickup", 0)) > 80, "exploration keeps the others (%s)" % str(n))
	w.teardown()
	# dwelling feeds the score
	var w2 := world(&"ghosts", 2)
	var r2 = w2.realm
	r2.scores().clear()
	var e := _figure_in_front(w2)
	for i in range(60):
		face(w2, e)
		w2.tick(T.alive_still(w2.time))
	check(float(r2.scores().get("figure", 0.0)) > 0.0, "dwell raises the figure tags")
	w2.teardown()

func test_content_toggle() -> void:
	Tuning.set_override("accessibility.figure_lures", false)
	var w := world(&"ghosts", 2)
	var a: Array = w.realm.archetypes()
	check(not a.has("figure"), "no figure lures")
	check(a.has("glint") and a.size() == 3, "glint stands in (%s)" % str(a))
	for e in w.entities:
		check(e.archetype != &"figure", "none spawned")
	w.teardown()
	Tuning.clear_overrides()
	var w2 := world(&"ghosts", 2)
	check(w2.realm.archetypes().has("figure") and not w2.realm.archetypes().has("glint"), "figures by default")
	w2.teardown()
