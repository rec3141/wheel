class_name WeaverMock
extends RefCounted
## Deterministic stand-in for the Messages API. Returns canned, valid tool
## calls wrapped in the real reply shape (thinking block, optional fallback
## block, tool_use, stop_reason, usage), so the same parsing and validation
## path runs as with a real key. Used when no key is set and the mock setting
## is on, and by every test. No network.

static func variant(realm: String) -> Dictionary:
	match realm:
		"ghosts":
			return {
				"reason": "The player's longest dwell is on lures; here the lure is a small warm ember that only holding still lets close.",
				"id": "ghosts_ember_hall", "realm": "ghosts", "name": "The Ember Hall",
				"entry_text": "A warm light moves ahead of you, never quite near.",
				"profile": {"palette": "ghosts", "textures": "ghosts", "resolution": "mid", "fog_color": "#101018",
					"fog_start": 2.0, "fog_end": 16.0, "dither": 0.4, "light": 0.9, "grade": "#ffe8d0", "speed_scale": 0.9},
				"layout": {"shape": "line", "start": "gh_start", "exit": "gh_side", "middle": "none", "filler_tags": ["ghosts"]},
				"spawns": [
					{"kit": "lure", "archetype": "glint", "sprite": "w_ember", "marker": "l", "count": 2, "speed": 1.0, "damage": 0, "hold_seconds": 1.0, "needs_help": false},
					{"kit": "bystander", "archetype": "hungry_ghost", "sprite": "hungry_ghost", "marker": "x", "count": 1, "speed": 1.0, "damage": 0, "hold_seconds": 1.0, "needs_help": true},
				],
				"trap": {"type": "lure_drain", "amount": 0.08},
				"exits": [{"type": "hold_lure", "seconds": 4.0}, {"type": "tend", "seconds": 0}],
				"karma": [{"event": "stance:pursue:glint", "key": "craving", "weight": 0.5}, {"event": "helped", "key": "responsiveness", "weight": 0.6}],
				"sprites": [{"id": "w_ember", "palette": ["#ffb040", "#ff6020", "#fff0c0"],
					"rows": ["..0..", ".010.", "01210", ".010.", "..0.."]}],
			}
		"asuras":
			return {
				"reason": "Fast fire and comparison; a quieter arena where the one protected person matters more than rank.",
				"id": "asuras_ash_parade", "realm": "asuras", "name": "The Ash Parade",
				"entry_text": "Someone stands between the soldiers. They are not armed.",
				"profile": {"palette": "asuras", "textures": "asuras", "resolution": "high", "fog_color": "#202020",
					"fog_start": 6.0, "fog_end": 40.0, "dither": 0.0, "light": 1.1, "grade": "#ffffff", "speed_scale": 1.1},
				"layout": {"shape": "loop", "start": "as_entry", "exit": "lm_gate", "middle": "as_arena", "filler_tags": ["any"]},
				"spawns": [
					{"kit": "pursuer", "archetype": "soldier", "sprite": "asura_soldier", "marker": "m", "count": 3, "speed": 2.8, "damage": 8, "hold_seconds": 1.2, "needs_help": false},
					{"kit": "bystander", "archetype": "protected", "sprite": "asura_protected", "marker": "b", "count": 1, "speed": 1.0, "damage": 0, "hold_seconds": 1.0, "needs_help": true},
				],
				"trap": {"type": "snake", "amount": 6.0},
				"exits": [{"type": "tend", "seconds": 0}, {"type": "hold_pursuer", "seconds": 1.2}],
				"karma": [{"event": "stance:attack:soldier", "key": "comparison", "weight": 0.4}],
				"sprites": [],
			}
	return {
		"reason": "The digest shows retreat and panic fire; demons here multiply, and a sufferer waits in the dead end.",
		"id": "hell_cold_furnace", "realm": "hell", "name": "The Cold Furnace",
		"entry_text": "The fire here gives no heat. Something waits in it.",
		"profile": {"palette": "hell", "textures": "hell_cold", "resolution": "low", "fog_color": "#0a1420",
			"fog_start": 3.0, "fog_end": 18.0, "dither": 0.5, "light": 0.8, "grade": "#c0d8ff", "speed_scale": 1.0},
		"layout": {"shape": "loop", "start": "hell_start", "exit": "lm_gate", "middle": "lm_dead_end", "filler_tags": ["hell", "any"]},
		"spawns": [
			{"kit": "pursuer", "archetype": "warden", "sprite": "warden_ox", "marker": "m", "count": 2, "speed": 2.4, "damage": 10, "hold_seconds": 1.0, "needs_help": false},
			{"kit": "bystander", "archetype": "sufferer", "sprite": "messenger_sick", "marker": "x", "count": 1, "speed": 1.0, "damage": 0, "hold_seconds": 1.0, "needs_help": true},
		],
		"trap": {"type": "multiply_on_kill", "amount": 2},
		"exits": [{"type": "hold_pursuer", "seconds": 1.0}, {"type": "tend", "seconds": 0}],
		"karma": [{"event": "stance:hold:warden", "key": "aversion", "weight": -0.4}, {"event": "stance:retreat:warden", "key": "aversion", "weight": 0.6}],
		"sprites": [],
	}

static func body() -> Dictionary:
	return {
		"reason": "A hare sees widely but only what is close; the creature in trouble shows itself to a body that stops.",
		"id": "hare", "name": "hare", "card": "none", "life_min": 60, "life_max": 110,
		"speed_scale": 1.4, "fov_deg": 130, "eye_height": 0.4, "light": 1.0, "post": ["vignette"],
		"sense_type": "sight", "sense_value": 5.0,
		"steer_type": "none", "steer_strength": 0, "steer_max": 0, "steer_falloff": 6,
		"death_type": "clock", "death_per_action": 0, "death_decay": 0, "death_with": "none", "death_radius": 0,
	}

static func _blank(kind: String, reason: String) -> Dictionary:
	return {"reason": reason, "kind": kind, "kit": "none", "archetype": "none", "sprite": "none", "position": "none",
		"lifetime": 0, "needs_help": false, "echo_source": "none", "clip": 0, "signature": "none", "text": "",
		"where": "none", "quote_id": 0, "target": "none", "tint": "#ffffff", "swap_archetype": "none", "bleed": "none"}

## A rotation of canned interventions (all valid without clips or bleeds).
static func interventions() -> Array:
	var a := _blank("place_salient", "The lure they chased two lives ago returns as a creature in need.")
	a.merge({"kit": "bystander", "archetype": "creature", "sprite": "animal_trapped", "position": "ahead_unseen", "lifetime": 40.0, "needs_help": true}, true)
	var b := _blank("text", "They held still here once before.")
	b.merge({"text": "You have stood here before.", "where": "whisper"}, true)
	var c := _blank("place_salient", "A small light at the edge of sight, to see whether they chase it.")
	c.merge({"kit": "lure", "archetype": "glint", "sprite": "ghost_glint", "position": "near_player", "lifetime": 20.0}, true)
	var d := _blank("emphasise", "Draw the eye to what they keep running from.")
	d.merge({"target": "nearest_pursuer", "tint": "#a0c0ff"}, true)
	var e := _blank("text", "A line for the one who keeps firing.")
	e.merge({"quote_id": 3, "where": "wall"}, true)
	var f := _blank("replay_echo", "Their own panic, played back in a landmark.")
	f.merge({"echo_source": "signature", "signature": "panic_spray", "position": "landmark", "lifetime": 12.0}, true)
	return [a, b, c, d, e, f]

static func noop() -> Dictionary:
	return {"reason": "Nothing fitting yet; let the life breathe."}

## The tool call the mock makes for a job. n: a call counter (deterministic).
## job: {kind, likely_next: [realm...]}
static func answer(job: Dictionary, n: int) -> Dictionary:
	if String(job.get("kind", "")) == "synchronicity":
		var list := interventions()
		if n % 4 == 3:
			return {"tool": WeaverSchema.TOOL_NOOP, "input": noop()}
		return {"tool": WeaverSchema.TOOL_SYNC, "input": list[n % list.size()]}
	for r in job.get("likely_next", []):
		if r == "animals":
			var b := body()
			b["id"] = "hare" if n == 0 else "hare_%d" % n
			return {"tool": WeaverSchema.TOOL_BODY, "input": b}
		if WeaverSchema.v("variant_realms", []).has(r):
			var v := variant(String(r))
			if n > 0:
				v["id"] = "%s_%d" % [v["id"], n]
				for s in v["sprites"]:
					s["id"] = "%s_%d" % [s["id"], n]
				for s in v["spawns"]:
					if String(s["sprite"]).begins_with("w_"):
						s["sprite"] = "%s_%d" % [s["sprite"], n]
			return {"tool": WeaverSchema.TOOL_VARIANT, "input": v}
	return {"tool": WeaverSchema.TOOL_NOOP, "input": noop()}

## Wrap a tool call in a Messages API reply (what the HTTP body would be).
static func reply(tool: String, input: Dictionary, with_fallback := false) -> String:
	var content := [{"type": "thinking", "thinking": "", "signature": "mock"}]
	if with_fallback:
		content.append({"type": "fallback", "model": "claude-opus-5"})
	content.append({"type": "tool_use", "id": "toolu_mock", "name": tool, "input": input})
	return JSON.stringify({"id": "msg_mock", "type": "message", "role": "assistant", "model": "claude-opus-5-5",
		"content": content, "stop_reason": "tool_use", "stop_details": null,
		"usage": {"input_tokens": 812, "cache_creation_input_tokens": 0, "cache_read_input_tokens": 4100, "output_tokens": 240}})

static func refusal_reply() -> String:
	return JSON.stringify({"id": "msg_mock", "type": "message", "role": "assistant", "model": "claude-opus-5-5",
		"content": [], "stop_reason": "refusal", "stop_details": {"type": "refusal", "category": "cyber", "explanation": "mock"},
		"usage": {"input_tokens": 10, "output_tokens": 0}})

static func max_tokens_reply() -> String:
	return JSON.stringify({"id": "msg_mock", "type": "message", "role": "assistant", "model": "claude-opus-5-5",
		"content": [{"type": "thinking", "thinking": ""}], "stop_reason": "max_tokens", "stop_details": null,
		"usage": {"input_tokens": 10, "output_tokens": 4000}})

static func error_reply(type: String, message: String) -> String:
	return JSON.stringify({"type": "error", "error": {"type": type, "message": message}})
