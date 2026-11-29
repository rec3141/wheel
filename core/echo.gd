class_name EchoStore
extends RefCounted
## Echo clips. A rolling buffer (recorder.clip_seconds at recorder.clip_hz)
## of position, yaw and action flags. When the player dies, or a turning
## point is written to the ledger, while standing in a landmark, the trailing
## part of the buffer spent in that landmark is saved as a clip in
## landmark-local coordinates (relative to the slot's centre, un-rotated by
## the slot's rotation). A later life that enters the same landmark of the
## same realm sees the clip replayed by a silhouette Entity (kind "echo").
##
## Lives on Game (survives deaths, saved with to_dict/from_dict). Fed by
## World.tick_hooks (on_tick) and Game's bus listener (on_event).
## Realms opt out of playback with "echoes": false in their JSON.

const ACT := 1          ## frame flag: primary action held
const INTERACT := 2     ## frame flag: interact held
const MOVING := 4       ## frame flag: moving

var clips: Array = []   ## [{id, realm, slot, chunk, life, t, cause, hz, frames: [[x, y, yaw, flags], ...]}]
var next_id := 1
var _buf: Array = []    ## [[pos: Vector2, yaw, flags, slot_index]] world coords
var _acc := 0.0
var _w: WeakRef = null
var _slot := -1
var _playing: Dictionary = {}   ## clip id -> entity id, this life

## Current World, or null.
func world() -> World:
	return _w.get_ref() if _w != null else null

func on_tick(w: World, inp: InputFrame) -> void:
	if world() != w:
		_w = weakref(w)
		_buf.clear()
		_playing.clear()
		_slot = -1
		_acc = 0.0
	var hz := Tuning.f("recorder.clip_hz", 20.0)
	_acc += w.dt
	var si: int = w.current_slot().get("index", -1)
	if _acc >= 1.0 / hz - 1e-6:
		_acc -= 1.0 / hz
		var fl := 0
		if inp.action:
			fl |= ACT
		if inp.interact:
			fl |= INTERACT
		if w.player.vel.length() > 0.2:
			fl |= MOVING
		_buf.append([w.player.pos, w.player.yaw, fl, si])
		var cap := int(Tuning.f("recorder.clip_seconds", 10.0) * hz)
		while _buf.size() > cap:
			_buf.pop_front()
	if si != _slot:
		_slot = si
		if si >= 0 and bool(w.data.get("echoes", true)):
			_play_here(w, w.level.slots[si])

func on_event(name: StringName, d: Dictionary, ledger: Array) -> void:
	var w := world()
	match name:
		&"life_started":
			_buf.clear()
			_playing.clear()
			_slot = -1
		&"ledger_write":
			if w != null and not d.has("clip"):
				var id := save_clip(w, "ledger:" + String(d.get("kind", "")), ledger)
				if id > 0:
					d["clip"] = id
		&"life_ended":
			if w != null and String(d.get("cause", "")) == "death":
				save_clip(w, "death", ledger)
		&"play_clip":
			if w != null:
				play(w, int(d.get("clip", -1)), d)

## Save the trailing landmark part of the buffer. Returns the clip id or 0
## (not in a landmark, or nothing recorded there).
func save_clip(w: World, cause: String, ledger: Array = []) -> int:
	var slot := w.current_slot()
	if slot.is_empty() or not slot.get("landmark", false) or _buf.is_empty():
		return 0
	var si: int = slot["index"]
	var start := _buf.size()
	while start > 0 and int(_buf[start - 1][3]) == si:
		start -= 1
	var min_frames := int(Tuning.f("echo.min_frames", 4))
	if _buf.size() - start < min_frames:
		return 0
	var frames := []
	for i in range(start, _buf.size()):
		var f: Array = _buf[i]
		var l := to_local(w.level, slot, f[0], f[1])
		frames.append([snappedf(l[0].x, 0.01), snappedf(l[0].y, 0.01), snappedf(l[1], 0.001), f[2]])
	var clip := {"id": next_id, "realm": String(w.realm_id), "slot": String(slot["id"]),
		"chunk": String(slot["chunk"]), "life": int(w.context.get("life", 0)), "t": w.time,
		"cause": cause, "hz": Tuning.f("recorder.clip_hz", 20.0), "frames": frames}
	next_id += 1
	clips.append(clip)
	prune(ledger)
	return clip["id"]

## Keep at most recorder.max_clips: drop the oldest clips no ledger entry
## points to. Referenced clips are never dropped.
func prune(ledger: Array) -> void:
	var cap := Tuning.i("recorder.max_clips", 30)
	if clips.size() <= cap:
		return
	var used := {}
	for e in ledger:
		if e is Dictionary and e.has("clip"):
			used[int(e["clip"])] = true
	var i := 0
	while clips.size() > cap and i < clips.size():
		if used.has(int(clips[i]["id"])):
			i += 1
		else:
			clips.remove_at(i)

func clip(id: int) -> Dictionary:
	for c in clips:
		if int(c["id"]) == id:
			return c
	return {}

## World point and yaw -> landmark-local [Vector2, yaw].
static func to_local(level: Level, slot: Dictionary, p: Vector2, yaw: float) -> Array:
	var rot := float(int(slot.get("rot", 0)) % 4) * PI * 0.5
	var rel := (p - _centre(level, slot)).rotated(-rot)
	return [rel, wrapf(yaw - rot, -PI, PI)]

## Landmark-local point and yaw -> world [Vector2, yaw].
static func to_world(level: Level, slot: Dictionary, p: Vector2, yaw: float) -> Array:
	var rot := float(int(slot.get("rot", 0)) % 4) * PI * 0.5
	return [_centre(level, slot) + p.rotated(rot), wrapf(yaw + rot, -PI, PI)]

static func _centre(level: Level, slot: Dictionary) -> Vector2:
	var cs := level.grid.cell_size
	return (Vector2(level.origin(slot)) + Vector2.ONE * level.chunk_n * 0.5) * cs

## Clips recorded in earlier lives in this realm's landmark `slot`.
func clips_for(w: World, slot: Dictionary) -> Array:
	var life := int(w.context.get("life", 0))
	return clips.filter(func(c): return c["realm"] == String(w.realm_id) and c["chunk"] == String(slot["chunk"]) \
		and c["slot"] == String(slot["id"]) and int(c["life"]) < life)

func _play_here(w: World, slot: Dictionary) -> void:
	if not slot.get("landmark", false):
		return
	var found := clips_for(w, slot)
	var n := Tuning.i("echo.max_playing", 2)
	for k in range(found.size() - 1, -1, -1):
		if n <= 0:
			break
		var c: Dictionary = found[k]
		if _playing.has(int(c["id"])) and w.entity(_playing[int(c["id"])]) != null:
			n -= 1
			continue
		var e := EchoEntity.make(c, w.level, slot)
		w.spawn(e)
		_playing[int(c["id"])] = e.id
		n -= 1

## Play a clip on demand (the finale's play_clip). In its own landmark when
## the current level has it; otherwise anchored at d.pos (or in front of the
## player) with the clip's first frame placed there.
func play(w: World, id: int, d: Dictionary = {}) -> Entity:
	var c := clip(id)
	if c.is_empty():
		return null
	var e := EchoEntity.new()
	e.clip_id = id
	e.loop = bool(d.get("loop", false))
	var target: Dictionary = {}
	for s in w.level.slots:
		if s["landmark"] and s["chunk"] == c["chunk"]:
			target = s
			break
	var pts := []
	if not target.is_empty() and not d.has("pos"):
		for f in c["frames"]:
			var wp := to_world(w.level, target, Vector2(f[0], f[1]), f[2])
			pts.append([wp[0], wp[1], int(f[3])])
	else:
		var anchor: Vector2 = w.player.pos + w.player.forward() * Tuning.f("echo.anchor_dist", 4.0)
		if d.has("pos"):
			var dp = d["pos"]
			anchor = dp if dp is Vector2 else JsonUtil.v2(dp)
		var f0: Array = c["frames"][0]
		for f in c["frames"]:
			pts.append([anchor + Vector2(f[0] - f0[0], f[1] - f0[1]), float(f[2]), int(f[3])])
	e.frames = pts
	e.hz = float(c.get("hz", 20.0))
	w.spawn(e)
	return e

func clear() -> void:
	clips.clear()
	next_id = 1
	_buf.clear()
	_playing.clear()

func to_dict() -> Dictionary:
	return {"clips": clips, "next_id": next_id}

func from_dict(d: Dictionary) -> void:
	clips = d.get("clips", []).duplicate(true)
	next_id = int(d.get("next_id", clips.size() + 1))
	for c in clips:
		c["id"] = int(c["id"])
		c["life"] = int(c["life"])


## The silhouette that replays a clip. Pure sim: steps through world-space
## frames at the clip's rate, then loops after a pause (or vanishes).
class EchoEntity extends Entity:
	var clip_id := 0
	var frames: Array = []      ## [[pos: Vector2, yaw, flags]]
	var hz := 20.0
	var loop := true
	var yaw := 0.0
	var _t := 0.0

	func _init() -> void:
		super()
		kind = &"echo"
		archetype = &"echo"
		sprite = &"echo"
		alpha = Tuning.f("echo.alpha", 0.55)
		tint = Color(0.6, 0.65, 0.8)
		salient = bool(Tuning.v("echo.salient", false))

	static func make(c: Dictionary, level: Level, slot: Dictionary) -> EchoEntity:
		var e := EchoEntity.new()
		e.clip_id = int(c["id"])
		e.hz = float(c.get("hz", 20.0))
		for f in c["frames"]:
			var wp := EchoStore.to_world(level, slot, Vector2(f[0], f[1]), f[2])
			e.frames.append([wp[0], wp[1], int(f[3])])
		if e.frames.size() > 0:
			e.pos = e.frames[0][0]
		return e

	func tick(_w: World, dt: float) -> void:
		if frames.is_empty():
			kill()
			return
		_t += dt
		var n := frames.size()
		var dur := float(n) / hz
		var gap := Tuning.f("echo.loop_gap", 2.0)
		if _t >= dur:
			if not loop:
				kill()
				return
			hidden = true
			if _t >= dur + gap:
				_t = 0.0
			return
		hidden = false
		var fi := _t * hz
		var i := mini(int(fi), n - 1)
		var j := mini(i + 1, n - 1)
		var a: Array = frames[i]
		var b: Array = frames[j]
		var k := fi - float(i)
		pos = (a[0] as Vector2).lerp(b[0], k)
		yaw = lerp_angle(float(a[1]), float(b[1]), k)
		var fl := int(a[2])
		state["action"] = (fl & EchoStore.ACT) != 0
		state["interact"] = (fl & EchoStore.INTERACT) != 0
		sprite = &"echo_fire" if state["action"] else &"echo"
