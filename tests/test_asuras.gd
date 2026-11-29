extends T
## Asuras: surrender, the calm exit, bonds, rank, the rival, the board.

func _soldiers(w: World) -> Array:
	return w.realm.soldiers()

func _surrender(w: World):
	var r = w.realm
	r.activate()
	var s := _soldiers(w)
	s[0].hit(w, 99.0)
	s[1].hit(w, 99.0)
	w.tick(T.alive_still(w.time))
	return r.surrendered

func test_level_builds() -> void:
	var w := world(&"asuras")
	var g := w.level.grid
	var reach := g.reachable_set(g.cell_of(w.player.pos))
	for gp in w.level.markers("g"):
		check(reach.has(g.cell_of(gp)), "exit reachable through the door")
	eq(_soldiers(w).size(), 3, "three soldiers")
	check(w.realm.bystander != null and w.realm.rival != null, "bystander and rival")
	w.teardown()

func test_last_soldier_surrenders() -> void:
	var w := world(&"asuras")
	var events := []
	Bus.subscribe(&"surrender", func(d): events.append(d))
	var s = _surrender(w)
	check(s != null, "the last one surrenders")
	eq(events.size(), 1, "surrender event")
	eq(String(s.sprite), "asura_soldier_surrender", "lowered posture")
	check(s.lures, "a fleeing soldier reads as something receding")
	var before: Vector2 = s.pos
	run(w, 1.0, T.alive_still)
	check(s.pos.distance_to(before) > 0.5 or s.vel.length() < 0.01, "it retreats")
	w.teardown()

func test_surrender_and_calm_opens_door() -> void:
	var w := world(&"asuras")
	var r = w.realm
	_surrender(w)
	run(w, 4.0, T.alive_still)
	check(not r.door_open, "not before 5 s")
	run(w, 1.2, T.alive_still)
	check(r.door_open, "bystander alive + 5 s without Attack opens the door")
	var g := w.level.grid
	var opened := 0
	for c in g.doors:
		if g.doors[c]:
			opened += 1
	check(opened > 0, "door cells open")
	w.player.pos = w.level.markers("g")[0]
	w.tick(InputFrame.new())
	check(w.ended, "walking through ends the life")
	eq(String(w.end_info.get("exit", "")), "door", "exit named")
	w.teardown()

func test_attack_on_surrendered_adds_pip_and_rank() -> void:
	var w := world(&"asuras")
	var r = w.realm
	var s = _surrender(w)
	s.active = false   # hold it still for the shot
	var line := open_line(w, 2)
	w.player.pos = line[0]
	s.pos = line[1]
	face(w, s)
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, true))
	eq(r.pips, 1, "Attack on the surrendered soldier adds a bond pip")
	check(not s.alive, "and it dies")
	eq(r.rank, 2, "fighting on raises rank")
	eq(r.soldiers(r.wave).size(), r.wave_size(r.wave), "another, bigger wave (Fibonacci)")
	eq(r.wave_size(2), 5, "wave 2 has F(5) = 5 soldiers")
	check(r.surrendered == null, "the surrender is gone")
	w.teardown()

func test_pursue_fleeing_adds_pip_protect_removes() -> void:
	var w := world(&"asuras")
	var r = w.realm
	var s = _surrender(w)
	s.active = false
	var line := open_line(w, 5)
	w.player.pos = line[0]
	s.pos = line[1]
	face(w, s)
	run(w, 0.6, InputFrame.make(Vector2(0, 1)))
	eq(r.pips, 1, "Pursue on a fleeing soldier adds a pip")
	# protect the bystander
	var b: Bystander = r.bystander
	b.set_need(true)
	w.player.pos = b.pos + Vector2(1.0, 0)
	face(w, b)
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	eq(r.pips, 0, "protecting removes one")
	w.teardown()

func test_no_fight_bystander_dies() -> void:
	var w := world(&"asuras")
	var r = w.realm
	r.activate()
	run(w, 30.0, T.alive_still)
	check(not r.bystander.alive, "refusing to fight lets the bystander die")
	check(r.surrendered == null and not r.door_open, "no surrender, no door")
	w.teardown()

func test_rival_one_ahead_and_board() -> void:
	# a past life with two kills
	var w0 := world(&"sandbox")
	Bus.emit(&"killed", {"id": 1, "kind": "pursuer", "archetype": "demon", "realm": "sandbox"})
	Bus.emit(&"killed", {"id": 2, "kind": "pursuer", "archetype": "demon", "realm": "sandbox"})
	w0.teardown()
	var w := world(&"asuras")
	var r = w.realm
	var rows: Array = r.leaderboard()
	check(rows.any(func(x): return x.get("kills", 0) == 2 and not x.has("current") and not x.has("rival")), "past life on the board (%s)" % str(rows))
	eq(r.rival_kills(), 1, "rival starts one ahead")
	var bursts := []
	Bus.subscribe(&"rival_burst", func(d): bursts.append(d))
	r.activate()
	_soldiers(w)[0].hit(w, 99.0)
	eq(r.kills, 1, "kill counted")
	eq(r.rival_kills(), 2, "rival still one ahead")
	check(bursts.size() == 1 and bursts[0]["signature"] == "panic_spray", "rival answers with the panic spray")
	var shots := []
	Bus.subscribe(&"rival_shot", func(d): shots.append(d))
	run(w, 1.0, T.alive_still)
	check(shots.size() >= 3, "rival fires the burst (%d shots)" % shots.size())
	var hd: Dictionary = r.hud_data()
	eq(int(hd["pips_max"]), 5, "five pips on the HUD")
	check(hd["board"].size() >= 3, "board rows for the HUD")
	w.teardown()
