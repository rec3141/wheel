extends Realm
## Breath practice. Unscored: the realm JSON sets "practice": true, so Game
## passes nothing from this life to the karma vector, and nothing here is
## salient, so no stance events are made at all.
##
## The mandala opens and closes on a slow breathing phase. The player's
## breath follows the analog trigger; on keyboard, holding a key fills it
## and releasing empties it, at the rate of one half-breath. A ring drawn
## over the mandala shows the player's breath and warms when the two agree.
## Interact leaves; so does the end of practice.breath_cycles breaths.

var mandala: Entity
var ring: Entity
var breath := 0.0
var phase := 0.0
var together := 0.0
var _inhaling := false
var _left := false

func setup() -> void:
	var spots := w.level.markers("o")
	var at: Vector2 = spots[0] if spots.size() > 0 else w.player.pos + w.player.forward() * 4.0
	var m: Dictionary = data.get("mandala", {})
	mandala = _glow(StringName(m.get("sprite", "mandala")), Color(String(m.get("tint", "#c8b8ff"))), at, float(m.get("height", 0.35)))
	var r: Dictionary = data.get("ring", {})
	var toward: Vector2 = (w.player.pos - at).normalized() * 0.15
	ring = _glow(StringName(r.get("sprite", "breath_ring")), Color(String(r.get("tint_apart", "#8aa0c8"))), at + toward, float(r.get("height", 0.35)))
	_update_view()
	Bus.emit(&"hud_message", {"text": String(data.get("text", {}).get("intro", "")), "seconds": 6.0})
	Bus.emit(&"music", {"state": "practice_breath", "volume": 0.4, "realm": w.realm_id})

func _glow(spr: StringName, tint: Color, at: Vector2, h: float) -> Entity:
	var e := Entity.new()
	e.kind = &"thing"
	e.archetype = spr
	e.salient = false
	e.sprite = spr
	e.tint = tint
	e.height = h
	e.state["glow"] = 1.0
	e.pos = at
	return w.spawn(e)

## Mandala phase 0 (closed) .. 1 (open) at sim time t.
static func phase_at(t: float, period: float) -> float:
	return 0.5 - 0.5 * cos(TAU * t / period)

func tick(dt: float, inp: InputFrame) -> void:
	if _left or w.ended:
		return
	var period := maxf(1.0, Tuning.f("practice.breath_period", 8.0))
	phase = phase_at(w.time, period)
	var target := maxf(inp.trigger, 1.0 if inp.action else 0.0)
	var rate := Tuning.f("practice.ramp_scale", 1.25) * 2.0 / period
	breath = move_toward(breath, target, rate * dt)
	if absf(breath - phase) <= Tuning.f("practice.match_tolerance", 0.18):
		together += dt
	var inhaling := fmod(w.time, period) < period * 0.5
	if inhaling != _inhaling:
		_inhaling = inhaling
		Bus.emit(&"cue", {"name": "breath_in" if inhaling else "breath_out", "text": "breathe in" if inhaling else "breathe out"})
	_update_view()
	if inp.interact_pressed or w.time >= period * Tuning.f("practice.breath_cycles", 6):
		_leave()

func _update_view() -> void:
	var base := Tuning.f("practice.mandala_scale", 0.6)
	var amp := Tuning.f("practice.mandala_amp", 0.9)
	mandala.scale = base + amp * phase
	ring.scale = base + amp * breath
	# Billboards grow up from their base: keep both centred on one point.
	var c := float(data.get("mandala", {}).get("center", 1.2))
	mandala.height = maxf(0.0, c - 0.8 * mandala.scale)
	ring.height = maxf(0.0, c - 0.8 * ring.scale)
	var r: Dictionary = data.get("ring", {})
	var near := 1.0 - clampf(absf(breath - phase) / maxf(0.01, Tuning.f("practice.match_tolerance", 0.18) * 2.0), 0.0, 1.0)
	ring.tint = Color(String(r.get("tint_apart", "#8aa0c8"))).lerp(Color(String(r.get("tint_together", "#ffd890"))), near)
	ring.alpha = 0.75

func _leave() -> void:
	_left = true
	Game.flags["practice_return"] = true
	Bus.emit(&"hud_message", {"text": String(data.get("text", {}).get("outro", "")), "seconds": 3.0})
	exit_to(&"bardo", {"practice": "breath"})

func debug_lines() -> Array:
	return ["breath: phase %.2f  breath %.2f  together %.0fs (unscored)" % [phase, breath, together]]
