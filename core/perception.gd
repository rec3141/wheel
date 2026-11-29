class_name Perception
extends RefCounted
## Each tick: which cells are visible (a fan of grid rays across the field
## of view) and, for every salient entity, where it sits relative to the
## crosshair. The Pig, the Snake, gaze and the stance classifier read this.

var visible: Dictionary = {}      ## Vector2i -> true, this tick
var last_seen: Dictionary = {}    ## Vector2i -> sim time last visible
## entity id -> {in_view, los, in_gaze, angle, dist, closing, dwell, gaze_time}
var info: Dictionary = {}

func update(w: World) -> void:
	var p: PlayerState = w.player
	var grid: Grid = w.level.grid
	var fov: float = deg_to_rad(Tuning.f("perception.fov_deg", 75.0)) * w.fov_scale
	var rays := Tuning.i("perception.rays", 90)
	var max_d := Tuning.f("perception.max_cells", 24) * grid.cell_size
	visible.clear()
	for i in range(rays):
		var a: float = p.yaw - fov * 0.5 + fov * (float(i) + 0.5) / rays
		var r := grid.cast(p.pos, Vector2(cos(a), sin(a)), max_d, true)
		for c in r["passed"]:
			visible[c] = true
		if r["hit"]:
			visible[r["cell"]] = true   # the wall face itself
	for c in visible:
		last_seen[c] = w.time
	var gaze := deg_to_rad(Tuning.f("perception.gaze_deg", 12.0))
	var seen_ids := {}
	for e in w.entities:
		if not e.alive or not e.salient:
			continue
		seen_ids[e.id] = true
		var prev: Dictionary = info.get(e.id, {})
		var ang := p.angle_to(e.pos)
		var dist := p.pos.distance_to(e.pos)
		var los := grid.line_of_sight(p.pos, e.pos)
		var in_view: bool = los and absf(ang) <= fov * 0.5 and not e.hidden_from_player(w)
		var in_gaze: bool = in_view and absf(ang) <= gaze
		var closing := 0.0
		if prev.has("dist"):
			closing = (prev["dist"] - dist) / w.dt
		var dwell: float = prev.get("dwell", 0.0)
		dwell = dwell + w.dt if in_gaze else 0.0
		var gt: float = prev.get("gaze_time", 0.0) + (w.dt if in_gaze else 0.0)
		info[e.id] = {"in_view": in_view, "los": los, "in_gaze": in_gaze, "angle": ang,
			"dist": dist, "closing": closing, "dwell": dwell, "gaze_time": gt}
	for k in info.keys():
		if not seen_ids.has(k):
			info.erase(k)

func unseen_for(c: Vector2i, now: float) -> float:
	return now - last_seen.get(c, -1e9)
