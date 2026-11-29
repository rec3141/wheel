extends T
## Gods: the stillness melt, the century counter, the merit clock and the
## fall to Hell, the descend exit, the garland gaze.

func _log(names: Array) -> Array:
	var out := []
	for n in names:
		Bus.subscribe(n, func(d): out.append([String(n), d]))
	return out

func _find(log: Array, name: String) -> Array:
	return log.filter(func(e): return e[0] == name)

## A short merit clock whether or not Karma carries a merit stock.
func _short_clock(seconds: float) -> void:
	for k in ["gods.merit_seconds", "gods.merit_min_seconds", "gods.merit_max_seconds"]:
		Tuning.set_override(k, seconds)

func _ledger_has(kind: String) -> bool:
	for e in Game.ledger:
		if e.get("kind", "") == kind:
			return true
	return false

func test_garden_shape() -> void:
	var w := world(&"gods")
	eq(w.level.slots.size(), 1, "one garden room")
	eq(w.of_kind(&"pursuer").size(), 0, "no enemies")
	check(w.realm.garland != null and w.realm.garland.salient, "garland is a salient")
	check(w.realm.descent != null, "descend point placed")
	var g := w.level.grid
	check(g.reachable_set(g.cell_of(w.player.pos)).has(g.cell_of(w.realm.descent.pos)), "descent reachable")
	w.teardown()

func test_stillness_melts_in_three_stages() -> void:
	for k in ["gods.merit_seconds", "gods.merit_min_seconds"]:
		Tuning.set_override(k, 400.0)   # the clock must outlast the melt here
	var w := world(&"gods")
	var log := _log([&"melt", &"melt_stage"])
	run(w, 20.0, T.alive_still)
	var r = w.realm
	check(r.melt_stage >= 1 and r.melt_stage < 3, "partway after 20 s (stage %d)" % r.melt_stage)
	run(w, 41.0, T.alive_still)
	check(r.melt >= 0.99, "fully melted after ~60 s still (%.2f)" % r.melt)
	eq(r.melt_stage, 3, "third stage")
	var stages := _find(log, "melt_stage").map(func(e): return e[1]["stage"])
	eq(stages, [1, 2, 3], "stages rise in order")
	var last: Dictionary = _find(log, "melt").back()[1]
	eq(last["stage"], 3, "melt event carries the stage")
	check(float(last["amount"]) >= 0.99, "melt event carries the amount")
	check(r.centuries > 100.0, "centuries climb faster when melted (%.0f)" % r.centuries)
	eq(r.hud_lines()[0], "century %d" % (int(r.centuries) + 1), "HUD counter")
	# moving brings the world back
	var strafe := func(t): return InputFrame.make(Vector2(1.0 if int(t * 2) % 2 == 0 else -1.0, 0))
	run(w, 6.0, strafe)
	check(r.melt < 0.75, "moving thaws the melt (%.2f)" % r.melt)
	w.teardown()

func test_moving_does_not_melt() -> void:
	var w := world(&"gods")
	var strafe := func(t): return InputFrame.make(Vector2(1.0 if int(t * 2) % 2 == 0 else -1.0, 0))
	run(w, 20.0, strafe)
	eq(w.realm.melt_stage, 0, "no melt while moving")
	w.teardown()

func test_merit_clock_falls_to_hell() -> void:
	_short_clock(2.0)
	var w := world(&"gods")
	var log := _log([&"fall", &"light", &"garland_wilt", &"cue"])
	run(w, 1.0, T.alive_still)
	var r = w.realm
	check(r.light_level < 1.0 and r.light_level > Tuning.f("gods.light_min", 0.25), "light fading")
	check(r.garland.sprite_level >= 1, "garland wilting")
	run(w, 6.0, T.alive_still)
	check(w.ended, "merit spent ends the life")
	eq(w.end_info.get("next", ""), "hell", "next life is Hell")
	eq(w.end_info.get("exit", ""), "merit_spent", "exit named merit_spent")
	var colors := _find(log, "fall").map(func(e): return e[1]["color"])
	eq(colors, ["#ffffff", "#000000", "#ffffff", "#ff0000"], "white, black, white, red")
	check(_find(log, "light").size() > 3, "light events")
	check(_find(log, "garland_wilt").size() >= 3, "garland wilts in steps")
	check(_find(log, "cue").size() >= 1, "decay has a visual twin")
	eq(Game.after_life(w.end_info), &"hell", "Game routes to Hell")
	w.teardown()

func test_fall_tint_is_gentle() -> void:
	_short_clock(0.5)
	var w := world(&"gods")
	var prev: Color = w.realm.screen_tint
	var max_step := 0.0
	for i in range(400):
		if w.ended:
			break
		w.tick(InputFrame.new())
		var c: Color = w.realm.screen_tint
		var la := prev.get_luminance() * prev.a
		var lb := c.get_luminance() * c.a
		max_step = maxf(max_step, absf(lb - la))
		prev = c
	check(w.ended, "fell")
	check(max_step <= Tuning.f("safety.max_luma_step", 0.12) + 1e-3, "fall flashes ramp (max step %.3f)" % max_step)

func test_descend_opens_gate() -> void:
	var w := world(&"gods")
	var log := _log([&"open_gate"])
	var d: Entity = w.realm.descent
	var to := d.pos - w.player.pos
	w.player.yaw = atan2(to.y, to.x)
	for i in range(600):
		if w.ended:
			break
		var dd: Vector2 = w.realm.descent.pos - w.player.pos
		w.player.yaw = atan2(dd.y, dd.x)
		w.tick(InputFrame.make(Vector2(0, 1)))
	check(w.ended, "walking onto the descend point ends the life")
	eq(_find(log, "open_gate").size(), 1, "open_gate emitted")
	eq(_find(log, "open_gate")[0][1].get("gate", ""), "human", "the human gate")
	check(bool(Game.gates.get("human", false)), "Game holds the open gate")
	check(_ledger_has("descent"), "descent written to the ledger")
	check(not w.end_info.has("next"), "goes to the bardo")
	eq(w.end_info.get("exit", ""), "descend", "exit named descend")
	eq(Game.after_life(w.end_info), &"bardo", "Game sends it to the bardo")
	w.teardown()

func test_garland_gaze_writes_entry() -> void:
	var w := world(&"gods")
	var gar: Entity = w.realm.garland
	for i in range(60):    # 1 s: not enough
		face(w, gar)
		w.tick(T.alive_still(w.time))
	check(not _ledger_has("garland"), "1 s of gaze is not enough")
	for i in range(90):
		face(w, gar)
		w.tick(T.alive_still(w.time))
	check(_ledger_has("garland"), "2 s of gaze on the garland writes an entry")
	check(w.realm.garland_seen, "seen")
	w.teardown()

func test_glancing_does_not_count() -> void:
	var w := world(&"gods")
	var gar: Entity = w.realm.garland
	for i in range(300):
		if (i / 30) % 2 == 0:
			face(w, gar)
		else:
			w.player.yaw = w.player.angle_to(gar.pos) + w.player.yaw + PI
		w.tick(T.alive_still(w.time))
	check(not _ledger_has("garland"), "half-second glances never add up to the entry")
	w.teardown()

func test_merit_clock_draws_on_stock() -> void:
	if Game.karma.get("merit") == null:
		return   # stock not on Karma yet: the constant clock is tested above
	Game.karma.set("merit", 0.5)
	var w := world(&"gods")
	var want := clampf(0.5 * Tuning.f("gods.merit_seconds_per_unit", 120.0),
		Tuning.f("gods.merit_min_seconds", 60.0), Tuning.f("gods.merit_max_seconds", 480.0))
	check(absf(w.realm.clock_seconds - want) < 1e-3, "clock from the merit stock")
	run(w, 10.0, T.alive_still)
	check(float(Game.karma.get("merit")) < 0.5, "time in the garden spends merit")
	w.teardown()
