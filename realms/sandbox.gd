extends Realm
## Chassis test realm. One pursuer, one lure, one bystander in need.
## Hold dissolves the pursuer; reaching the gate marker ends the life.

func setup() -> void:
	var lm := w.level.markers("m")
	if lm.size() > 0:
		var p := Pursuer.new()
		p.pos = lm[lm.size() - 1]
		w.spawn(p)
	var ll := w.level.markers("l")
	if ll.size() > 0:
		var l := Lure.new()
		l.pos = ll[0]
		w.spawn(l)
	var lb := w.level.markers("b")
	if lb.size() > 0:
		var b := Bystander.new()
		b.pos = lb[0]
		b.set_need(true)
		w.spawn(b)
	Bus.subscribe(&"strike", _on_strike)

func _on_strike(d: Dictionary) -> void:
	var st: StringName = w.stance.majority(d["id"], w.time)
	if st in [StanceClassifier.ATTACK, StanceClassifier.CHARGE, StanceClassifier.RETREAT]:
		w.damage_player(d["damage"], d["id"])

func tick(_dt: float, inp: InputFrame) -> void:
	if inp.action_pressed:
		# hitscan: the nearest pursuer within the fire cone takes the shot
		for e in w.of_kind(&"pursuer"):
			if w.stance.current(e.id) == StanceClassifier.ATTACK:
				e.hit(w, 1.0)
				break
	for g in w.level.markers("g"):
		if w.player.pos.distance_to(g) < 1.0:
			exit_to(&"sandbox")
