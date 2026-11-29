class_name Weaver
extends Node
## The Weaver: an optional, bring-your-own-key background agent (docs/WEAVER.md).
## Owns the settings, budgets and request queue; builds digests; asks the
## Messages API (or WeaverMock) for one tool call per job; validates every
## answer (weaver/schema.gd) and applies it only through primitives the game
## already has. Off by default; never blocks play.
##
## Jobs:
##  - author (between lives, on entering the bardo): one realm variant
##    (registry -> Game.variant_source -> Router.pick_variant at a later birth)
##    or one animal body (AnimalBodies.register). Budget: per session.
##  - synchronicity (during a life, every weaver.sync_interval s or on a
##    salient event): one small intervention. Applied at the next tick (a
##    safe point, via World.tick_hooks) if the per-life cap, the minimum gap
##    and the director's spatial trust allow; otherwise dropped.
## Every applied output is emitted as "weaver_applied" with its tick, so the
## semantic log (core/recorder.gd) can replay it: load_replay(log) re-applies
## each logged intervention at the same tick of a re-run of the same seed.
## Privacy: the key is held in memory; written to user:// (separately from the
## save) only with remember_key. Only the digest (weaver/digest.gd) is sent.

signal changed   ## settings, status or the sent log changed (UI refresh)

const SETTINGS_PATH := "user://weaver_settings.json"
const KEY_PATH := "user://weaver_key.json"
const PROMPT_PATH := "res://data/weaver/system_prompt.md"

var settings: Dictionary = {}
var key := ""
var key_error := ""
var status := "off"
var registry := WeaverRegistry.new()
var client: WeaverClient
var game: Node                     ## the Game autoload (tests may swap)
var system_prompt := ""
var settings_path := SETTINGS_PATH
var key_path := KEY_PATH
var sent_log: Array = []           ## newest last: {n, job, kind, at, headers, body, result}
var rejections: Array = []         ## newest last: {job, tool, errors}
var stats := {"requests": 0, "input_tokens": 0, "output_tokens": 0, "cache_read_input_tokens": 0, "cache_creation_input_tokens": 0}
var lives: Array = []              ## [{realm, cause, exit, variant}] recent lives (digest)

# per life
var _w: WeakRef = null
var _life := -1
var applied_this_life := 0
var requests_this_life := 0
var _last_applied_t := -1e9
var _last_request_t := -1e9
var _sync_timer := 0.0
var _salient := false
var _held_once := false
var _pending: Array = []           ## [{job, value}] validated interventions waiting for a tick
var _in_flight: Dictionary = {}    ## job id -> job
var _next_job := 1
var _mock_n := 0
var variants_requested := 0        ## this session
# replay
var replaying := false
var replay_queue: Array = []       ## [{tick, spec}]
var _attached := false

func _init() -> void:
	settings = defaults()
	var f := FileAccess.open(PROMPT_PATH, FileAccess.READ)
	system_prompt = f.get_as_text() if f else ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # HTTP replies arrive while paused too
	load_settings()
	client = WeaverClient.new()
	add_child(client)
	client.finished.connect(_on_finished)
	if settings.get("cache", false):
		registry.load_cache()
	attach()

func _exit_tree() -> void:
	detach()

static func defaults() -> Dictionary:
	return {
		"enabled": bool(Tuning.v("weaver.enabled", false)),
		"mock": bool(Tuning.v("weaver.mock", false)),
		"model": String(Tuning.v("weaver.model", "claude-opus-5-5")),
		"synchronicity": true,
		"rebirths": true,
		"interventions_per_life": Tuning.i("weaver.interventions_per_life", 3),
		"requests_per_life": Tuning.i("weaver.requests_per_life", 4),
		"variants_per_session": Tuning.i("weaver.variants_per_session", 2),
		"remember_key": false,
		"cache": false,
	}

## Hook into the Bus, the tick and Game. Idempotent.
func attach() -> void:
	if game == null:
		game = Game
	if _attached:
		return
	_attached = true
	Bus.subscribe(&"life_started", _on_life_started)
	Bus.subscribe(&"life_ended", _on_life_ended)
	Bus.subscribe(&"stance", _on_stance)
	Bus.subscribe(&"ledger_write", _on_ledger)
	World.tick_hooks.append(_on_tick)
	game.variant_source = variants_for_birth

func detach() -> void:
	if not _attached:
		return
	_attached = false
	Bus.clear_owner(self)
	World.tick_hooks.erase(_on_tick)
	if game and game.variant_source == Callable(self, "variants_for_birth"):
		game.variant_source = Callable()

# --- settings and key -----------------------------------------------------------

func load_settings() -> void:
	if FileAccess.file_exists(settings_path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(settings_path))
		if d is Dictionary:
			var defs := defaults()
			for k in defs:
				if not d.has(k):
					continue
				if defs[k] is bool and d[k] is bool or defs[k] is String and d[k] is String:
					settings[k] = d[k]
				elif defs[k] is int and (d[k] is float or d[k] is int):
					settings[k] = int(d[k])
	if settings.get("remember_key", false) and FileAccess.file_exists(key_path):
		var kd = JSON.parse_string(FileAccess.get_file_as_string(key_path))
		if kd is Dictionary:
			key = String(kd.get("key", ""))
	_update_status()

## Settings go to user://weaver_settings.json; the key only to its own file,
## and only when remember_key is ticked (otherwise the file is removed).
func save_settings() -> void:
	var f := FileAccess.open(settings_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings, " "))
		f.close()
	if settings.get("remember_key", false) and key != "":
		var kf := FileAccess.open(key_path, FileAccess.WRITE)
		if kf:
			kf.store_string(JSON.stringify({"key": key}))
	elif FileAccess.file_exists(key_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(key_path))
	if settings.get("cache", false):
		registry.cache_path = WeaverRegistry.CACHE_PATH
		registry.save_cache()
	_update_status()

func set_key(k: String) -> void:
	key = k.strip_edges()
	key_error = ""
	save_settings()

func forget_key() -> void:
	key = ""
	key_error = ""
	if FileAccess.file_exists(key_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(key_path))
	_update_status()

func use_mock() -> bool:
	return key == "" and bool(settings.get("mock", false))

func has_backend() -> bool:
	return key != "" or bool(settings.get("mock", false))

func _update_status() -> void:
	if not settings.get("enabled", false):
		status = "off"
	elif key_error != "":
		status = "key rejected: " + key_error
	elif key == "" and not settings.get("mock", false):
		status = "on, but no key (nothing is sent)"
	elif use_mock():
		status = "on (mock, no network)"
	else:
		status = "on (%s)" % settings.get("model", "")
	changed.emit()

# --- variants for Game ------------------------------------------------------------

func variants_for_birth(realm: String) -> Array:
	if not settings.get("enabled", false) or not settings.get("rebirths", true):
		return []
	var out := []
	for s in registry.variants_for(realm):
		out.append({"id": s["id"], "realm_data": WeaverRegistry.realm_data(s)})
	return out

# --- bus -----------------------------------------------------------------------------

func world() -> World:
	return _w.get_ref() if _w else null

func _on_life_started(d: Dictionary) -> void:
	_life = int(d.get("life", _life + 1))
	applied_this_life = 0
	requests_this_life = 0
	_last_applied_t = -1e9
	_last_request_t = -1e9
	_sync_timer = 0.0
	_salient = false
	_held_once = false
	_pending.clear()
	if String(d.get("realm", "")) == "bardo":
		_maybe_author()

func _on_life_ended(d: Dictionary) -> void:
	lives.append({"realm": String(d.get("realm", "")), "cause": String(d.get("cause", "")),
		"exit": String(d.get("exit", "")), "variant": String(d.get("variant", ""))})
	if lives.size() > 20:
		lives.pop_front()

func _on_stance(d: Dictionary) -> void:
	if d.get("stance") == StanceClassifier.HOLD and not _held_once:
		_held_once = true
		_salient = true

func _on_ledger(_d: Dictionary) -> void:
	_salient = true

# --- the tick: safe point for interventions, scheduling -------------------------------

func _on_tick(w: World, _inp: InputFrame) -> void:
	if world() != w:
		_w = weakref(w)
	_expire(w)
	if replaying:
		for item in replay_queue:
			if int(item["tick"]) == w.tick_count:
				apply_intervention(w, item["spec"], true)
		return
	while not _pending.is_empty():
		var p: Dictionary = _pending.pop_front()
		var job: Dictionary = p["job"]
		if int(job.get("life", _life)) != _life:
			_drop(job, "stale: the life it was asked for has ended")
		elif w.time - float(job.get("t", w.time)) > Tuning.f("weaver.stale_seconds", 40.0):
			_drop(job, "stale: arrived too late")
		else:
			apply_intervention(w, p["value"], false, job)
	if _live_ok(w):
		_sync_timer += w.dt
		var since := w.time - _last_request_t
		var due := _sync_timer >= Tuning.f("weaver.sync_interval", 45.0) or \
			(_salient and since >= Tuning.f("weaver.min_request_gap", 15.0))
		if due and w.time >= Tuning.f("weaver.first_request_after", 20.0):
			_sync_timer = 0.0
			_salient = false
			request_sync(w)

func _live_ok(w: World) -> bool:
	return settings.get("enabled", false) and settings.get("synchronicity", true) and has_backend() \
		and not w.ended and not game.interlude and _in_flight.is_empty() \
		and requests_this_life < int(settings.get("requests_per_life", 4)) \
		and applied_this_life < int(settings.get("interventions_per_life", 3))

func _expire(w: World) -> void:
	for e in w.entities:
		if e.alive and e.tags.has("weaver") and w.time >= float(e.state.get("weaver_until", INF)):
			if e is Pursuer:
				e.dissolve(w)
			else:
				e.kill()

# --- jobs -----------------------------------------------------------------------------

func budget() -> Dictionary:
	return {"interventions_left": maxi(0, int(settings.get("interventions_per_life", 3)) - applied_this_life),
		"variants_left": maxi(0, int(settings.get("variants_per_session", 2)) - variants_requested)}

func intervention_ctx(w: World) -> Dictionary:
	var clips := []
	if w != null:
		for c in game.echoes.clips:
			if String(c.get("realm", "")) == String(w.realm_id):
				clips.append(int(c["id"]))
	return {"clips": clips, "bleeds": WeaverDigest.bleeds(w) if w != null else [], "sprites": registry.sprite_ids()}

func request_sync(w: World) -> int:
	var digest := WeaverDigest.build(game, w, {"job": "synchronicity", "lives": lives, "registry": registry, "budget": budget()})
	var text := "A life is in progress. If one small synchronicity drawn from this player's own history would land now, call place_synchronicity once; otherwise call no_op.\n\n<digest>\n%s\n</digest>" % WeaverDigest.to_json(digest)
	requests_this_life += 1
	_last_request_t = w.time
	return dispatch({"kind": "synchronicity", "life": _life, "t": w.time, "text": text, "digest": digest})

## Realms the router is likely to pick next, best first.
func likely_next() -> Array:
	var odds := Router.odds(game.karma, bool(game.gates.get("human", false)))
	var names := odds.keys()
	names.sort_custom(func(a, b): return odds[a] > odds[b] or (odds[a] == odds[b] and a < b))
	return names.slice(0, 3)

func _maybe_author() -> void:
	if not settings.get("enabled", false) or not settings.get("rebirths", true) or not has_backend():
		return
	if variants_requested >= int(settings.get("variants_per_session", 2)):
		return
	var likely := likely_next().filter(func(r): return r == "animals" or WeaverSchema.v("variant_realms", []).has(r))
	if likely.is_empty():
		return
	request_author(likely)

func request_author(likely: Array) -> int:
	var digest := WeaverDigest.build(game, null, {"job": "author", "lives": lives, "registry": registry,
		"budget": budget(), "likely_next": likely})
	var text := "The player is between lives. Likely next births, best first: %s. If a new variant of one of these realms (or a new animal body, if animals is likely) would answer the habits in this digest, call propose_variant or propose_body once; otherwise call no_op.\n\n<digest>\n%s\n</digest>" % [", ".join(PackedStringArray(likely)), WeaverDigest.to_json(digest)]
	variants_requested += 1
	return dispatch({"kind": "author", "life": _life, "t": 0.0, "text": text, "digest": digest, "likely_next": likely})

## Send a job to the API (or the mock). Returns the job id.
func dispatch(job: Dictionary) -> int:
	job["id"] = _next_job
	_next_job += 1
	var body := WeaverClient.build_body(job, settings, system_prompt)
	var headers := WeaverClient.build_headers(key if not use_mock() else "mock-not-sent", body, WeaverClient.is_web())
	sent_log.append({"n": job["id"], "kind": job["kind"], "at": Time.get_datetime_string_from_system(),
		"mock": use_mock(), "headers": WeaverClient.redacted(headers), "body": body, "result": {}})
	while sent_log.size() > Tuning.i("weaver.sent_log", 12):
		sent_log.pop_front()
	_in_flight[job["id"]] = job
	Bus.emit(&"weaver_request", {"job": job["id"], "kind": job["kind"], "mock": use_mock()})
	if use_mock():
		var a := WeaverMock.answer(job, _mock_n)
		_mock_n += 1
		_on_finished(job["id"], WeaverClient.parse_response(200, PackedStringArray(), WeaverMock.reply(a["tool"], a["input"])))
	elif client != null and key != "":
		client.key = key
		var live := String(job["kind"]) == "synchronicity"
		client.send(job["id"], body, Tuning.f("weaver.timeout_live" if live else "weaver.timeout_author", 90.0))
	else:
		_on_finished(job["id"], {"status": "network", "error": "no client", "key_rejected": false})
	changed.emit()
	return job["id"]

func _on_finished(job_id: int, res: Dictionary) -> void:
	var job: Dictionary = _in_flight.get(job_id, {"id": job_id, "kind": "?"})
	_in_flight.erase(job_id)
	for e in sent_log:
		if e["n"] == job_id:
			e["result"] = {"status": res.get("status", ""), "tool": res.get("tool", ""), "error": res.get("error", ""),
				"stop_reason": res.get("stop_reason", ""), "usage": res.get("usage", {}), "attempts": res.get("attempts", 1)}
	var usage: Dictionary = res.get("usage", {})
	stats["requests"] += 1
	for k in ["input_tokens", "output_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"]:
		stats[k] += int(usage.get(k, 0)) if usage.get(k) != null else 0
	if res.get("key_rejected", false):
		key_error = String(res.get("error", "401"))
	if String(res.get("status", "")) != "ok":
		_drop(job, "%s: %s" % [res.get("status", "?"), res.get("error", "")])
		_update_status()
		return
	key_error = ""
	handle_tool(job, String(res["tool"]), res["input"])
	_update_status()

## Validate a tool call and act on it. Returns the validation result.
func handle_tool(job: Dictionary, tool: String, input) -> Dictionary:
	var allowed := ["place_synchronicity", "no_op"] if String(job.get("kind", "")) == "synchronicity" else ["propose_variant", "propose_body", "no_op"]
	var v := WeaverSchema.validate_tool_call(tool, input, intervention_ctx(world()))
	if not allowed.has(tool):
		v["ok"] = false
		v["errors"] = ["tool %s not offered for a %s job" % [tool, job.get("kind", "")]]
	if not v["ok"]:
		_reject(job, tool, v["errors"])
		return v
	var w := world()
	var tick := w.tick_count if w != null else -1
	match tool:
		WeaverSchema.TOOL_NOOP:
			Bus.emit(&"weaver_dropped", {"job": job.get("id", 0), "reason": "no_op: " + String(input.get("reason", ""))})
		WeaverSchema.TOOL_VARIANT:
			var errs := registry.add_variant(v["value"])
			if errs.is_empty():
				Bus.emit(&"weaver_applied", {"kind": "variant", "tick": tick, "id": v["value"]["id"], "realm": v["value"]["realm"], "spec": v["value"]})
				if settings.get("cache", false):
					registry.save_cache()
			else:
				_reject(job, tool, errs)
				v["ok"] = false
				v["errors"] = errs
		WeaverSchema.TOOL_BODY:
			var errs := registry.add_body(v["value"])
			if errs.is_empty():
				Bus.emit(&"weaver_applied", {"kind": "body", "tick": tick, "id": v["value"]["id"], "spec": v["value"]})
			else:
				_reject(job, tool, errs)
				v["ok"] = false
				v["errors"] = errs
		WeaverSchema.TOOL_SYNC:
			_pending.append({"job": job, "value": v["value"]})
	return v

func _reject(job: Dictionary, tool: String, errs: Array) -> void:
	rejections.append({"job": job.get("id", 0), "tool": tool, "errors": errs})
	if rejections.size() > 20:
		rejections.pop_front()
	_drop(job, "invalid %s: %s" % [tool, "; ".join(PackedStringArray(errs.slice(0, 4)))])

func _drop(job: Dictionary, reason: String) -> void:
	Bus.emit(&"weaver_dropped", {"job": job.get("id", 0), "kind": job.get("kind", ""), "reason": reason})

## Tests / tools: feed a tool call as if it came back for a job of `kind`.
func inject(kind: String, tool: String, input: Dictionary) -> Dictionary:
	var w := world()
	var job := {"id": _next_job, "kind": kind, "life": _life, "t": w.time if w else 0.0}
	_next_job += 1
	return handle_tool(job, tool, input)

# --- applying interventions --------------------------------------------------------

## Apply a validated intervention now. In replay the budgets are not checked
## (the log already decided), but trust is still spent so the director's state
## matches the original run. Returns true if applied.
func apply_intervention(w: World, spec: Dictionary, from_replay := false, job: Dictionary = {}) -> bool:
	var kind := String(spec["kind"])
	if not from_replay:
		if applied_this_life >= int(settings.get("interventions_per_life", 3)):
			_drop(job, "budget: per-life cap reached")
			return false
		if w.time - _last_applied_t < Tuning.f("weaver.min_gap_seconds", 20.0):
			_drop(job, "budget: too soon after the last one")
			return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.life_seed, w.tick_count, "weaver"])
	var cost := float(Tuning.v("weaver.trust_cost", {}).get(kind, 0.3))
	var out := {}
	match kind:
		"place_salient":
			var p = cell_for(w, rng, String(spec["position"]))
			if p == null:
				_drop(job, "no cell for " + String(spec["position"]))
				return false
			if not _trust(w, p, cost, from_replay):
				_drop(job, "budget: spatial trust")
				return false
			var e := make_salient(spec, p)
			e.state["weaver_until"] = w.time + float(spec["lifetime"])
			w.spawn(e)
			out = {"entity": e.id, "pos": [snappedf(p.x, 0.001), snappedf(p.y, 0.001)]}
		"replay_echo":
			var anchor = cell_for(w, rng, String(spec["position"]))
			if anchor == null:
				anchor = cell_for(w, rng, "ahead_unseen")
			if anchor == null:
				_drop(job, "no cell for the echo")
				return false
			if not _trust(w, anchor, cost, from_replay):
				_drop(job, "budget: spatial trust")
				return false
			var e: Entity = null
			if String(spec["echo_source"]) == "clip":
				e = game.echoes.play(w, int(spec["clip"]), {"pos": anchor})
			else:
				e = signature_echo(w, String(spec["signature"]), anchor)
				if e:
					w.spawn(e)
			if e == null:
				_drop(job, "nothing to replay")
				return false
			e.tags.append("weaver")
			e.state["weaver_until"] = w.time + float(spec["lifetime"])
			out = {"entity": e.id, "pos": [snappedf(anchor.x, 0.001), snappedf(anchor.y, 0.001)]}
		"text":
			if not _trust(w, w.player.pos, cost, from_replay):
				_drop(job, "budget: spatial trust")
				return false
			var qid := int(spec["quote_id"])
			var line := String(WeaverSchema.quote(qid).get("text", "")) if qid > 0 else String(spec["text"])
			var where := String(spec["where"])
			var cell_pos: Vector2 = w.player.pos + w.player.forward() * w.level.grid.cell_size
			Bus.emit(&"weaver_text", {"text": line, "where": where, "pos": cell_pos, "realm": w.realm_id})
			Bus.emit(&"hud_message", {"text": line, "seconds": 4.0})
			if where == "whisper":
				Bus.emit(&"cue", {"name": "whisper", "text": "a whisper"})
			out = {"text": line}
		"emphasise":
			var want: StringName = {"nearest_lure": &"lure", "nearest_pursuer": &"pursuer", "nearest_bystander": &"bystander"}[String(spec["target"])]
			var best: Entity = null
			for e in w.of_kind(want):
				if best == null or e.pos.distance_to(w.player.pos) < best.pos.distance_to(w.player.pos):
					best = e
			if best == null:
				_drop(job, "nothing to emphasise")
				return false
			if not _trust(w, best.pos, cost, from_replay):
				_drop(job, "budget: spatial trust")
				return false
			best.tint = Color.html(String(spec["tint"]))
			var sw := String(spec["swap_archetype"])
			if want == &"lure" and sw != "none" and sw != "":
				best.archetype = StringName(sw)
				best.sprite = StringName(LURE_SPRITES.get(sw, String(best.sprite)))
			out = {"entity": best.id}
		"bleed":
			var all: Dictionary = game.flags.get("bleed", {})
			var list: Array = all.get(String(w.realm_id), [])
			if not list.has(spec["bleed"]):
				list.append(spec["bleed"])
			all[String(w.realm_id)] = list
			game.flags["bleed"] = all
			Bus.emit(&"bleed_on", {"id": spec["bleed"], "realm": w.realm_id})
			out = {"bleed": spec["bleed"]}
	applied_this_life += 1
	_last_applied_t = w.time
	var payload := {"kind": "intervention", "tick": w.tick_count, "life_seed": w.life_seed, "spec": spec.duplicate(true), "realm": w.realm_id}
	payload.merge(out)
	if from_replay:
		payload["replay"] = true
	Bus.emit(&"weaver_applied", payload)
	return true

const LURE_SPRITES := {"figure": "ghost_figure", "archway": "ghost_archway", "glint": "ghost_glint", "pickup": "ghost_pickup", "phone": "phone", "light": "light_warm"}

func _trust(w: World, p: Vector2, cost: float, from_replay: bool) -> bool:
	if cost <= 0.0:
		return true
	var slot: Dictionary = w.level.slot_at_cell(w.level.grid.cell_of(p))
	if slot.is_empty():
		return from_replay
	return w.director.spend(slot["index"], cost) or from_replay

static func make_salient(spec: Dictionary, p: Vector2) -> Entity:
	var e: Entity
	match String(spec["kit"]):
		"pursuer":
			e = Pursuer.new()
		"bystander":
			var b := Bystander.new()
			b.set_need(bool(spec["needs_help"]))
			e = b
		"lure":
			e = Lure.new()
		_:
			e = Entity.new()
			e.kind = &"light"
	e.archetype = StringName(spec["archetype"])
	e.sprite = StringName(spec["sprite"])
	e.pos = p
	e.tags.append("weaver")
	return e

## A signature played back as a silhouette: its exaggerated InputFrames
## integrated from `anchor` (Signatures.frames), one-shot.
func signature_echo(w: World, sig: String, anchor: Vector2) -> Entity:
	var frames: Array = game.signatures.frames(sig)
	if frames.is_empty():
		return null
	var e := EchoStore.EchoEntity.new()
	e.loop = false
	e.hz = 60.0
	var pos := anchor
	var yaw := w.player.yaw + PI   # facing the player
	var speed := Tuning.f("player.walk_speed", 4.0)
	for f in frames:
		var inp: InputFrame = f
		yaw += inp.look
		var fwd := Vector2(cos(yaw), sin(yaw))
		var right := Vector2(-fwd.y, fwd.x)
		pos = w.level.grid.move_circle(pos, (fwd * inp.move.y + right * inp.move.x) * speed / 60.0, 0.3)
		e.frames.append([pos, yaw, 1 if inp.action else 0])
	e.pos = anchor
	return e

## A floor position for a placement rule, chosen with `rng` (seeded per tick,
## so replays choose the same cell), or null.
static func cell_for(w: World, rng: RandomNumberGenerator, rule: String):
	var g: Grid = w.level.grid
	var here := g.cell_of(w.player.pos)
	var reach := g.reachable_set(here, true)
	var cells: Array = reach.keys()
	cells.sort()
	var fwd := w.player.forward()
	var pick := []
	match rule:
		"near_player":
			var n := Tuning.i("weaver.near_cells", 2)
			for c in cells:
				var dc: Vector2i = c - here
				if c != here and absi(dc.x) <= n and absi(dc.y) <= n and g.line_of_sight(w.player.pos, g.center(c)):
					pick.append(c)
		"ahead_unseen", "behind_unseen":
			var lo := Tuning.f("weaver.unseen_min_cells", 4.0) * g.cell_size
			var hi := Tuning.f("weaver.unseen_max_cells", 9.0) * g.cell_size
			for c in cells:
				var to: Vector2 = g.center(c) - w.player.pos
				var dist := to.length()
				if dist < lo or dist > hi or w.perception.visible.has(c):
					continue
				var ahead := to.dot(fwd) > 0.0
				if ahead == (rule == "ahead_unseen"):
					pick.append(c)
		"landmark":
			var best: Dictionary = {}
			var best_d := INF
			for s in w.level.slots:
				if not s["landmark"]:
					continue
				var centre: Vector2 = (Vector2(w.level.origin(s)) + Vector2.ONE * w.level.chunk_n * 0.5) * g.cell_size
				var dd := centre.distance_to(w.player.pos)
				if dd < best_d:
					best_d = dd
					best = s
			if best.is_empty():
				return null
			var xs: Array = best.get("markers", {}).get("x", [])
			if xs.size() > 0:
				return xs[rng.randi_range(0, xs.size() - 1)]
			for c in best["cells"]:
				if reach.has(c) and c != here:
					pick.append(c)
	if pick.is_empty():
		return null
	return g.center(pick[rng.randi_range(0, pick.size() - 1)])

# --- replay ---------------------------------------------------------------------------

## Re-apply every intervention in a semantic log (Recorder.life_log rows
## [t, name, payload]) at its logged tick, with no network and no budget.
func load_replay(log: Array) -> void:
	replay_queue.clear()
	for row in log:
		if String(row[1]) == "weaver_applied" and String(row[2].get("kind", "")) == "intervention" and not row[2].get("replay", false):
			replay_queue.append({"tick": int(row[2]["tick"]), "spec": row[2]["spec"]})
	replaying = not replay_queue.is_empty()

func stop_replay() -> void:
	replaying = false
	replay_queue.clear()
