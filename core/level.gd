class_name Level
extends RefCounted
## A level is a graph of authored chunks laid on a macro grid of slots.
## Each slot is CHUNK x CHUNK cells. Chunks come from data/chunks/*.json.
## Landmark slots name a fixed chunk and never change; filler slots draw a
## chunk from the pool and may be re-rolled later (the Pig).
##
## Chunk rows use:  '#' wall  '.' floor  'D' door (closed)
## Markers (floor):  p player start  g gate/exit  m monster  b bystander
##                   l lure  o object/pickup  w whisper emitter  x echo spot
## Chunk borders are forced to wall except the 2-cell sockets on edges that
## link to a neighbour slot, so any chunk fits any socket set provided its
## interior connects the open sockets (checked on placement).

const SOCKETS := {
	"N": [Vector2i(3, 0), Vector2i(4, 0)],
	"S": [Vector2i(3, 7), Vector2i(4, 7)],
	"W": [Vector2i(0, 3), Vector2i(0, 4)],
	"E": [Vector2i(7, 3), Vector2i(7, 4)],
}
const INWARD := {"N": Vector2i(0, 1), "S": Vector2i(0, -1), "W": Vector2i(1, 0), "E": Vector2i(-1, 0)}
const DIRS := {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "W": Vector2i(-1, 0), "E": Vector2i(1, 0)}

static var _lib: Dictionary = {}

var grid: Grid
var chunk_n: int
var slots: Array = []          # Array[Dictionary], see _make_slot
var slot_by_id: Dictionary = {}
var rng: RandomNumberGenerator
var filler_pool: Array = []    # chunk ids eligible for filler slots

static func library() -> Dictionary:
	if _lib.is_empty():
		# Every file in data/chunks/ is merged; realms add their own file.
		var dir := DirAccess.open("res://data/chunks")
		var files: Array = Array(dir.get_files()) if dir else []
		files.sort()
		for fn in files:
			if String(fn).ends_with(".json"):
				_lib.merge(JsonUtil.load_dict("res://data/chunks/" + fn).get("chunks", {}), true)
	return _lib

## spec: the realm's "level" dictionary. See data/realms/*.json.
func _init(spec: Dictionary, seed_rng: RandomNumberGenerator) -> void:
	rng = seed_rng
	chunk_n = Tuning.i("grid.chunk", 8)
	var lib := library()
	var tags: Array = spec.get("filler_tags", ["any"])
	for id in lib.keys():
		var c: Dictionary = lib[id]
		if c.get("landmark", false):
			continue
		for t in c.get("tags", ["any"]):
			if tags.has(t):
				filler_pool.append(id)
				break
	filler_pool.sort()
	var maxx := 0
	var maxy := 0
	for s in spec.get("slots", []):
		maxx = maxi(maxx, int(s["at"][0]))
		maxy = maxi(maxy, int(s["at"][1]))
	grid = Grid.new((maxx + 1) * chunk_n, (maxy + 1) * chunk_n, Tuning.f("grid.cell", 2.0))
	for s in spec.get("slots", []):
		var slot := _make_slot(s)
		slot["index"] = slots.size()
		slots.append(slot)
		slot_by_id[slot["id"]] = slot
	for link in spec.get("links", []):
		_link(slot_by_id[link[0]], slot_by_id[link[1]])
	for slot in slots:
		if slot["landmark"]:
			_place(slot, slot["chunk"], int(slot.get("rot", 0)))
		else:
			_place_random(slot)

func _make_slot(s: Dictionary) -> Dictionary:
	return {
		"id": String(s.get("id", str(s["at"]))),
		"at": JsonUtil.v2i(s["at"]),
		"landmark": bool(s.get("landmark", s.has("chunk"))),
		"chunk": String(s.get("chunk", "")),
		"rot": int(s.get("rot", 0)),
		"sockets": {},       # "N" -> neighbour slot id
		"markers": {},       # char -> Array[Vector2] (world positions)
		"cells": [],         # Array[Vector2i]
		"swapped_at": -1e9,  # sim time of last Pig swap
	}

func _link(a: Dictionary, b: Dictionary) -> void:
	var d: Vector2i = b["at"] - a["at"]
	for k in DIRS:
		if DIRS[k] == d:
			a["sockets"][k] = b["id"]
			b["sockets"][_opposite(k)] = a["id"]
			return
	push_error("slots %s and %s are not adjacent" % [a["id"], b["id"]])

static func _opposite(k: String) -> String:
	return {"N": "S", "S": "N", "E": "W", "W": "E"}[k]

static func rotate_rows(rows: Array, rot: int) -> Array:
	var out := rows.duplicate()
	for _r in range(rot % 4):
		var n := out.size()
		var nxt := []
		for y in range(n):
			var line := ""
			for x in range(n):
				line += String(out[n - 1 - x])[y]
			nxt.append(line)
		out = nxt
	return out

func origin(slot: Dictionary) -> Vector2i:
	return slot["at"] * chunk_n

func _place_random(slot: Dictionary, exclude := "") -> bool:
	var order := filler_pool.duplicate()
	# seeded shuffle
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	for id in order:
		if id == exclude:
			continue
		var rot := rng.randi_range(0, 3)
		for k in range(4):
			if _place(slot, id, (rot + k) % 4, true):
				return true
	push_warning("no filler chunk fits slot " + slot["id"])
	return false

## Write a chunk into the slot. With `check`, refuse (and leave the grid as it
## was) if the open sockets are not connected through the chunk interior.
func _place(slot: Dictionary, id: String, rot: int, check := false) -> bool:
	var lib := library()
	if not lib.has(id):
		push_error("unknown chunk " + id)
		return false
	var rows := rotate_rows(lib[id]["rows"], rot)
	var o := origin(slot)
	var backup := _snapshot(slot)
	var markers := {}
	var cells: Array = []
	for y in range(chunk_n):
		for x in range(chunk_n):
			var c := o + Vector2i(x, y)
			var ch := String(rows[y])[x] if y < rows.size() and x < String(rows[y]).length() else "#"
			var border := x == 0 or y == 0 or x == chunk_n - 1 or y == chunk_n - 1
			grid.doors.erase(c)
			if ch == "#" or border:
				grid.set_cell(c, Grid.WALL)
			elif ch == "D":
				grid.set_door(c, false)
			else:
				grid.set_cell(c, Grid.FLOOR)
				if ch != ".":
					if not markers.has(ch):
						markers[ch] = []
					markers[ch].append(grid.center(c))
			grid.slot_of[c.y * grid.width + c.x] = slot["index"]
			cells.append(c)
	for k in slot["sockets"]:
		for sc in SOCKETS[k]:
			grid.set_cell(o + sc, Grid.FLOOR)
			grid.set_cell(o + sc + INWARD[k], Grid.FLOOR)
	if check and not _sockets_connected(slot):
		_restore(slot, backup)
		return false
	slot["chunk"] = id
	slot["rot"] = rot
	slot["markers"] = markers
	slot["cells"] = cells
	return true

func _sockets_connected(slot: Dictionary) -> bool:
	var o := origin(slot)
	var keys: Array = slot["sockets"].keys()
	if keys.size() == 0:
		return true
	var start: Vector2i = o + SOCKETS[keys[0]][0]
	var seen := {start: true}
	var q: Array[Vector2i] = [start]
	var head := 0
	while head < q.size():
		var c := q[head]
		head += 1
		for n in grid.neighbours(c):
			if seen.has(n) or grid.slot_of[n.y * grid.width + n.x] != slot["index"]:
				continue
			seen[n] = true
			q.append(n)
	for k in keys:
		if not seen.has(o + SOCKETS[k][0]):
			return false
	return true

func _snapshot(slot: Dictionary) -> Dictionary:
	var o := origin(slot)
	var cells := {}
	var doors := {}
	for y in range(chunk_n):
		for x in range(chunk_n):
			var c := o + Vector2i(x, y)
			cells[c] = grid.get_cell(c)
			if grid.doors.has(c):
				doors[c] = grid.doors[c]
	return {"cells": cells, "doors": doors, "chunk": slot.get("chunk", ""), "rot": slot.get("rot", 0),
		"markers": slot.get("markers", {}), "cell_list": slot.get("cells", [])}

func _restore(slot: Dictionary, snap: Dictionary) -> void:
	for c in snap["cells"]:
		grid.set_cell(c, snap["cells"][c])
		grid.doors.erase(c)
	for c in snap["doors"]:
		grid.doors[c] = snap["doors"][c]
	slot["chunk"] = snap["chunk"]
	slot["rot"] = snap["rot"]
	slot["markers"] = snap["markers"]
	slot["cells"] = snap["cell_list"]

## The Pig. Re-roll a filler slot; then verify every cell in `must_reach`
## is still reachable from `from`. Reverts and returns false if not.
func try_swap(slot: Dictionary, from: Vector2i, must_reach: Array) -> bool:
	if slot["landmark"]:
		return false
	var snap := _snapshot(slot)
	if not _place_random(slot, slot["chunk"]):
		_restore(slot, snap)
		return false
	var reach := grid.reachable_set(from, true)
	for c in must_reach:
		if not reach.has(c):
			_restore(slot, snap)
			return false
	return true

func slot_at_cell(c: Vector2i) -> Dictionary:
	if not grid.in_bounds(c):
		return {}
	var i := grid.slot_of[c.y * grid.width + c.x]
	return slots[i] if i >= 0 else {}

## All marker positions of a kind across the level, in slot order.
func markers(ch: String) -> Array:
	var out := []
	for s in slots:
		out.append_array(s["markers"].get(ch, []))
	return out

func landmark_cells() -> Array:
	var out := []
	for s in slots:
		if s["landmark"]:
			for c in s["cells"]:
				if not grid.blocks(c):
					out.append(c)
					break
	return out
