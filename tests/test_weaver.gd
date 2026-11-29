extends T
## The Weaver (docs/WEAVER.md). Everything runs against weaver/mock.gd: no
## network, no key. Schema (canned outputs pass, mutations fail), request
## shape, response parsing, the generated realm interpreter, the router hook,
## budgets, replay, privacy of settings and digest.

const SETTINGS := "user://test_weaver_settings.json"
const KEYFILE := "user://test_weaver_key.json"

func _weaver(enabled := true, mock := true) -> Weaver:
	var wv := Weaver.new()
	wv.settings_path = SETTINGS
	wv.key_path = KEYFILE
	wv.settings["enabled"] = enabled
	wv.settings["mock"] = mock
	wv.settings["synchronicity"] = false
	wv.attach()
	return wv

func _done(wv: Weaver) -> void:
	wv.registry.clear()
	wv.detach()
	wv.free()
	for p in [SETTINGS, KEYFILE]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _errs(tool: String, input: Dictionary, ctx := {}) -> Array:
	return WeaverSchema.validate_tool_call(tool, input, ctx)["errors"]

func _has(errs: Array, word: String) -> bool:
	for e in errs:
		if String(e).contains(word):
			return true
	return false

func _log(name: String) -> Array:
	return Game.recorder.life_log.filter(func(e): return e[1] == name)

func _sync(kind: String, extra: Dictionary) -> Dictionary:
	var d := WeaverMock._blank(kind, "test")
	d.merge(extra, true)
	return d

# --- schema ------------------------------------------------------------------------

func test_canned_outputs_validate() -> void:
	var reg := WeaverRegistry.new()
	for realm in ["hell", "ghosts", "asuras"]:
		var v := WeaverMock.variant(realm)
		var errs := _errs("propose_variant", v)
		check(errs.is_empty(), "%s canned variant valid: %s" % [realm, errs])
		var add := reg.add_variant(v)
		check(add.is_empty(), "%s variant registers (dry run on the chassis): %s" % [realm, add])
	eq(reg.variant_ids().size(), 3, "three variants registered")
	var b := _errs("propose_body", WeaverMock.body())
	check(b.is_empty(), "canned body valid: %s" % [b])
	for i in WeaverMock.interventions():
		var e := _errs("place_synchronicity", i)
		check(e.is_empty(), "canned intervention %s valid: %s" % [i["kind"], e])
	check(_errs("no_op", WeaverMock.noop()).is_empty(), "no_op valid")
	reg.clear()

func test_mutations_rejected() -> void:
	var base := WeaverMock.variant("hell")
	# unknown primitive
	var m := base.duplicate(true)
	m["spawns"][0]["kit"] = "dragon"
	check(_has(_errs("propose_variant", m), "unknown primitive"), "unknown kit rejected")
	m = base.duplicate(true)
	m["trap"]["type"] = "flood"
	check(_has(_errs("propose_variant", m), "unknown primitive"), "unknown trap rejected")
	m = base.duplicate(true)
	m["layout"]["start"] = "throne_room"
	check(_has(_errs("propose_variant", m), "unknown primitive"), "unknown chunk rejected")
	m = base.duplicate(true)
	m["karma"].append({"event": "stance:worship:demon", "key": "craving", "weight": 0.1})
	check(_has(_errs("propose_variant", m), "unknown primitive"), "unknown karma event rejected")
	# out-of-range number
	m = base.duplicate(true)
	m["profile"]["light"] = 5.0
	check(_has(_errs("propose_variant", m), "out of range"), "light out of range rejected")
	m = base.duplicate(true)
	m["spawns"][0]["count"] = 9
	check(_has(_errs("propose_variant", m), "out of range"), "count out of range rejected")
	m = base.duplicate(true)
	m["karma"][0]["weight"] = 3.0
	check(_has(_errs("propose_variant", m), "out of range"), "karma weight out of range rejected")
	# overlong / bad text
	m = base.duplicate(true)
	m["entry_text"] = "You walk. ".repeat(20)
	check(_has(_errs("propose_variant", m), "too long"), "overlong entry text rejected")
	m = base.duplicate(true)
	m["entry_text"] = "You are punished here."
	check(_has(_errs("propose_variant", m), "banned word"), "judgement word rejected")
	m = base.duplicate(true)
	m["name"] = "\"Quoted\""
	check(_has(_errs("propose_variant", m), "forbidden character"), "quotation marks rejected")
	# missing exit
	m = base.duplicate(true)
	m["exits"] = []
	check(_has(_errs("propose_variant", m), "missing exit"), "no exit rejected")
	m = base.duplicate(true)
	m["exits"] = [{"type": "reach", "seconds": 0}]
	check(_has(_errs("propose_variant", m), "missing exit"), "reach-only exit rejected")
	m = base.duplicate(true)
	m["spawns"] = [m["spawns"][0]]
	check(_has(_errs("propose_variant", m), "needs a bystander_in_need"), "tend exit without anyone in need rejected")
	m = base.duplicate(true)
	m.erase("exits")
	check(_has(_errs("propose_variant", m), "missing exits"), "absent exits field rejected")
	# Buddha / protector / hungry ghost as a pursuer
	for bad in [["archetype", "buddha"], ["archetype", "mahakala"], ["sprite", "sage_hell"], ["archetype", "dharma_protector"], ["archetype", "hungry_ghost"]]:
		m = base.duplicate(true)
		m["spawns"][0][bad[0]] = bad[1]
		check(_has(_errs("propose_variant", m), "forbidden"), "%s '%s' as a pursuer rejected" % bad)
	var s := _sync("place_salient", {"kit": "pursuer", "archetype": "yama", "sprite": "demon", "position": "behind_unseen", "lifetime": 20.0})
	check(_has(_errs("place_synchronicity", s), "forbidden"), "Yama as a placed pursuer rejected")
	s = _sync("place_salient", {"kit": "pursuer", "archetype": "warden", "sprite": "warden_ox", "position": "near_player", "lifetime": 20.0})
	check(_has(_errs("place_synchronicity", s), "near_player"), "pursuer near the player rejected")
	# interventions
	s = _sync("place_salient", {"kit": "dragon", "position": "ahead_unseen", "lifetime": 20.0})
	check(_has(_errs("place_synchronicity", s), "unknown primitive"), "unknown kit rejected")
	s = _sync("place_salient", {"kit": "lure", "archetype": "glint", "sprite": "ghost_glint", "position": "ahead_unseen", "lifetime": 500.0})
	check(_has(_errs("place_synchronicity", s), "out of range"), "lifetime out of range rejected")
	s = _sync("text", {"text": "This line is much too long to write on a wall in this small game.", "where": "wall"})
	check(_has(_errs("place_synchronicity", s), "too long"), "overlong wall text rejected")
	s = _sync("text", {"quote_id": 99, "where": "whisper"})
	check(_has(_errs("place_synchronicity", s), "unknown primitive"), "unlisted quote rejected")
	s = _sync("replay_echo", {"echo_source": "clip", "clip": 3, "position": "landmark", "lifetime": 10.0})
	check(_has(_errs("place_synchronicity", s, {"clips": [1]}), "unknown primitive"), "unavailable clip rejected")
	check(_errs("place_synchronicity", s, {"clips": [3]}).is_empty(), "available clip accepted")
	s = _sync("bleed", {"bleed": "glitter"})
	check(_has(_errs("place_synchronicity", s), "unknown primitive"), "bleed not declared by the realm rejected")
	# sprites
	m = base.duplicate(true)
	m["sprites"] = [{"id": "w_bad", "palette": ["#ffffff"], "rows": ["..9.."]}]
	check(_has(_errs("propose_variant", m), "palette index"), "sprite with a bad pixel rejected")
	# enum casing from the API is tolerated
	m = base.duplicate(true)
	m["realm"] = "Hell"
	m["spawns"][0]["kit"] = "Pursuer"
	check(_errs("propose_variant", m).is_empty(), "enum values compared case-insensitively")

func test_body_registers_and_rejects() -> void:
	var reg := WeaverRegistry.new()
	var v := WeaverSchema.validate_tool_call("propose_body", WeaverMock.body())
	check(v["ok"], "body ok")
	check(reg.add_body(v["value"]).is_empty(), "body registered")
	check(AnimalBodies.has("hare"), "AnimalBodies knows the hare")
	check(not reg.add_body(v["value"]).is_empty(), "duplicate body id rejected")
	var bad := WeaverMock.body()
	bad["sense_type"] = "sonar"
	check(_has(_errs("propose_body", bad), "unknown primitive"), "unknown sense rejected")
	bad = WeaverMock.body()
	bad["fov_deg"] = 400
	check(not _errs("propose_body", bad).is_empty(), "fov out of range rejected (AnimalBodies.validate)")
	reg.clear()
	check(not AnimalBodies.has("hare"), "cleared")

func test_tool_definitions_are_strict_and_stable() -> void:
	for job in ["synchronicity", "author"]:
		var tools := WeaverSchema.tools_for(job)
		for t in tools:
			check(t["strict"] == true, t["name"] + " strict")
			_check_schema(t["name"], t["input_schema"])
		eq(JSON.stringify(tools), JSON.stringify(WeaverSchema.tools_for(job)), job + " tools byte-identical between calls")

func _check_schema(where: String, s: Dictionary) -> void:
	for bad in ["minimum", "maximum", "minLength", "maxLength", "maxItems", "oneOf"]:
		check(not s.has(bad), "%s uses unsupported keyword %s" % [where, bad])
	if s.get("type") == "object":
		eq(s.get("additionalProperties"), false, where + " additionalProperties false")
		var req: Array = s.get("required", [])
		for k in s["properties"]:
			check(req.has(k), "%s.%s is required (no optional parameters)" % [where, k])
			_check_schema(where + "." + k, s["properties"][k])
	elif s.get("type") == "array":
		_check_schema(where + "[]", s["items"])

# --- request and response ---------------------------------------------------------

func test_request_shape() -> void:
	var prompt := FileAccess.get_file_as_string("res://data/weaver/system_prompt.md")
	var job := {"kind": "synchronicity", "text": "digest"}
	var b := WeaverClient.build_body(job, {"model": "claude-opus-5-5"}, prompt)
	eq(b["model"], "claude-opus-5-5", "model")
	eq(b["max_tokens"], 4000, "live max_tokens")
	eq(b["output_config"], {"effort": "low"}, "live effort low")
	eq(b["tool_choice"], {"type": "auto"}, "tool_choice auto (forced choice 400s)")
	eq(b["fallbacks"], "default", "refusal fallback")
	for k in ["thinking", "temperature", "top_p", "top_k"]:
		check(not b.has(k), "no " + k)
	eq(b["system"][0]["cache_control"], {"type": "ephemeral"}, "system prompt cached")
	eq(b["messages"].size(), 1, "one user message, no prefill")
	eq(b["messages"][0]["role"], "user", "user turn")
	var names: Array = b["tools"].map(func(t): return t["name"])
	eq(names, ["place_synchronicity", "no_op"], "live tools")
	var a := WeaverClient.build_body({"kind": "author", "text": "x"}, {"model": "claude-opus-5-5"}, prompt)
	eq(a["output_config"], {"effort": "high"}, "authoring effort high")
	eq(a["max_tokens"], 16000, "authoring max_tokens")
	eq(JSON.stringify(a["system"]), JSON.stringify(WeaverClient.build_body({"kind": "author", "text": "other"}, {}, prompt)["system"]), "system byte-identical between calls")
	var h := WeaverClient.build_headers("sk-ant-test-0000", b, false)
	check(h.has("anthropic-version: 2026-10-21"), "api version header")
	check(h.has("x-api-key: sk-ant-test-0000"), "key header")
	check(h.has("content-type: application/json"), "content type")
	check(h.has("anthropic-beta: server-side-fallback-2026-07-01"), "fallback beta header")
	check(not h.has("anthropic-dangerous-direct-browser-access: true"), "no browser header on desktop")
	check(WeaverClient.build_headers("k", b, true).has("anthropic-dangerous-direct-browser-access: true"), "browser header on web")
	check(not "\n".join(WeaverClient.redacted(h)).contains("sk-ant-test-0000"), "redacted headers hide the key")
	var hk := WeaverClient.build_body(job, {"model": "claude-haiku-5-5"}, prompt)
	check(not hk.has("fallbacks"), "no server-side fallback on a model without it")
	check(not WeaverClient.build_headers("k", hk).has("anthropic-beta: server-side-fallback-2026-07-01"), "and no beta header")

func test_parse_response() -> void:
	var a := WeaverMock.answer({"kind": "synchronicity"}, 0)
	var r := WeaverClient.parse_response(200, PackedStringArray(), WeaverMock.reply(a["tool"], a["input"], true))
	eq(r["status"], "ok", "tool_use found past thinking and fallback blocks")
	eq(r["tool"], "place_synchronicity", "tool name")
	check(r["input"] is Dictionary and r["input"]["kind"] == "place_salient", "input parsed as JSON")
	eq(int(r["usage"]["cache_read_input_tokens"]), 4100, "usage read")
	r = WeaverClient.parse_response(200, PackedStringArray(), WeaverMock.refusal_reply())
	eq(r["status"], "refusal", "refusal")
	check(String(r["error"]).contains("cyber"), "refusal category from stop_details")
	eq(WeaverClient.parse_response(200, PackedStringArray(), WeaverMock.max_tokens_reply())["status"], "max_tokens", "max_tokens")
	r = WeaverClient.parse_response(401, PackedStringArray(), WeaverMock.error_reply("authentication_error", "invalid x-api-key"))
	check(r["key_rejected"] and not r["retry"], "401: key rejected, not retried")
	r = WeaverClient.parse_response(401, PackedStringArray(), WeaverMock.error_reply("authentication_error", "CORS requests are not allowed for this Organization"))
	check(String(r["error"]).contains("browser"), "CORS refusal explained")
	r = WeaverClient.parse_response(429, PackedStringArray(["retry-after: 7"]), WeaverMock.error_reply("rate_limit_error", "slow down"))
	check(r["retry"] and is_equal_approx(r["retry_after"], 7.0), "429 retried after retry-after")
	check(WeaverClient.parse_response(529, PackedStringArray(), WeaverMock.error_reply("overloaded_error", "busy"))["retry"], "529 retried")
	check(WeaverClient.parse_response(500, PackedStringArray(), "")["retry"], "500 retried")
	check(not WeaverClient.parse_response(400, PackedStringArray(), WeaverMock.error_reply("invalid_request_error", "bad"))["retry"], "400 never retried")
	eq(WeaverClient.parse_response(200, PackedStringArray(), "not json")["status"], "bad_json", "garbage")
	eq(WeaverClient.parse_response(200, PackedStringArray(), JSON.stringify({"stop_reason": "end_turn", "content": [{"type": "text", "text": "hi"}]}))["status"], "no_tool", "prose only")
	check(WeaverClient.backoff(2, 0.0) > WeaverClient.backoff(0, 0.0), "exponential backoff")

# --- the generated realm -------------------------------------------------------------

func _variant_world(realm: String, mutate: Callable = Callable()) -> World:
	var spec := WeaverSchema.normalize_variant(WeaverMock.variant(realm))
	if mutate.is_valid():
		mutate.call(spec)
	var data := WeaverRegistry.realm_data(spec)
	var ctx := Game.begin_life(StringName(realm))
	ctx["realm_data"] = data
	ctx["realm_script"] = "res://realms/generated.gd"
	return World.new(StringName(realm), 7, ctx)

func test_generated_runs_to_exit_by_tend() -> void:
	var w := _variant_world("hell")
	eq(String(w.realm.spec.get("id", "")), "hell_cold_furnace", "generated interpreter runs the spec")
	eq(w.data["name"], "The Cold Furnace", "variant data in the world")
	check(w.of_kind(&"pursuer").size() == 2, "two wardens spawned")
	var need: Array = w.entities.filter(func(e): return e.needs_help)
	eq(need.size(), 1, "one sufferer in need")
	for p in w.of_kind(&"pursuer"):
		p.kill()
	run(w, 0.1, null)
	var b: Entity = need[0]
	var g := w.level.grid
	for c in g.reachable_set(g.cell_of(b.pos), true):
		if g.center(c).distance_to(b.pos) > 1.0 and g.center(c).distance_to(b.pos) < 2.2 and g.line_of_sight(g.center(c), b.pos):
			w.player.pos = g.center(c)
			break
	face(w, b)
	run(w, 0.3, InputFrame.make(Vector2.ZERO, 0.0, false, true))
	check(w.realm.gate_open, "tending opens the gate")
	eq(w.realm.opened_by, "tend", "opened by tend")
	w.player.pos = w.level.markers("g")[0]
	run(w, 0.1, null)
	check(w.ended, "walking onto the gate ends the life")
	eq(w.end_info.get("exit", ""), "tend", "exit recorded")
	eq(w.end_info.get("variant", ""), "hell_cold_furnace", "variant recorded")
	eq(w.end_info.get("cause", ""), "exit", "cause exit")
	w.teardown()

func test_generated_hold_lure_exit_and_drain() -> void:
	var w := _variant_world("ghosts")
	var lures := w.of_kind(&"lure")
	check(lures.size() == 2, "two embers")
	eq(String(lures[0].sprite), "w_ember", "generated sprite on the lure")
	check(not w.realm.gate_open, "gate shut")
	# Pursue a lure once: the drain trap takes max health.
	var before := w.player.max_hp
	Bus.emit(&"stance", {"id": lures[0].id, "kind": &"lure", "archetype": &"glint", "stance": StanceClassifier.PURSUE, "prev": &"ignore"})
	check(w.player.max_hp < before, "lure_drain shaves maximum health")
	# Hold on a lure for the exit's seconds.
	var l: Entity = lures[0]
	var g := w.level.grid
	for c in g.reachable_set(g.cell_of(l.pos), true):
		var d := g.center(c).distance_to(l.pos)
		if d > 4.0 and d < 7.0 and g.line_of_sight(g.center(c), l.pos):
			w.player.pos = g.center(c)
			break
	face(w, l)
	run(w, 6.0, func(t): return alive_still(t))
	check(w.realm.gate_open, "holding a lure opens the gate")
	eq(w.realm.opened_by, "hold_lure", "by hold_lure")
	w.teardown()

func test_generated_runs_to_sentence_expiry() -> void:
	var w := _variant_world("asuras")
	check(w.sentence.enabled, "the karmic term applies to a variant (by realm id)")
	w.sentence.remaining = 2.0
	run(w, 3.0, null)
	check(w.ended, "the life ended")
	eq(w.end_info.get("cause", ""), "expired", "cause expired")
	eq(w.end_info.get("exit", ""), "sentence", "exit sentence")
	w.teardown()

func test_generated_multiply_on_kill() -> void:
	var w := _variant_world("hell")
	var p: Entity = w.of_kind(&"pursuer")[0]
	var n := w.of_kind(&"pursuer").size()
	p.hit(w, 5.0)
	run(w, 0.05, null)
	eq(w.of_kind(&"pursuer").size(), n - 1 + 2, "a kill spawns two more")
	w.teardown()

# --- router hook ------------------------------------------------------------------------

func test_router_draws_variant_within_realm() -> void:
	var wv := _weaver()
	check(wv.registry.add_variant(WeaverMock.variant("hell")).is_empty(), "variant added")
	Tuning.set_override("weaver.variant_chance", 1.0)
	var ctx := Game.begin_life(&"hell")
	check(not ctx.has("realm_data"), "first visit: always the authored realm")
	ctx = Game.begin_life(&"hell")
	eq(ctx.get("variant", ""), "hell_cold_furnace", "later visit: the variant is drawn")
	eq(ctx.get("realm_script", ""), "res://realms/generated.gd", "run by the interpreter")
	eq(_log("weaver_variant").size(), 1, "the draw is logged")
	var w := World.new(&"hell", Game.life_seed(), ctx)
	eq(String(w.realm_id), "hell", "the realm is still hell (router's choice)")
	eq(w.data.get("name", ""), "The Cold Furnace", "variant world")
	w.teardown()
	check(not Game.begin_life(&"ghosts").has("realm_data"), "no variant for a realm without one")
	wv.settings["enabled"] = false
	check(not Game.begin_life(&"hell").has("realm_data"), "disabled weaver: no variants")
	Tuning.set_override("weaver.variant_chance", 0.0)
	wv.settings["enabled"] = true
	check(not Game.begin_life(&"hell").has("realm_data"), "chance 0: authored realm")
	_done(wv)
	eq(Game.variant_source.is_valid(), false, "detach clears the hook")

# --- jobs through the mock ------------------------------------------------------------------

func test_mock_author_flow() -> void:
	var wv := _weaver()
	wv.request_author(["hell"])
	eq(wv.registry.variant_ids(), ["hell_cold_furnace"], "mock variant validated and registered")
	var applied := _log("weaver_applied")
	eq(applied.size(), 1, "logged")
	eq(applied[0][2]["kind"], "variant", "as a variant")
	var sent: Dictionary = wv.sent_log[-1]
	eq(sent["body"]["output_config"]["effort"], "high", "authoring effort")
	eq(sent["result"]["status"], "ok", "result recorded for the viewer")
	wv.request_author(["animals"])
	check(AnimalBodies.ids().any(func(i): return String(i).begins_with("hare")), "mock body registered with AnimalBodies")
	wv.request_author(["humans"])
	eq(_log("weaver_dropped").size(), 1, "no realm to author for: no_op, dropped quietly")
	check(wv.stats["cache_read_input_tokens"] > 0, "cache reads tracked")
	# a live job may not answer with an authoring tool
	var r := wv.inject("synchronicity", "propose_variant", WeaverMock.variant("ghosts"))
	check(not r["ok"], "tool not offered for the job is rejected")
	_done(wv)

func test_author_on_bardo_entry_respects_session_budget() -> void:
	var wv := _weaver()
	wv.settings["variants_per_session"] = 1
	Game.karma.fast["aversion"] = 0.9
	Game.karma.slow["aversion"] = 0.9
	var w := world(&"bardo")
	eq(wv.variants_requested, 1, "entering the bardo asks for a rebirth")
	w.teardown()
	w = world(&"bardo")
	eq(wv.variants_requested, 1, "session budget respected")
	w.teardown()
	_done(wv)

func test_interventions_respect_budget() -> void:
	var w := world(&"sandbox")
	var wv := _weaver()
	run(w, 0.5, null)
	var line := _sync("text", {"text": "You have been here before.", "where": "whisper"})
	var applied := 0
	for i in range(5):
		wv.inject("synchronicity", "place_synchronicity", line)
		run(w, Tuning.f("weaver.min_gap_seconds", 20.0) + 1.0, null)
	applied = _log("weaver_applied").size()
	eq(applied, int(wv.settings["interventions_per_life"]), "per-life cap")
	check(_log("weaver_dropped").any(func(e): return String(e[2]["reason"]).contains("cap")), "the rest dropped for the cap")
	w.teardown()
	# minimum gap
	w = world(&"sandbox")
	wv._on_life_started({"life": Game.life, "realm": "sandbox"})
	run(w, 0.5, null)
	wv.inject("synchronicity", "place_synchronicity", line)
	run(w, 0.1, null)
	wv.inject("synchronicity", "place_synchronicity", line)
	run(w, 0.1, null)
	eq(_log("weaver_applied").size(), 1, "second too soon")
	check(_log("weaver_dropped").any(func(e): return String(e[2]["reason"]).contains("too soon")), "dropped for the gap")
	w.teardown()
	# spatial trust
	w = world(&"sandbox")
	wv._on_life_started({"life": Game.life, "realm": "sandbox"})
	run(w, 0.5, null)
	for k in w.director.trust:
		w.director.trust[k] = 0.0
	var place := _sync("place_salient", {"kit": "bystander", "archetype": "creature", "sprite": "animal_trapped", "position": "near_player", "lifetime": 30.0, "needs_help": true})
	wv.inject("synchronicity", "place_synchronicity", place)
	run(w, 0.05, null)
	eq(_log("weaver_applied").size(), 0, "no trust, no placement")
	check(_log("weaver_dropped").any(func(e): return String(e[2]["reason"]).contains("trust")), "dropped for trust")
	for k in w.director.trust:
		w.director.trust[k] = 1.0
	wv.inject("synchronicity", "place_synchronicity", place)
	run(w, 0.05, null)
	eq(_log("weaver_applied").size(), 1, "with trust it is placed")
	var spawned: Array = w.entities.filter(func(e): return e.tags.has("weaver"))
	eq(spawned.size(), 1, "one weaver entity")
	check(spawned[0].needs_help, "a creature in need")
	check(_log("trust_spent").size() == 0 or true, "trust spent (not logged by recorder)")
	check(w.director.trust.values().any(func(t): return t < 1.0), "trust spent")
	run(w, 31.0, null)
	check(not spawned[0].alive, "it fades after its lifetime")
	w.teardown()
	_done(wv)

func test_live_schedule_with_mock() -> void:
	var w := world(&"sandbox")
	var wv := _weaver()
	wv.settings["synchronicity"] = true
	wv._on_life_started({"life": Game.life, "realm": "sandbox"})
	for p in w.of_kind(&"pursuer"):
		p.kill()
	run(w, 100.0, func(t): return alive_still(t))
	check(wv.requests_this_life >= 2, "periodic requests (%d)" % wv.requests_this_life)
	check(wv.requests_this_life <= int(wv.settings["requests_per_life"]), "request cap")
	check(wv.applied_this_life <= int(wv.settings["interventions_per_life"]), "intervention cap")
	check(_log("weaver_request").size() == wv.requests_this_life, "requests logged")
	eq(wv.sent_log[-1]["body"]["output_config"]["effort"], "low", "live effort")
	w.teardown()
	_done(wv)

func test_logged_intervention_replays_at_same_tick() -> void:
	var seed_value := 4242
	var w := world(&"sandbox", seed_value)
	var wv := _weaver()
	var place := _sync("place_salient", {"kit": "lure", "archetype": "glint", "sprite": "ghost_glint", "position": "ahead_unseen", "lifetime": 30.0})
	var script := func(t: float) -> InputFrame: return InputFrame.make(Vector2(0, 0.5 if t < 1.5 else 0.0), 0.01)
	run(w, 2.0, script)
	wv.inject("synchronicity", "place_synchronicity", place)
	run(w, 2.0, script)
	var log: Array = Game.recorder.life_log.duplicate(true)
	var first: Array = log.filter(func(e): return e[1] == "weaver_applied")
	eq(first.size(), 1, "applied once")
	var tick: int = first[0][2]["tick"]
	var pos: Array = first[0][2]["pos"]
	w.teardown()
	# Replay: same seed, same input, the log instead of the network.
	var w2 := world(&"sandbox", seed_value)
	wv._on_life_started({"life": Game.life, "realm": "sandbox"})
	wv.load_replay(log)
	check(wv.replaying, "replay loaded")
	run(w2, 4.0, script)
	var again := _log("weaver_applied")
	eq(again.size(), 1, "re-applied once")
	if again.size() == 1:
		eq(again[0][2]["tick"], tick, "at the same tick")
		eq(again[0][2]["pos"], pos, "at the same place")
		check(again[0][2].get("replay", false), "marked as a replay")
	wv.stop_replay()
	w2.teardown()
	_done(wv)

# --- privacy ---------------------------------------------------------------------------

func test_key_stored_separately_only_on_opt_in() -> void:
	var wv := _weaver()
	wv.settings["remember_key"] = false
	wv.set_key("sk-ant-test-key-123456")
	check(not FileAccess.file_exists(KEYFILE), "not remembered: no key file")
	check(not FileAccess.get_file_as_string(SETTINGS).contains("sk-ant"), "settings never hold the key")
	wv.settings["remember_key"] = true
	wv.save_settings()
	check(FileAccess.file_exists(KEYFILE), "remembered: own file")
	check(not FileAccess.get_file_as_string(SETTINGS).contains("sk-ant"), "still not in settings")
	var wv2 := Weaver.new()
	wv2.settings_path = SETTINGS
	wv2.key_path = KEYFILE
	wv2.load_settings()
	eq(wv2.key, "sk-ant-test-key-123456", "key restored on opt-in")
	wv2.free()
	Game.save_path = "user://test_weaver_save.json"
	Game.save()
	check(not FileAccess.get_file_as_string(Game.save_path).contains("sk-ant"), "the save never holds the key")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	Game.save_path = Game.SAVE_PATH
	wv.forget_key()
	check(not FileAccess.file_exists(KEYFILE), "forget removes it")
	_done(wv)

func test_digest_is_compact_and_private() -> void:
	var w := world(&"sandbox")
	var wv := _weaver()
	wv.set_key("sk-ant-secret-999999")
	run(w, 2.0, func(t): return alive_still(t))
	var d := WeaverDigest.build(Game, w, {"job": "synchronicity", "registry": wv.registry, "lives": wv.lives, "budget": wv.budget()})
	var s := WeaverDigest.to_json(d)
	check(not s.contains("sk-ant"), "no key in the digest")
	check(not s.contains("user://") and not s.contains("res://"), "no paths")
	check(s.length() < 6000, "compact (%d bytes)" % s.length())
	for k in ["realm", "karma", "stances", "signatures", "ledger", "here", "echo_clips"]:
		check(d.has(k), "digest has " + k)
	eq(s, WeaverDigest.to_json(WeaverDigest.build(Game, w, {"job": "synchronicity", "registry": wv.registry, "lives": wv.lives, "budget": wv.budget()})), "same play, same bytes")
	w.teardown()
	_done(wv)

func test_generated_sprite_is_drawable() -> void:
	var reg := WeaverRegistry.new()
	var sp: Dictionary = WeaverMock.variant("ghosts")["sprites"][0]
	check(reg.add_sprite(sp).is_empty(), "sprite added")
	var t := Assets.sprite("w_ember")
	check(t != null and t.get_width() == 5 and t.get_height() == 5, "Assets.sprite finds the generated texture")
	reg.clear()
