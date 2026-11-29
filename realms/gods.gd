extends Realm
## Gods. One garden room, no enemies.
##
## | Entries (context.entry)            | Exits (end_info.exit)                      |
## |------------------------------------|--------------------------------------------|
## | bardo routing roll (absorption)    | "descend": the stair at the room's edge;   |
## | Hell, exit "harness" (the Jataka:  |   ledger + human gate -> bardo             |
## |   took a sufferer's harness)       | "merit_spent": the merit clock runs out;   |
## |                                    |   white, black, white, red -> Hell         |
## No karmic sentence (data/sentences.json has no "gods" entry): the merit
## clock is this realm's term. It draws on the persistent merit stock
## (Game.karma.merit when present): seconds = stock * gods.merit_seconds_per_unit
## clamped to [merit_min_seconds, merit_max_seconds], and time in the garden
## spends the stock. Without a stock it falls back to gods.merit_seconds.
##
## Trap: stillness (player speed below gods.still_speed, measured in sim)
## builds a melt level 0..1 over gods.melt_seconds, in three stages, while a
## century counter climbs faster the deeper the melt. A merit clock
## (gods.merit_seconds) fades the light and wilts one garland. At zero the
## screen goes white, black, white, red and the life ends with next = hell.
##
## Hidden detail: the garland is a salient carried inside the dance;
## gods.garland_gaze_seconds of unbroken gaze on it writes a ledger entry.
##
## Exit: the descend point at the room's edge, always open. Using it writes
## a ledger entry, opens the human gate and ends the life (to the bardo).
##
## Renderer contract (see EVENTS.md): realm.melt (0..1), realm.melt_stage
## (0..3), realm.light_level (multiplier on profile.light, 1 -> light_min),
## realm.screen_tint (fall sequence, also drawn by the HUD as a fallback);
## events melt, melt_stage, light, fall.

## Circles the dance centre. The garland is one of these, on an inner ring.
class Dancer extends Entity:
	var center := Vector2.ZERO
	var ring := 2.4
	var phase := 0.0
	var hz := 0.05

	func _init() -> void:
		super()
		kind = &"thing"
		archetype = &"dancer"
		salient = false

	func tick(_w: World, dt: float) -> void:
		phase += dt * hz * TAU
		var p := center + Vector2(cos(phase), sin(phase)) * ring
		vel = (p - pos) / maxf(dt, 1e-6)
		pos = p

var melt := 0.0
var melt_stage := 0
var still_time := 0.0
var centuries := 0.0
var merit := 1.0
var light_level := 1.0
var garland: Dancer
var descent: Entity
var dancers: Array = []
var falling := false
var garland_seen := false
var _fall_t := 0.0
var _fall_step := -1
var _melt_sent := 0.0
var _light_sent := 1.0
var _wilt := 0
var clock_seconds := 240.0
var _stock_start := -1.0          ## merit stock at entry; < 0 = no stock on Karma

func setup() -> void:
	var om := w.level.markers("o")
	var center: Vector2 = om[0] if om.size() > 0 else w.player.pos
	var n := Tuning.i("gods.dancers", 6)
	var ring := Tuning.f("gods.dance_radius", 2.4)
	var hz := Tuning.f("gods.dance_hz", 0.05)
	var sprites: Array = data.get("dancer_sprites", ["apsara"])
	for i in range(n):
		var d := Dancer.new()
		d.center = center
		d.ring = ring
		d.hz = hz
		d.phase = TAU * float(i) / n
		d.sprite = StringName(sprites[i % sprites.size()])
		d.pos = center + Vector2(cos(d.phase), sin(d.phase)) * ring
		dancers.append(w.spawn(d))
	garland = Dancer.new()
	garland.archetype = &"garland"
	garland.salient = true
	garland.center = center
	garland.ring = ring * Tuning.f("gods.garland_radius_scale", 0.75)
	garland.hz = hz
	garland.phase = TAU * 0.5 / n
	garland.sprite = StringName(data.get("garland_sprite", "garland"))
	garland.scale = 0.45
	garland.height = 0.5
	garland.pos = center + Vector2(cos(garland.phase), sin(garland.phase)) * garland.ring
	garland.tags.append("pin")
	w.spawn(garland)
	var gm := w.level.markers("g")
	if gm.size() > 0:
		descent = Entity.new()
		descent.kind = &"door"
		descent.archetype = &"descent"
		descent.sprite = StringName(data.get("descent_sprite", "descent_stair"))
		descent.pos = gm[0]
		descent.tags.append("pin")
		w.spawn(descent)
	_init_merit_clock()
	var entry: Dictionary = context.get("entry", {})
	if String(entry.get("exit", "")) == "harness":
		Bus.emit(&"hud_message", {"text": "The harness is gone from your shoulder.", "seconds": 5.0})
	_melt_sent = 0.0
	_light_sent = 1.0
	Bus.emit(&"music", {"cue": "gods_layers", "realm": w.realm_id})
	Bus.emit(&"melt", {"amount": 0.0, "stage": 0, "realm": w.realm_id})
	Bus.emit(&"light", {"value": light_level, "realm": w.realm_id})

func tick(dt: float, inp: InputFrame) -> void:
	if falling:
		_tick_fall(dt)
		return
	_tick_melt(dt)
	_tick_merit(dt)
	_tick_garland()
	if merit <= 0.0:
		_begin_fall()
		return
	if descent:
		var d := w.player.pos.distance_to(descent.pos)
		if d <= Tuning.f("gods.descend_radius", 0.9) \
				or (inp.interact_pressed and d <= Tuning.f("perception.interact_range", 2.4)):
			_descend()

func _tick_melt(dt: float) -> void:
	if w.player.vel.length() < Tuning.f("gods.still_speed", 0.3):
		still_time += dt
	else:
		still_time = maxf(0.0, still_time - dt * Tuning.f("gods.melt_recover_rate", 3.0))
	var full := maxf(0.01, Tuning.f("gods.melt_seconds", 60.0))
	still_time = minf(still_time, full)
	melt = clampf(still_time / full, 0.0, 1.0)
	var at: Array = Tuning.v("gods.melt_stage_at", [0.1, 0.45, 0.8])
	var st := 0
	for i in range(at.size()):
		if melt >= float(at[i]):
			st = i + 1
	var changed := st != melt_stage
	if st > melt_stage:
		Bus.emit(&"melt_stage", {"stage": st, "realm": w.realm_id})
		Bus.emit(&"music", {"cue": "gods_deepen", "stage": st, "realm": w.realm_id})
	melt_stage = st
	if changed or absf(melt - _melt_sent) >= Tuning.f("gods.melt_event_step", 0.02) \
			or (melt == 0.0 and _melt_sent != 0.0) or (melt == 1.0 and _melt_sent != 1.0):
		_melt_sent = melt
		Bus.emit(&"melt", {"amount": melt, "stage": melt_stage, "realm": w.realm_id})
	centuries += dt * Tuning.f("gods.century_rate", 0.5) * (1.0 + melt * Tuning.f("gods.century_melt_boost", 30.0))

func _karma():
	return context.get("karma", Game.karma)

func _init_merit_clock() -> void:
	var k = _karma()
	var stock = k.get("merit") if k != null else null
	if stock == null:
		clock_seconds = Tuning.f("gods.merit_seconds", 240.0)
		return
	_stock_start = maxf(0.0, float(stock))
	clock_seconds = clampf(_stock_start * Tuning.f("gods.merit_seconds_per_unit", 120.0),
		Tuning.f("gods.merit_min_seconds", 60.0), Tuning.f("gods.merit_max_seconds", 480.0))

func _tick_merit(dt: float) -> void:
	merit = maxf(0.0, merit - dt / maxf(0.01, clock_seconds))
	if _stock_start >= 0.0:
		# Time in the garden spends the stock, reaching zero with the clock.
		_karma().set("merit", _stock_start * merit)
	light_level = lerpf(Tuning.f("gods.light_min", 0.25), 1.0, merit)
	if absf(light_level - _light_sent) >= Tuning.f("gods.light_event_step", 0.02) or merit == 0.0:
		_light_sent = light_level
		Bus.emit(&"light", {"value": light_level, "realm": w.realm_id})
	var steps := Tuning.i("gods.garland_steps", 4)
	var wilt := clampi(int((1.0 - merit) * steps), 0, steps - 1)
	if garland:
		garland.sprite_level = wilt
		garland.tint = Color.WHITE.lerp(Color(0.55, 0.42, 0.3), 1.0 - merit)
	if wilt != _wilt:
		_wilt = wilt
		Bus.emit(&"garland_wilt", {"step": wilt, "merit": merit, "realm": w.realm_id})

func _tick_garland() -> void:
	if garland_seen or garland == null:
		return
	var pi: Dictionary = w.perception.info.get(garland.id, {})
	if float(pi.get("dwell", 0.0)) >= Tuning.f("gods.garland_gaze_seconds", 2.0):
		garland_seen = true
		w.witness("garland", "saw the garland wilting inside the dance")
		Bus.emit(&"sfx", {"name": "garland_rustle", "realm": w.realm_id})
		Bus.emit(&"cue", {"name": "garland_rustle", "text": "petals fall from the garland"})

func _descend() -> void:
	w.witness("descent", "chose to leave the garden of the gods and go down")
	Bus.emit(&"open_gate", {"gate": "human", "realm": w.realm_id})
	Bus.emit(&"sfx", {"name": "descend_bell", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "descend_bell", "text": "a bell rings far below"})
	exit_to(&"", {"exit": "descend"})

func _begin_fall() -> void:
	falling = true
	_fall_t = 0.0
	_fall_step = -1
	w.player.input_locked = true
	Bus.emit(&"music", {"cue": "gods_fade", "realm": w.realm_id})
	Bus.emit(&"sfx", {"name": "decay_tone", "realm": w.realm_id})
	Bus.emit(&"cue", {"name": "decay_tone", "text": "the garland falls to dust"})

## White, black, white, red; each colour fades in over fall_fade_seconds
## from the one before (gentle steps for the safety limiter), then Hell.
func _tick_fall(dt: float) -> void:
	var colors: Array = data.get("fall_colors", ["#ffffff", "#000000", "#ffffff", "#ff0000"])
	var step_s := maxf(0.05, Tuning.f("gods.fall_step_seconds", 0.7))
	var fade := maxf(0.01, Tuning.f("gods.fall_fade_seconds", 0.25))
	_fall_t += dt
	var step := int(_fall_t / step_s)
	if step >= colors.size():
		w.end_life({"cause": "fall", "exit": "merit_spent", "next": "hell"})
		return
	if step != _fall_step:
		_fall_step = step
		Bus.emit(&"fall", {"step": step, "color": String(colors[step]), "realm": w.realm_id})
	var target := Color(String(colors[step]))
	var prev := Color(String(colors[step - 1])) if step > 0 else Color(target, 0.0)
	var k := clampf((_fall_t - step * step_s) / fade, 0.0, 1.0)
	screen_tint = prev.lerp(target, k)

func hud_lines() -> Array:
	return ["century %d" % (int(centuries) + 1)]

func debug_lines() -> Array:
	return ["gods: melt %.2f (stage %d)  still %.1fs  merit %.2f  light %.2f  century %.0f%s" % [
		melt, melt_stage, still_time, merit, light_level, centuries, "  FALLING" if falling else ""],
		"garland seen %s  wilt %d" % [garland_seen, _wilt]]
