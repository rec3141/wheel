extends Realm
## Between lives. A dark hall with two salient lights:
##  - the white light drifts (lures-style) so holding it needs small look
##    corrections; Hold on it for bardo.hold_seconds opens the clarity
##    interval and the human gate (open_gate), then the routing roll;
##  - the dull smoke-coloured light (Day 2's light from Hell) is closer and
##    inviting like a hearth; Pursue on it hands over to the
##    roll at once, as does Retreat from the white light, or the interval
##    simply closing (bardo.timeout_seconds).
## Contrast is darkness plus a dissonant chord (music events; the audio agent
## builds the sound). Brightness changes are slow and capped: nothing flashes.
## The breath practice is offered at the threshold (a mandala behind the
## start); interact beside it to go, or simply go on.

var white: Lure
var smoky: Lure
var mandala: Entity
var hold := 0.0
var phase := "open"            ## open | clarity | done
var reason := ""
var _clarity_t := 0.0
var _bright := 0.0
var _white_tint := Color.WHITE
var _smoky_tint := Color.WHITE

func setup() -> void:
	var L: Dictionary = data.get("lights", {})
	white = _light(L.get("white", {}), &"white_light", "W", "white")
	smoky = _light(L.get("smoky", {}), &"smoky_light", "S", "smoky")
	_white_tint = white.tint
	_smoky_tint = smoky.tint
	_bright = Tuning.f("bardo.max_brightness", 0.92) * Tuning.f("bardo.start_brightness", 0.85)
	_apply_brightness()
	var returning := bool(Game.flags.get("practice_return", false))
	Game.flags.erase("practice_return")
	var spots := w.level.markers("o")
	if not returning and spots.size() > 0:
		var m: Dictionary = L.get("mandala", {})
		mandala = Entity.new()
		mandala.kind = &"thing"
		mandala.archetype = &"mandala"
		mandala.salient = false
		mandala.sprite = StringName(m.get("sprite", "mandala"))
		mandala.tint = Color(String(m.get("tint", "#c8b8ff")))
		mandala.scale = float(m.get("scale", 0.8))
		mandala.height = float(m.get("height", 0.3))
		mandala.state["glow"] = 1.0
		mandala.pos = spots[0]
		w.spawn(mandala)
	# How you arrive (context.entry.cause: death, expired, exit) colours the first line.
	var entry: Dictionary = context.get("entry", {})
	var cause := String(entry.get("cause", ""))
	var first := line("entry_" + cause) if cause != "" and String(entry.get("from", "")) != "practice_breath" else ""
	if mandala:
		first = (first + "\n" if first != "" else "") + line("offer")
	if first != "":
		Bus.emit(&"hud_message", {"text": first, "seconds": 7.0})
	Bus.emit(&"music", {"state": "bardo", "chord": "dissonant", "entry": cause, "volume": Tuning.f("bardo.music_volume", 0.6), "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "bardo_chord", "text": "a dissonant chord"})

func _light(spec: Dictionary, arch: StringName, marker: String, key: String) -> Lure:
	var l := Lure.new()
	l.kind = &"light"
	l.archetype = arch
	l.sprite = StringName(spec.get("sprite", "lure"))
	l.tint = Color(String(spec.get("tint", "#ffffff")))
	l.scale = float(spec.get("scale", 1.0))
	l.height = float(spec.get("height", 0.3))
	l.state["glow"] = 1.0
	l.dwell_levels = [0.0]
	l.drift_amp = Tuning.f("bardo.%s_drift_amp" % key, 0.8)
	l.drift_hz = Tuning.f("bardo.%s_drift_hz" % key, 0.15)
	l.recede_speed = Tuning.f("bardo.%s_recede" % key, 2.0)
	l.max_recede = Tuning.f("bardo.%s_max_recede" % key, 6.0)
	var spots := w.level.markers(marker)
	l.pos = spots[0] if spots.size() > 0 else w.player.pos + w.player.forward() * 8.0
	w.spawn(l)
	return l

func tick(dt: float, inp: InputFrame) -> void:
	if w.ended or phase == "done":
		return
	var cap := Tuning.f("bardo.max_brightness", 0.92)
	var hold_s := Tuning.f("bardo.hold_seconds", 6.0)
	var sb := Tuning.f("bardo.start_brightness", 0.85)
	var target := cap * (sb + (1.0 - sb) * clampf(hold / hold_s, 0.0, 1.0))
	if phase == "clarity":
		target = cap
	_bright = move_toward(_bright, target, Tuning.f("bardo.brightness_rate", 0.25) * dt)
	_apply_brightness()
	if phase == "clarity":
		_clarity_t += dt
		var cl := Tuning.f("bardo.clarity_seconds", 5.0)
		smoky.alpha = clampf(1.0 - _clarity_t / cl, 0.0, 1.0)
		white.scale = lerpf(white.scale, float(data.get("lights", {}).get("white", {}).get("scale", 1.3)) * Tuning.f("bardo.clarity_scale", 1.6), clampf(dt / cl, 0.0, 1.0))
		if _clarity_t >= cl:
			_route("held the white light")
		return
	# phase == "open"
	if mandala and inp.interact_pressed and w.player.pos.distance_to(mandala.pos) <= Tuning.f("bardo.offer_range", 3.0):
		phase = "done"
		reason = "breath practice"
		exit_to(&"practice_breath")
		return
	var st_w: StringName = w.stance.current(white.id)
	if st_w == StanceClassifier.HOLD:
		hold += dt
	else:
		hold = maxf(0.0, hold - dt * Tuning.f("bardo.hold_decay", 0.5))
	if hold >= hold_s:
		_open_clarity()
	elif w.stance.current(smoky.id) == StanceClassifier.PURSUE and w.stance.held_for(smoky.id, w.time) >= Tuning.f("bardo.pursue_seconds", 1.0):
		_route("pursued the smoky light")
	elif st_w == StanceClassifier.RETREAT and w.stance.held_for(white.id, w.time) >= Tuning.f("bardo.retreat_seconds", 0.6):
		_route("turned from the white light")
	elif w.time >= Tuning.f("bardo.timeout_seconds", 49.0):
		_route("the interval closed")

func _apply_brightness() -> void:
	white.tint = Color(_white_tint.r * _bright, _white_tint.g * _bright, _white_tint.b * _bright)
	var wb := minf(_bright, Tuning.f("bardo.max_brightness", 0.92) * 0.8)
	smoky.tint = Color(_smoky_tint.r * wb, _smoky_tint.g * wb, _smoky_tint.b * wb)

func _open_clarity() -> void:
	phase = "clarity"
	_clarity_t = 0.0
	smoky.salient = false
	Bus.emit(&"open_gate", {"gate": "human", "realm": w.realm_id})
	w.witness("first", "you held the white light")
	Bus.emit(&"music", {"state": "bardo_clarity", "chord": "resolved", "volume": Tuning.f("bardo.music_volume", 0.6), "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "bardo_clarity", "text": "the chord resolves"})
	Bus.emit(&"hud_message", {"text": line("clarity"), "seconds": 5.0})

## Hand over to the routing roll. Game logs the "why this realm" line.
func _route(why: String) -> void:
	phase = "done"
	reason = why
	var next := Game.route_now(w.rng)
	Bus.emit(&"music", {"state": "bardo_fade", "volume": 0.0, "realm": w.realm_id})
	exit_to(next, {"bardo": why})

func line(key: String) -> String:
	return RealmText.line(data, key)

func debug_lines() -> Array:
	var L := ["bardo: %s  hold %.1f/%.1f  t %.0f/%.0f%s" % [phase, hold, Tuning.f("bardo.hold_seconds", 6.0),
		w.time, Tuning.f("bardo.timeout_seconds", 49.0), ("  (" + reason + ")") if reason != "" else ""]]
	for line in Game.route_log.slice(maxi(0, Game.route_log.size() - 3)):
		L.append("  route: " + String(line))
	return L
