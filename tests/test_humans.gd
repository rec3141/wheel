extends T
## Human realm: layout, loops, sights, the renunciant and the tree.

func test_layout() -> void:
	var w := world(&"humans", 3)
	eq(w.level.slots.size(), 5, "five chunks")
	eq(w.level.grid.width, 24, "24 cells wide")
	eq(w.level.grid.height, 24, "24 cells deep")
	eq(w.realm.inhabitants.size(), 4, "four inhabitants")
	eq(w.realm.sights.size(), 4, "four sights")
	check(w.realm.phone != null, "one phone")
	check(w.realm.renunciant.lures, "the renunciant lures")
	var g := w.level.grid
	var reach := g.reachable_set(g.cell_of(w.player.pos))
	for e in w.entities:
		check(reach.has(g.cell_of(e.pos)), "%s reachable" % e.debug_label())
	w.teardown()

func test_inhabitant_loops_about_four_minutes() -> void:
	var w := world(&"humans", 3)
	for wk in w.realm.inhabitants:
		var t := 0.0
		var prev: Vector2 = wk.route[wk.route.size() - 1][0]
		for r in wk.route:
			t += prev.distance_to(r[0]) / wk.speed + float(r[1])
			prev = r[0]
		check(absf(t - Tuning.f("humans.loop_seconds", 240.0)) < 30.0, "loop lasts about 4 minutes (%.0f s)" % t)
	# they actually walk
	var a: Vector2 = w.realm.inhabitants[0].pos
	run(w, 30.0, T.alive_still)
	check(w.realm.inhabitants[0].pos.distance_to(a) > 1.0 or w.realm.inhabitants[1].pos.distance_to(w.realm.inhabitants[1].route[0][0]) > 0.0, "inhabitants move")
	w.teardown()

## Walk toward `target` along the grid path, facing it when in sight.
static func _toward(w: World, target: Vector2) -> InputFrame:
	var g := w.level.grid
	var aim := target
	if not g.line_of_sight(w.player.pos, target):
		var p := g.path(g.cell_of(w.player.pos), g.cell_of(target))
		if p.size() > 1:
			aim = g.center(p[1])
	var d := aim - w.player.pos
	w.player.yaw = atan2(d.y, d.x)
	return InputFrame.make(Vector2(0, 1))

func test_follow_renunciant_and_sit() -> void:
	var w := world(&"humans", 3)
	var r = w.realm.renunciant
	w.player.pos = r.pos + Vector2(0, -3.0)
	var leads := [false]
	Bus.subscribe(&"renunciant_leads", func(_d): leads[0] = true)
	for i in range(int(40.0 / w.dt)):
		if r.at_tree:
			break
		w.tick(_toward(w, r.pos))
	check(leads[0], "pursuing the renunciant makes them lead")
	check(r.at_tree, "the renunciant reaches the tree")
	var tree: Entity = w.realm.tree
	for i in range(int(10.0 / w.dt)):
		if w.player.pos.distance_to(tree.pos) < 2.0:
			break
		w.tick(_toward(w, tree.pos))
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(w.ended, "interact at the tree sits")
	eq(w.end_info.get("next", ""), &"finale", "the finale begins")
	check(Game.ledger.any(func(e): return String(e.get("text", "")).contains("tree")), "sitting is witnessed")
	eq(Game.after_life(w.end_info), &"finale", "Game hands over to the finale")
	w.teardown()

func test_tree_alone_does_nothing() -> void:
	var w := world(&"humans", 3)
	w.player.pos = w.realm.tree.pos + Vector2(0, -1.5)
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	run(w, 0.5, T.alive_still)
	check(not w.ended, "without following the renunciant, the tree is just a tree")
	check(not w.realm.renunciant.led_once, "the renunciant was never pushed")
	w.teardown()

func test_sights_and_tend() -> void:
	var w := world(&"humans", 3)
	var sick: Entity = w.realm.sights[&"sickness"]
	w.player.pos = sick.pos + Vector2(1.5, 0)
	face(w, sick)
	run(w, 1.5, func(t):
		face(w, sick)
		return T.alive_still(t))
	check(Game.ledger.any(func(e): return String(e.get("text", "")) == "you saw sickness"), "the first look at sickness is witnessed")
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(Game.ledger.any(func(e): return e.get("kind", "") == "tend"), "sitting with the sick is a Tend entry")
	w.teardown()

func test_phone_buzzes() -> void:
	var w := world(&"humans", 3)
	w.player.pos = w.realm.phone.pos + Vector2(-3, 0)
	var buzz := [0]
	Bus.subscribe(&"cue", func(d): buzz[0] += 1 if d.get("name", "") == "phone_buzz" else 0)
	run(w, 20.0, T.alive_still)
	check(buzz[0] >= 1, "the phone buzzes (with a caption)")
	w.teardown()

func test_lifespan_death_routes() -> void:
	Tuning.set_override("humans.lifespan_seconds", 1.0)
	var w := world(&"humans", 3)
	run(w, 1.5, InputFrame.new())
	check(w.ended, "a human life ends")
	eq(w.end_info.get("cause", ""), "death", "by death")
	eq(Game.after_life(w.end_info), &"bardo", "death routes as usual")
	w.teardown()
