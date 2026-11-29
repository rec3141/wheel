class_name Grid
extends RefCounted
## The world is a 2D grid of square cells, CELL metres on a side.
## Sim positions are Vector2(x, z) in metres; the renderer maps them to
## Vector3(x, 0, z). Cell (cx, cy) spans [cx*CELL, (cx+1)*CELL).

enum { FLOOR = 0, WALL = 1, DOOR = 2 }

var width: int
var height: int
var cell_size: float
var cells: PackedByteArray
## Which level slot (chunk) each cell belongs to, or -1.
var slot_of: PackedInt32Array
## Doors: cell -> open?  A closed door blocks movement and sight.
var doors: Dictionary = {}

func _init(w: int, h: int, cs: float = 2.0) -> void:
	width = w
	height = h
	cell_size = cs
	cells = PackedByteArray()
	cells.resize(w * h)
	cells.fill(WALL)
	slot_of = PackedInt32Array()
	slot_of.resize(w * h)
	slot_of.fill(-1)

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height

func get_cell(c: Vector2i) -> int:
	if not in_bounds(c):
		return WALL
	return cells[c.y * width + c.x]

func set_cell(c: Vector2i, v: int) -> void:
	if in_bounds(c):
		cells[c.y * width + c.x] = v

func blocks(c: Vector2i) -> bool:
	var v := get_cell(c)
	if v == WALL:
		return true
	if v == DOOR:
		return not doors.get(c, false)
	return false

func set_door(c: Vector2i, open: bool) -> void:
	set_cell(c, DOOR)
	doors[c] = open

func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / cell_size), floori(p.y / cell_size))

func center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * cell_size

## Amanatides-Woo DDA. Returns {hit: bool, dist: float (metres), cell: Vector2i,
## passed: Array[Vector2i] (open cells traversed, including the start)}.
func cast(origin: Vector2, dir: Vector2, max_dist: float, collect := false) -> Dictionary:
	var o := origin / cell_size
	var d := dir.normalized()
	var c := Vector2i(floori(o.x), floori(o.y))
	var step := Vector2i(1 if d.x >= 0 else -1, 1 if d.y >= 0 else -1)
	var inv_x := INF if absf(d.x) < 1e-9 else 1.0 / absf(d.x)
	var inv_y := INF if absf(d.y) < 1e-9 else 1.0 / absf(d.y)
	var tmax_x := ((c.x + 1 - o.x) if d.x >= 0 else (o.x - c.x)) * inv_x
	var tmax_y := ((c.y + 1 - o.y) if d.y >= 0 else (o.y - c.y)) * inv_y
	var maxt := max_dist / cell_size
	var passed: Array[Vector2i] = []
	if collect:
		passed.append(c)
	var t := 0.0
	while t <= maxt:
		if tmax_x < tmax_y:
			t = tmax_x
			tmax_x += inv_x
			c.x += step.x
		else:
			t = tmax_y
			tmax_y += inv_y
			c.y += step.y
		if t > maxt:
			break
		if blocks(c):
			return {"hit": true, "dist": t * cell_size, "cell": c, "passed": passed}
		if collect:
			passed.append(c)
	return {"hit": false, "dist": max_dist, "cell": c, "passed": passed}

func line_of_sight(a: Vector2, b: Vector2) -> bool:
	var delta := b - a
	var dist := delta.length()
	if dist < 1e-4:
		return true
	return not cast(a, delta, dist)["hit"]

## Open-cell neighbours (4-connected).
func neighbours(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = c + d
		if in_bounds(n) and not blocks(n):
			out.append(n)
	return out

## Breadth-first reachability. Doors count as passable when `doors_open`.
func reachable_set(from: Vector2i, doors_open := true) -> Dictionary:
	var seen := {from: true}
	var q: Array[Vector2i] = [from]
	var head := 0
	while head < q.size():
		var c := q[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or not in_bounds(n):
				continue
			var v := get_cell(n)
			if v == WALL or (v == DOOR and not doors_open and not doors.get(n, false)):
				continue
			seen[n] = true
			q.append(n)
	return seen

## A* on the 4-connected grid. Returns cell path from a to b inclusive, or [].
func path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var empty: Array[Vector2i] = []
	if blocks(b) or not in_bounds(a):
		return empty
	var open := {a: true}
	var came := {}
	var g := {a: 0}
	var fscore := {a: _h(a, b)}
	while not open.is_empty():
		var cur: Vector2i = open.keys()[0]
		var best: int = fscore[cur]
		for k in open.keys():
			if fscore[k] < best:
				best = fscore[k]
				cur = k
		if cur == b:
			var out: Array[Vector2i] = [cur]
			while came.has(cur):
				cur = came[cur]
				out.push_front(cur)
			return out
		open.erase(cur)
		for n in neighbours(cur):
			var ng: int = g[cur] + 1
			if ng < g.get(n, 1 << 30):
				came[n] = cur
				g[n] = ng
				fscore[n] = ng + _h(n, b)
				open[n] = true
	return empty

func _h(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

## Circle-vs-grid collision with per-axis sliding. Returns the new position.
func move_circle(p: Vector2, delta: Vector2, r: float) -> Vector2:
	var out := p
	out.x += delta.x
	if _circle_hits(out, r):
		out.x = p.x
	out.y += delta.y
	if _circle_hits(out, r):
		out.y = p.y
	return out

func _circle_hits(p: Vector2, r: float) -> bool:
	var c0 := cell_of(p - Vector2(r, r))
	var c1 := cell_of(p + Vector2(r, r))
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var c := Vector2i(x, y)
			if not blocks(c):
				continue
			var lo := Vector2(c) * cell_size
			var hi := lo + Vector2(cell_size, cell_size)
			var q := Vector2(clampf(p.x, lo.x, hi.x), clampf(p.y, lo.y, hi.y))
			if q.distance_squared_to(p) < r * r:
				return true
	return false
