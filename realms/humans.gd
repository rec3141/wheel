extends Realm
## One block in five chunks: home, street, workplace, kitchen, tree. No trap.
## Four inhabitants walk ~4-minute loops through every room; the four sights
## (old age, sickness, death, the renunciant) stand inside those loops; one
## phone buzzes. Nothing pushes the player anywhere. Death routes as usual
## (a lifespan ends the life if nothing else does).
##
## Exit: the renunciant lures (lures = true). Sustained Pursue on them makes
## them walk ahead of the player toward the tree, where they sit. Once they
## are seated, interact beside the tree to sit: the finale begins.

## A bystander that walks a precomputed route of [point, pause] pairs.
class Walker extends Bystander:
	var route: Array = []
	var _i := 0
	var _hold := 0.0

	func tick(w: World, dt: float) -> void:
		walk(w, dt)

	func walk(_w: World, dt: float) -> void:
		if needs_help or route.is_empty():
			vel = Vector2.ZERO
			return
		if _hold > 0.0:
			_hold -= dt
			vel = Vector2.ZERO
			return
		var target: Vector2 = route[_i][0]
		var to := target - pos
		if to.length() <= speed * dt + 1e-4:
			pos = target
			_hold = float(route[_i][1])
			_i = (_i + 1) % route.size()
			return
		vel = to.normalized() * speed
		pos += vel * dt     # routes are line-of-sight checked, so no collision needed

## The renunciant: wanders a short loop until pursued, then walks ahead of
## the player along `lead` (a route to the seat by the tree).
class Renunciant extends Walker:
	var lead: Array = []         ## Array[Vector2]
	var _li := 0
	var at_tree := false
	var led_once := false
	var follow_time := 0.0
	var last_pursued := -1e9
	var grace := 1.5
	var slow := 1.6
	var fast := 3.4
	var lead_dist := 4.0
	var make_lead: Callable      ## func(from: Vector2) -> Array[Vector2]

	func tick(w: World, dt: float) -> void:
		if at_tree:
			vel = Vector2.ZERO
			return
		if w.stance.current(id) == StanceClassifier.PURSUE:
			last_pursued = w.time
		var led := w.time - last_pursued <= grace
		if not led:
			if not led_once:
				walk(w, dt)
			else:
				vel = Vector2.ZERO   # waits, looking back
			return
		if not led_once:
			led_once = true
			lead = make_lead.call(pos)
			_li = 0
			Bus.emit(&"renunciant_leads", {"id": id, "realm": w.realm_id})
		follow_time += dt
		var spd := fast if w.player.pos.distance_to(pos) < lead_dist else slow
		var step := spd * dt
		while step > 0.0 and _li < lead.size():
			var to: Vector2 = lead[_li] - pos
			if to.length() <= step:
				pos = lead[_li]
				step -= to.length()
				_li += 1
			else:
				vel = to.normalized() * spd
				pos += vel * dt
				step = 0.0
		if _li >= lead.size():
			at_tree = true
			vel = Vector2.ZERO
			Bus.emit(&"renunciant_seated", {"id": id, "realm": w.realm_id})

var inhabitants: Array = []
var sights: Dictionary = {}       ## archetype -> Entity
var renunciant: Renunciant
var phone: Lure
var tree: Entity
var _seen: Dictionary = {}        ## archetype -> true (this life)
var _buzz := 0.0
var _sat := false

func setup() -> void:
	var g := w.level.grid
	var stops := w.level.markers("b")
	var specs: Array = data.get("inhabitants", [])
	var loop_s := Tuning.f("humans.loop_seconds", 240.0)
	var spd := Tuning.f("humans.walk_speed", 1.1)
	for i in range(specs.size()):
		if stops.is_empty():
			break
		var order := []
		var off := (i * 2) % stops.size()
		for k in range(stops.size()):
			order.append(stops[(off + k) % stops.size()])
		var wk := Walker.new()
		wk.archetype = StringName(specs[i].get("archetype", "inhabitant"))
		wk.sprite = StringName(specs[i].get("sprite", "bystander"))
		wk.speed = spd
		wk.pos = order[0]
		wk.route = route_through(order, loop_s, spd)
		inhabitants.append(w.spawn(wk))
	var sd: Dictionary = data.get("sights", {})
	for ch in sd:
		var spots := w.level.markers(ch)
		if spots.is_empty():
			continue
		var s: Dictionary = sd[ch]
		var e: Bystander
		if ch == "r":
			renunciant = Renunciant.new()
			renunciant.lures = true
			renunciant.grace = Tuning.f("humans.follow_grace", 1.5)
			renunciant.slow = Tuning.f("humans.renunciant_speed", 1.6)
			renunciant.fast = Tuning.f("humans.renunciant_flee_speed", 3.4)
			renunciant.lead_dist = Tuning.f("humans.renunciant_lead", 4.0)
			renunciant.speed = Tuning.f("humans.walk_speed", 1.1)
			renunciant.route = route_through([spots[0], _nearest(stops, spots[0])], 30.0, renunciant.speed)
			renunciant.make_lead = _lead_to_seat
			e = renunciant
		elif ch == "1":
			var old := Walker.new()
			old.speed = Tuning.f("humans.old_age_speed", 0.4)
			old.route = route_through([spots[0], _nearest(stops, spots[0])], 60.0, old.speed)
			e = old
		else:
			e = Bystander.new()
		e.archetype = StringName(s.get("archetype", "sight"))
		e.sprite = StringName(s.get("sprite", "bystander"))
		e.pos = spots[0]
		if bool(s.get("needs_help", false)):
			e.set_need(true)
		e.state["sight_text"] = RealmText.of(s.get("text", ""))
		e.state["caption"] = RealmText.of(s.get("caption", ""))
		sights[e.archetype] = w.spawn(e)
	var ps := w.level.markers("o")
	if ps.size() > 0:
		var pd: Dictionary = data.get("phone", {})
		phone = Lure.new()
		phone.archetype = StringName(pd.get("archetype", "phone"))
		phone.sprite = StringName(pd.get("sprite", "phone"))
		phone.scale = 0.4
		phone.height = 0.8
		phone.dwell_levels = [0.0]
		phone.drift_amp = Tuning.f("humans.phone_drift_amp", 0.06)
		phone.drift_hz = Tuning.f("humans.phone_drift_hz", 3.0)
		phone.max_recede = 1.0
		phone.pos = ps[0]
		w.spawn(phone)
	var ts := w.level.markers("t")
	if ts.size() > 0:
		var td: Dictionary = data.get("tree", {})
		tree = Entity.new()
		tree.kind = &"thing"
		tree.archetype = &"tree"
		tree.salient = false
		tree.sprite = StringName(td.get("sprite", "bodhi_tree"))
		tree.scale = float(td.get("scale", 2.2))
		tree.pos = ts[0]
		w.spawn(tree)
	Bus.subscribe(&"helped", _on_helped)
	Bus.emit(&"music", {"state": "humans", "realm": w.realm_id})

## Dense loop through `stops` along grid paths, string-pulled by line of
## sight, with pauses at each stop so one lap takes about `loop_seconds`.
func route_through(stops: Array, loop_seconds: float, speed: float) -> Array:
	var g := w.level.grid
	var out := []
	var length := 0.0
	var prev: Vector2 = stops[0]
	for i in range(stops.size()):
		var b: Vector2 = stops[(i + 1) % stops.size()]
		var pts := path_points(prev, b)
		for p in pts:
			length += prev.distance_to(p)
			out.append([p, 0.0])
			prev = p
		if out.size() > 0:
			out[out.size() - 1][1] = -1.0   # stop marker, pause set below
	var n := 0
	for r in out:
		if r[1] < 0.0:
			n += 1
	var pause := maxf(0.5, (loop_seconds - length / maxf(0.01, speed)) / maxi(1, n))
	for r in out:
		if r[1] < 0.0:
			r[1] = pause
	return out

## Grid path from a to b as world points, keeping only the turns that line
## of sight needs. Ends exactly at b.
func path_points(a: Vector2, b: Vector2) -> Array:
	var g := w.level.grid
	var cells := g.path(g.cell_of(a), g.cell_of(b))
	var pts := []
	for c in cells:
		pts.append(g.center(c))
	if pts.is_empty():
		return [b]
	pts[pts.size() - 1] = b
	var out := []
	var from := a
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and not _clear(g, from, pts[j]):
			j -= 1
		out.append(pts[j])
		from = pts[j]
		i = j + 1
	return out

## Line of sight with a little clearance either side, so walkers do not
## clip wall corners.
static func _clear(g: Grid, a: Vector2, b: Vector2) -> bool:
	var d := b - a
	if d.length() < 1e-3:
		return true
	var side := Vector2(-d.y, d.x).normalized() * 0.35
	return g.line_of_sight(a, b) and g.line_of_sight(a + side, b + side) and g.line_of_sight(a - side, b - side)

func _lead_to_seat(from: Vector2) -> Array:
	var seats := w.level.markers("q")
	var seat: Vector2 = seats[0] if seats.size() > 0 else (tree.pos if tree else from)
	return path_points(from, seat)

static func _nearest(list: Array, p: Vector2) -> Vector2:
	var best: Vector2 = list[0] if list.size() > 0 else p
	for q in list:
		if q.distance_to(p) < best.distance_to(p):
			best = q
	return best

func _on_helped(d: Dictionary) -> void:
	if StringName(d.get("archetype", "")) == &"sickness":
		w.witness("tend", RealmText.line(data, "tended_sick"))

func tick(dt: float, inp: InputFrame) -> void:
	if w.ended or _sat:
		return
	# The four sights: the first good look at each is a witness entry (once per run).
	var seen_run: Dictionary = Game.flags.get("humans_seen", {})
	for arch in sights:
		var e: Entity = sights[arch]
		if _seen.has(arch) or not e.alive:
			continue
		var gt: float = w.perception.info.get(e.id, {}).get("gaze_time", 0.0)
		if gt >= Tuning.f("humans.sight_gaze_seconds", 1.0):
			_seen[arch] = true
			if not seen_run.has(String(arch)):
				seen_run[String(arch)] = true
				Game.flags["humans_seen"] = seen_run
				w.witness("first", String(e.state.get("sight_text", "")))
				if String(e.state.get("caption", "")) != "":
					Bus.emit(&"hud_message", {"text": e.state["caption"], "seconds": 7.0})
			Bus.emit(&"sight_seen", {"id": e.id, "archetype": arch, "realm": w.realm_id})
			if e.needs_help:
				Bus.emit(&"cue", {"name": "cough", "text": "a cough"})
				w.stance.open_probe(w, e.id, [StanceClassifier.TEND, StanceClassifier.HOLD], Tuning.f("humans.sickness_probe_seconds", 6.0), "sickness_cough")
	# The phone buzzes now and then when the player is near.
	if phone and phone.alive:
		_buzz += dt
		if _buzz >= Tuning.f("humans.phone_buzz_every", 9.0):
			_buzz = 0.0
			if w.player.pos.distance_to(phone.pos) <= Tuning.f("humans.phone_buzz_range", 10.0):
				Bus.emit(&"cue", {"name": "phone_buzz", "text": RealmText.line(data, "phone"), "id": phone.id, "pos": phone.pos})
		if inp.interact_pressed and w.player.pos.distance_to(phone.pos) <= Tuning.f("perception.interact_range", 2.4):
			Bus.emit(&"phone_checked", {"id": phone.id, "realm": w.realm_id})
	# Sit beneath the tree once the renunciant has led you there.
	if inp.interact_pressed and tree and renunciant and renunciant.at_tree \
			and renunciant.follow_time >= Tuning.f("humans.follow_seconds", 3.0) \
			and w.player.pos.distance_to(tree.pos) <= Tuning.f("humans.sit_range", 2.6):
		_sat = true
		w.witness("first", RealmText.line(data, "sat"))
		Bus.emit(&"sat_down", {"realm": w.realm_id})
		exit_to(&"finale")
		return
	if w.time >= Tuning.f("humans.lifespan_seconds", 900.0):
		w.end_life({"cause": "death", "of": "age"})

func debug_lines() -> Array:
	var r := "none"
	if renunciant:
		r = "seated" if renunciant.at_tree else ("leading" if renunciant.led_once else "wandering")
		r += "  follow %.1fs" % renunciant.follow_time
	return ["humans: renunciant %s  sights %s  life %.0f/%.0f" % [r, ",".join(_seen.keys()), w.time, Tuning.f("humans.lifespan_seconds", 900.0)]]
