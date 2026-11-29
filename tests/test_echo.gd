extends T
## Echo clips: landmark-local coordinates, saving on ledger writes and death,
## playback in a later life, pruning, persistence, play_clip.

func test_local_round_trip() -> void:
	var w := world()
	var lv := w.level
	var n := lv.chunk_n
	var authored := ["########", "#......#", "#.....x#", "#......#", "#......#", "#......#", "#......#", "########"]
	for rot in range(4):
		var slot := {"at": Vector2i(1, 1), "rot": rot}
		# a point survives world -> local -> world
		var p := Vector2(21.3, 19.7)
		var l := EchoStore.to_local(lv, slot, p, 0.4)
		var back := EchoStore.to_world(lv, slot, l[0], l[1])
		check((back[0] as Vector2).distance_to(p) < 1e-4, "round trip pos rot %d" % rot)
		check(absf(wrapf(float(back[1]) - 0.4, -PI, PI)) < 1e-4, "round trip yaw rot %d" % rot)
		# local coordinates follow the chunk's own rotation (Level.rotate_rows)
		var rows := Level.rotate_rows(authored, rot)
		var placed := Vector2i(-1, -1)
		for y in range(n):
			for x in range(n):
				if String(rows[y])[x] == "x":
					placed = Vector2i(x, y)
		var cs := lv.grid.cell_size
		var local_x := (Vector2(6, 2) + Vector2(0.5, 0.5) - Vector2.ONE * n * 0.5) * cs
		var want := lv.grid.center(lv.origin(slot) + placed)
		var got: Vector2 = EchoStore.to_world(lv, slot, local_x, 0.0)[0]
		check(got.distance_to(want) < 1e-3, "rotated marker maps to its placed cell rot %d (got %s want %s)" % [rot, got, want])
	w.teardown()

func _walk(t: float) -> InputFrame:
	return InputFrame.make(Vector2(0.0, 0.6 if int(t) % 2 == 0 else -0.6), 0.01)

func test_ledger_write_saves_clip_and_replays_next_life() -> void:
	var w := world()
	clear(w)
	run(w, 2.0, _walk)
	check(w.current_slot().get("landmark", false), "player starts in a landmark")
	var at := w.player.pos
	w.witness("first", "a turning point")
	var entry: Dictionary = Game.ledger[Game.ledger.size() - 1]
	check(entry.has("clip"), "ledger entry references a clip")
	var c := Game.echoes.clip(int(entry.get("clip", -1)))
	check(not c.is_empty(), "clip stored")
	check(c.get("frames", []).size() >= 30, "about 2 s of frames at 20 Hz")
	var last: Array = c["frames"][c["frames"].size() - 1]
	var slot := w.current_slot()
	var wp: Vector2 = EchoStore.to_world(w.level, slot, Vector2(last[0], last[1]), last[2])[0]
	check(wp.distance_to(at) < 0.3, "frames are landmark-local and map back")
	w.teardown()
	var w2 := world()
	w2.tick(InputFrame.new())
	var echoes := w2.entities.filter(func(e): return e.alive and e.kind == &"echo")
	eq(echoes.size(), 1, "an echo replays in the same landmark next life")
	if echoes.size() > 0:
		var e = echoes[0]
		check((e.frames[e.frames.size() - 1][0] as Vector2).distance_to(at) < 0.3, "echo ends where the player stood")
		run(w2, 1.0, null)
		check(e.alive, "echo still playing")
	w2.teardown()

func test_not_saved_outside_landmark() -> void:
	var w := world()
	clear(w)
	# put the player in a filler slot
	for s in w.level.slots:
		if not s["landmark"]:
			for cell in s["cells"]:
				if not w.level.grid.blocks(cell):
					w.player.pos = w.level.grid.center(cell)
					break
			break
	run(w, 1.0, InputFrame.new())
	eq(Game.echoes.save_clip(w, "test"), 0, "no clip outside landmarks")
	w.teardown()

func test_death_saves_clip() -> void:
	var w := world()
	clear(w)
	run(w, 1.0, _walk)
	var n := Game.echoes.clips.size()
	w.damage_player(9999.0)
	w.tick(InputFrame.new())
	check(w.ended, "life ended")
	eq(Game.echoes.clips.size(), n + 1, "death in a landmark saves a clip")
	eq(String(Game.echoes.clips[Game.echoes.clips.size() - 1]["cause"]), "death", "cause recorded")
	w.teardown()

func test_prune_keeps_referenced() -> void:
	Tuning.set_override("recorder.max_clips", 3)
	var w := world()
	clear(w)
	run(w, 1.0, _walk)
	w.witness("first", "kept")
	var kept := int(Game.ledger[Game.ledger.size() - 1]["clip"])
	var ids := []
	for i in range(4):
		ids.append(Game.echoes.save_clip(w, "t", Game.ledger))
	eq(Game.echoes.clips.size(), 3, "capped at max_clips")
	check(not Game.echoes.clip(kept).is_empty(), "clip a ledger entry points to survives")
	check(Game.echoes.clip(ids[0]).is_empty() and Game.echoes.clip(ids[1]).is_empty(), "oldest unreferenced dropped")
	check(not Game.echoes.clip(ids[3]).is_empty(), "newest kept")
	w.teardown()

func test_play_clip() -> void:
	var w := world()
	clear(w)
	run(w, 1.0, _walk)
	var id := Game.echoes.save_clip(w, "t")
	Bus.emit(&"play_clip", {"clip": id})
	var echoes := w.entities.filter(func(e): return e.alive and e.kind == &"echo")
	eq(echoes.size(), 1, "play_clip spawns the silhouette")
	w.teardown()
