extends T
## Bardo, routing hand-over, breath practice, save/load.

func _bardo() -> World:
	return world(&"bardo", 21)

func test_hold_white_light_opens_gate() -> void:
	var w := _bardo()
	var white: Entity = w.realm.white
	var opened := [false]
	Bus.subscribe(&"open_gate", func(d): opened[0] = d.get("gate", "") == "human")
	for i in range(int(20.0 / w.dt)):
		if w.ended:
			break
		if white.alive:
			face(w, white)
		w.tick(T.alive_still(w.time))
	check(opened[0], "holding the white light opens the human gate")
	check(w.ended, "the bardo hands over after the clarity interval")
	check(Game.last_route.get("odds", {}).has("humans"), "the routing after the white light includes humans")
	check(w.end_info.has("next"), "the bardo names the next realm")
	check(Game.ledger.any(func(e): return String(e.get("text", "")).contains("white light")), "white light held is witnessed")
	check(Game.route_log.size() == 1, "one why-this-realm line per routing")
	check(not Game.gates.get("human", false), "the gate is spent by the roll")
	w.teardown()

func test_hold_needs_six_seconds() -> void:
	var w := _bardo()
	var white: Entity = w.realm.white
	for i in range(int(4.0 / w.dt)):
		face(w, white)
		w.tick(T.alive_still(w.time))
	check(not w.ended and w.realm.phase == "open", "four seconds of Hold is not yet clarity")
	w.teardown()

func test_pursue_smoky_light_routes_without_gate() -> void:
	var w := _bardo()
	var smoky: Entity = w.realm.smoky
	var opened := [false]
	Bus.subscribe(&"open_gate", func(_d): opened[0] = true)
	for i in range(int(6.0 / w.dt)):
		if w.ended:
			break
		face(w, smoky)
		w.tick(InputFrame.make(Vector2(0, 1)))
	check(w.ended, "pursuing the smoky light hands over to the roll")
	check(not opened[0], "no gate from the smoky light")
	check(not Game.last_route.get("odds", {}).has("humans"), "no human birth without the gate")
	eq(w.realm.reason, "pursued the smoky light", "reason logged")
	w.teardown()

func test_retreat_from_white_routes() -> void:
	var w := _bardo()
	var white: Entity = w.realm.white
	face(w, white)
	run(w, 3.0, InputFrame.make(Vector2(0, -1)))
	check(w.ended, "retreating from the white light hands over to the roll")
	eq(w.realm.reason, "turned from the white light", "reason logged")
	w.teardown()

func test_timeout_routes() -> void:
	Tuning.set_override("bardo.timeout_seconds", 2.0)
	var w := _bardo()
	run(w, 3.0, InputFrame.new())
	check(w.ended, "the interval closes on its own")
	w.teardown()

func test_flow_between_lives() -> void:
	Game.begin_life(&"hell")
	eq(Game.after_life({"realm": &"hell", "cause": "death"}), &"bardo", "any life goes to the bardo")
	Game.begin_life(&"bardo")
	var nxt := Game.after_life({"realm": &"bardo", "cause": "exit"})
	check(nxt != &"" and nxt != &"bardo", "the bardo without a next still rolls")
	Game.begin_life(&"humans")
	eq(Game.after_life({"realm": &"humans", "cause": "exit", "next": "finale"}), &"finale", "humans exit to the finale")
	Game.begin_life(&"finale")
	eq(Game.after_life({"realm": &"finale", "cause": "finale"}), &"", "the finale ends the run")

func test_bardo_is_not_a_life_for_slow_karma() -> void:
	Game.karma.fast["aversion"] = 0.5
	Game.begin_life(&"bardo")
	Game.after_life({"realm": &"bardo", "cause": "exit", "next": "hell"})
	eq(Game.karma.slow["aversion"], 0.0, "the bardo does not fold into the slow average")
	Game.begin_life(&"hell")
	Game.after_life({"realm": &"hell", "cause": "death"})
	check(Game.karma.slow["aversion"] > 0.0, "a real life does")

func test_practice_offered_and_skippable() -> void:
	var w := _bardo()
	check(w.realm.mandala != null, "the mandala is offered at the threshold")
	w.player.pos = w.realm.mandala.pos + Vector2(1.5, 0)
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(w.ended, "interact beside the mandala goes to practice")
	eq(w.end_info.get("next", ""), &"practice_breath", "to the breath practice")
	w.teardown()
	Game.flags["practice_return"] = true
	var w2 := _bardo()
	check(w2.realm.mandala == null, "not offered again on the way back")
	w2.teardown()

func test_practice_emits_no_karma() -> void:
	Game.karma.fast["craving"] = 0.4
	Game.karma.fast["responsiveness"] = 0.2
	var before := Game.karma.to_dict()
	var w := world(&"practice_breath", 5)
	var stances := [0]
	Bus.subscribe(&"stance", func(_d): stances[0] += 1)
	# breathe along with the mandala, then leave
	run(w, 20.0, func(t):
		var f := InputFrame.make(Vector2.ZERO, 0.003 * sin(t * 3.0))
		f.action = fmod(t, 8.0) < 4.0
		f.trigger = 1.0 if f.action else 0.0
		return f)
	# events that would push karma anywhere else
	Bus.emit(&"tend", {"id": 1, "kind": "bystander", "archetype": "messenger", "realm": "practice_breath"})
	Bus.emit(&"responsive", {"id": 1, "label": "x", "realm": "practice_breath"})
	check(w.realm.together > 0.0, "the breath can follow the mandala")
	w.tick(InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(w.ended, "interact leaves the practice")
	var nxt := Game.after_life(w.end_info)
	eq(nxt, &"bardo", "back to the bardo")
	eq(stances[0], 0, "nothing in the practice makes stance events")
	eq(Game.karma.to_dict(), before, "the practice leaves the karma vector untouched")
	check(Game.flags.get("practice_return", false), "the bardo will not offer it again")
	w.teardown()

func test_save_load_roundtrip() -> void:
	var old_path := Game.save_path
	Game.save_path = "user://test_wheel_save.json"
	Game.begin_life(&"hell")
	Game.karma.push("aversion", 1.0)
	Game.karma.slow["craving"] = 0.25
	Bus.emit(&"ledger_write", {"kind": "tend", "text": "you helped", "realm": "hell"})
	Bus.emit(&"open_gate", {"gate": "human"})
	Game.flags["secret_door"] = true
	Game.after_life({"realm": &"hell", "cause": "death"})
	var ctx := Game.begin_life(&"bardo")        # checkpoint: the start of this life
	var life: int = ctx["life"]
	var seed_value := Game.life_seed()
	var karma := Game.karma.to_dict()
	Game.karma.push("craving", 1.0)             # mid-life changes are not saved
	Game.save()
	var text := FileAccess.get_file_as_string(Game.save_path)
	Game.new_run(999)
	var resume := Game.load_save()
	eq(resume, &"bardo", "resumes in the realm it was quit in")
	Game.begin_life(resume)
	eq(Game.life, life, "same life number")
	eq(Game.life_seed(), seed_value, "same seed")
	check(_same_karma(Game.karma.to_dict(), karma), "karma vector (fast, slow, merit) round-trips")
	# Only the realm and the karma vector survive quitting.
	eq(Game.ledger.size(), 0, "the ledger is not saved")
	check(not Game.gates.get("human", false), "gates are not saved")
	check(not Game.flags.get("secret_door", false), "flags are not saved")
	check(not text.contains("ledger") and not text.contains("persist"), "the file holds only realm and karma")
	Game.clear_save()
	check(not Game.has_save(), "save cleared")
	Game.save_path = old_path

func test_frustration_bookkeeping() -> void:
	Game.begin_life(&"sandbox")
	Game.after_life({"realm": &"sandbox", "cause": "death"})
	var lvl := Game.frustration_level(&"sandbox")
	Game.begin_life(&"sandbox")
	Game.after_life({"realm": &"sandbox", "cause": "death"})
	eq(Game.frustration_level(&"sandbox"), mini(3, lvl + 1), "a life with nothing new raises frustration")
	Game.begin_life(&"sandbox")
	Bus.emit(&"brand_new_event_for_test", {})
	Game.after_life({"realm": &"sandbox", "cause": "death"})
	eq(Game.frustration_level(&"sandbox"), 0, "a discovery drops it")

## Retry after death: merit, escalating cost, karma, and letting go.
func test_retry_spends_merit_and_sinks_karma() -> void:
	var death := {"realm": &"sandbox", "cause": "death"}
	var ctx := Game.begin_life(&"sandbox")
	var seed_value := Game.life_seed()
	Game.karma.merit = 5.0
	var rep_before: float = Game.karma.fast["repetition"]
	var events := []
	Bus.subscribe(&"retry", func(d): events.append(d))
	eq(Game.retry_options(death), ["return", "let_go"], "Return is offered with merit")
	var cost1 := Game.retry_cost()
	eq(Game.retry(death), &"sandbox", "a retry restarts the same realm")
	check(absf(Game.karma.merit - (5.0 - cost1)) < 1e-6, "a retry spends merit")
	check(Game.karma.fast["repetition"] > rep_before, "a retry pushes repetition")
	eq(events.size(), 1, "retry event")
	eq(int(events[0]["tries"]), 1, "tries counted")
	var ctx2 := Game.begin_life(&"sandbox")
	eq(ctx2["life"], ctx["life"], "same life number")
	eq(Game.life_seed(), seed_value, "same seed")
	var cost2 := Game.retry_cost()
	eq(cost2, cost1, "the second retry costs the same (Fibonacci 1, 1, ...)")
	Game.retry(death)
	check(absf(Game.karma.merit - (5.0 - cost1 - cost2)) < 1e-6, "the second retry spends its cost")
	check(Game.retry_cost() > cost2, "the third retry costs more")

func test_retry_needs_merit() -> void:
	Game.begin_life(&"sandbox")
	Game.karma.merit = 0.0
	var death := {"realm": &"sandbox", "cause": "death"}
	eq(Game.retry_options(death), ["let_go"], "no merit, no Return")
	eq(Game.retry(death), &"", "a retry without merit is refused")
	eq(Game.retry_options({"realm": &"sandbox", "cause": "expired"}), [], "no choice when the sentence is served")
	Game.begin_life(&"bardo")
	Game.karma.merit = 99.0
	eq(Game.retry_options({"realm": &"bardo", "cause": "death"}), [], "no retry from the bardo")

func test_let_go_goes_to_bardo_and_resets_cost() -> void:
	Game.begin_life(&"sandbox")
	Game.karma.merit = 10.0
	var death := {"realm": &"sandbox", "cause": "death"}
	var base := Game.retry_cost()
	Game.retry(death)
	Game.begin_life(&"sandbox")
	eq(Game.after_life(death), &"bardo", "Let go goes to the bardo")
	eq(Game.retry_cost(), base, "letting go resets the escalation")

func test_merit_earned_through_karma_tables() -> void:
	var w := world(&"sandbox", 7)
	var before := Game.karma.merit
	Bus.emit(&"tend", {"id": 1, "kind": "bystander", "archetype": "messenger", "realm": "sandbox"})
	check(Game.karma.merit > before, "tending earns merit")
	check(Game.karma.to_dict().has("merit"), "merit is part of the saved vector")
	w.teardown()

static func _same_karma(a: Dictionary, b: Dictionary) -> bool:
	if absf(float(a.get("merit", 0.0)) - float(b.get("merit", 0.0))) > 1e-9:
		return false
	for part in ["fast", "slow"]:
		for k in Karma.KEYS:
			if absf(float(a[part][k]) - float(b[part][k])) > 1e-9:
				return false
	return true
