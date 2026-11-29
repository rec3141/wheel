extends T
## Signature detectors and their exaggerated playback.

const OFFS := [0.0, 0.12, -0.06, 0.22, 0.05]

## A scripted burst: a shot every 6 ticks, yawing to each offset first.
func _burst(w: World, offs: Array, step := 6) -> void:
	var yaw0 := w.player.yaw
	for i in range(offs.size()):
		for k in range(step):
			var f := InputFrame.new()
			if k == 0:
				f.look = wrapf(yaw0 + float(offs[i]) - w.player.yaw, -PI, PI)
				f.action = true
				f.action_pressed = true
			w.tick(f)
	run(w, 0.8, T.alive_still)   # burst ends after the gap

func test_panic_spray_detected() -> void:
	var w := world()
	clear(w)
	_burst(w, OFFS)
	var s := Game.signatures
	eq(s.count("panic_spray"), 1, "one blind burst detected")
	var d: Dictionary = s.data["panic_spray"]
	eq(d["offsets"].size(), OFFS.size(), "one offset per shot")
	for i in range(OFFS.size()):
		check(absf(float(d["offsets"][i]) - OFFS[i]) < 1e-3, "offset %d recorded" % i)
	check(absf(float(d["times"][1]) - 0.1) < 0.01, "timing recorded")
	eq(s.count("fire_cadence"), 1, "cadence counted too")
	check(absf(float(s.data["fire_cadence"]["interval"]) - 0.1) < 0.01, "cadence interval")
	w.teardown()

func test_burst_at_something_is_not_panic() -> void:
	var w := world()
	clear(w)
	var line := open_line(w, 3)
	w.player.pos = line[0]
	var e := Entity.new()
	e.pos = line[1]
	w.spawn(e)
	face(w, e)
	_burst(w, [0.0, 0.0, 0.0, 0.0])
	eq(Game.signatures.count("panic_spray"), 0, "aimed burst is not panic spray")
	eq(Game.signatures.count("fire_cadence"), 1, "but it is cadence")
	w.teardown()

func test_panic_spray_replays_exaggerated() -> void:
	var w := world()
	clear(w)
	_burst(w, OFFS)
	var ex := Tuning.f("recorder.exaggerate", 1.25)
	var frames := Game.signatures.frames("panic_spray")
	var yaw := 0.0
	var shots := []
	for f in frames:
		yaw += f.look
		if f.action_pressed:
			shots.append(yaw)
	eq(shots.size(), OFFS.size(), "same number of shots")
	for i in range(mini(shots.size(), OFFS.size())):
		check(absf(shots[i] - OFFS[i] * ex) < 1e-3, "shot %d exaggerated (got %.3f want %.3f)" % [i, shots[i], OFFS[i] * ex])
	w.teardown()
	# fed back through a world, the detector recognises the exaggerated habit
	var w2 := world()
	clear(w2)
	for f in frames:
		w2.tick(f)
	run(w2, 0.8, T.alive_still)
	var d: Dictionary = Game.signatures.data["panic_spray"]
	eq(Game.signatures.count("panic_spray"), 2, "replay is itself a panic spray")
	check(absf(float(d["offsets"][3]) - OFFS[3] * ex) < 1e-3, "replayed template is the exaggerated one")
	w2.teardown()

func test_corner_peek() -> void:
	var w := world()
	clear(w)
	run(w, 0.4, InputFrame.make(Vector2(1, 0)))
	run(w, 0.2, T.alive_still)
	run(w, 0.4, InputFrame.make(Vector2(-1, 0)))
	run(w, 0.3, T.alive_still)
	var s := Game.signatures
	eq(s.count("corner_peek"), 1, "strafe out / back pair detected")
	check(absf(float(s.data["corner_peek"]["out"]) - 0.4) < 0.03, "out duration")
	check(absf(float(s.data["corner_peek"]["pause"]) - 0.2) < 0.03, "pause duration")
	var fr := s.frames("corner_peek")
	var outs := fr.filter(func(f): return f.move.x > 0.5).size()
	check(absf(outs / 60.0 - 0.4 * Tuning.f("recorder.exaggerate", 1.25)) < 0.05, "peek replays longer")
	w.teardown()

func test_favourite_lure_and_route() -> void:
	var w := world()
	clear(w)
	var line := open_line(w, 3)
	w.player.pos = line[0]
	var l := Lure.new()
	l.archetype = &"archway"
	l.drift_amp = 0.0
	l.pos = line[1]
	w.spawn(l)
	face(w, l)
	run(w, 1.0, T.alive_still)
	eq(Game.signatures.behaviour("favourite_lure")["archetype"], "archway", "longest dwell wins")
	w.teardown()
	for i in range(3):
		for c in ["hall", "ring", "cross"]:
			Bus.emit(&"entered_chunk", {"chunk": c, "slot": c, "landmark": false, "realm": "sandbox"})
	var r: Dictionary = Game.signatures.behaviour("favourite_route")
	check(r["route"].size() == 3, "a three-chunk route")
	check(Game.signatures.count("favourite_route") >= 3, "repeated")

func test_signatures_survive_lives_not_runs() -> void:
	var w := world()
	clear(w)
	_burst(w, OFFS)
	w.teardown()
	var w2 := world()
	eq(Game.signatures.count("panic_spray"), 1, "kept across a death, in memory")
	w2.teardown()
	Game.new_run(5)
	eq(Game.signatures.count("panic_spray"), 0, "a new run clears")
