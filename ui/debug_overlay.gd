class_name DebugOverlay
extends Label
## The tuning overlay (F1): current stances, karma vector, routing odds,
## director levels, realm lines. Without it this game cannot be tuned.

var w: World

func _ready() -> void:
	position = Vector2(8, 8)
	add_theme_font_size_override("font_size", 13)
	add_theme_color_override("font_shadow_color", Color.BLACK)
	add_theme_constant_override("shadow_offset_x", 1)
	add_theme_constant_override("shadow_offset_y", 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = OS.is_debug_build()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("debug_overlay"):
		visible = not visible

func _process(_d: float) -> void:
	if not visible or w == null:
		return
	var L := []
	L.append("%d fps  realm %s  life %d  seed %d  t %.1f" % [Engine.get_frames_per_second(), w.realm_id, Game.life, w.life_seed, w.time])
	L.append("player hp %.0f  pos %s  yaw %.0f  speed %.1f%s" % [w.player.hp, w.player.pos.snapped(Vector2(0.1, 0.1)), rad_to_deg(w.player.yaw), w.player.vel.length(), "  ABSENT" if w.stance.is_absent(w.time) else ""])
	L.append("-- stances")
	var ents := w.entities.filter(func(e): return e.alive and e.salient and w.perception.info.has(e.id))
	ents.sort_custom(func(a, b): return w.perception.info[a.id]["dist"] < w.perception.info[b.id]["dist"])
	for e in ents.slice(0, 8):
		var pi: Dictionary = w.perception.info[e.id]
		L.append("  %-14s %-8s %4.1fs  d %4.1f  a %+4.0f%s" % [e.debug_label(), w.stance.current(e.id), w.stance.held_for(e.id, w.time), pi["dist"], rad_to_deg(pi["angle"]), "  gaze" if pi["in_gaze"] else ""])
	L.append("-- karma   fast / slow")
	for k in Karma.KEYS:
		L.append("  %-14s %.2f / %.2f" % [k, Game.karma.fast[k], Game.karma.slow[k]])
	var gate := bool(Game.gates.get("human", false)) or Router.human_gate_earned(Game.karma)
	var o := Router.odds(Game.karma, gate)
	var parts := []
	for r in o:
		parts.append("%s %.0f%%" % [r, o[r] * 100.0])
	L.append("-- routing (gate %s): %s" % ["open" if gate else "closed", "  ".join(parts)])
	L.append_array(w.director.debug_lines())
	L.append_array(w.sentence.debug_lines())
	L.append_array(w.supply.debug_lines())
	L.append("merit %.1f" % Game.karma.merit)
	L.append_array(w.realm.debug_lines())
	L.append_array(Game.signatures.debug_lines())
	L.append("ledger %d entries" % Game.ledger.size())
	if Game.route_log.size() > 0:
		L.append("last route: " + String(Game.route_log.back()))
	text = "\n".join(L)
