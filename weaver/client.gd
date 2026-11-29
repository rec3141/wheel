class_name WeaverClient
extends Node
## Raw HTTP client for POST https://api.anthropic.com/v1/messages (GDScript
## has no official SDK). One request per job, non-streaming, with tools the
## model must answer through. Builds the request (build_body, build_headers),
## sends it with HTTPRequest, retries 429/5xx with backoff (never 400),
## reports 401 as "key rejected", and parses the reply (parse_response):
## stop_reason first, then the tool_use block (thinking and fallback blocks
## are skipped). The parsing and building are static so tests run them
## against mock.gd without a network.
##
## In a web export the browser sends a CORS preflight; the API accepts a
## direct browser request only with `anthropic-dangerous-direct-browser-access:
## true`. The key then lives in the player's own browser, which is acceptable
## for bring-your-own-key; it is never sent anywhere but api.anthropic.com.

signal finished(job_id: int, result: Dictionary)

var key := ""
var _busy: Dictionary = {}   ## job_id -> true

static func is_web() -> bool:
	return OS.has_feature("web")

static func supports_fallback(model: String) -> bool:
	return Tuning.v("weaver.fallback_models", []).has(model)

## job: {id, kind: "synchronicity"|"author", text: user message (digest included)}
## settings: {model}. system_prompt: the frozen prompt, byte-identical per call.
static func build_body(job: Dictionary, settings: Dictionary, system_prompt: String) -> Dictionary:
	var live := String(job.get("kind", "")) == "synchronicity"
	var model := String(settings.get("model", Tuning.v("weaver.model", "claude-opus-5-5")))
	var body := {
		"model": model,
		"max_tokens": Tuning.i("weaver.max_tokens_live", 4000) if live else Tuning.i("weaver.max_tokens_author", 16000),
		# Frozen prompt; the breakpoint on its last block caches tools + system.
		"system": [{"type": "text", "text": system_prompt, "cache_control": {"type": "ephemeral"}}],
		"tools": WeaverSchema.tools_for("synchronicity" if live else "author"),
		"tool_choice": {"type": "auto"},
		"output_config": {"effort": String(Tuning.v("weaver.effort_live", "low")) if live else String(Tuning.v("weaver.effort_author", "high"))},
		"messages": [{"role": "user", "content": [{"type": "text", "text": String(job.get("text", ""))}]}],
	}
	# thinking: omitted (adaptive, always on for current models). No
	# temperature/top_p, no prefill.
	if supports_fallback(model):
		body["fallbacks"] = "default"
	return body

static func build_headers(api_key: String, body: Dictionary, web := false) -> PackedStringArray:
	var h := PackedStringArray([
		"content-type: application/json",
		"x-api-key: " + api_key,
		"anthropic-version: " + String(Tuning.v("weaver.api_version", "2026-10-21")),
	])
	if body.has("fallbacks"):
		h.append("anthropic-beta: " + String(Tuning.v("weaver.fallback_beta", "server-side-fallback-2026-07-01")))
	if web:
		h.append("anthropic-dangerous-direct-browser-access: true")
	return h

## Headers with the key masked, for the "what was sent" viewer.
static func redacted(headers: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for h in headers:
		if h.to_lower().begins_with("x-api-key:"):
			var k := h.substr(10).strip_edges()
			out.append("x-api-key: %s...%s" % [k.substr(0, 7), k.substr(maxi(0, k.length() - 4))] if k.length() > 12 else "x-api-key: ****")
		else:
			out.append(h)
	return out

static func _header(headers: PackedStringArray, name: String) -> String:
	for h in headers:
		var i := h.find(":")
		if i > 0 and h.substr(0, i).strip_edges().to_lower() == name:
			return h.substr(i + 1).strip_edges()
	return ""

## Parse one HTTP reply. Returns:
## {status: ok|no_tool|refusal|max_tokens|bad_json|http|network, code, retry,
##  retry_after, key_rejected, tool, input, usage, stop_reason, error, model}
static func parse_response(code: int, headers: PackedStringArray, text: String) -> Dictionary:
	var r := {"status": "http", "code": code, "retry": false, "retry_after": 0.0, "key_rejected": false,
		"tool": "", "input": {}, "usage": {}, "stop_reason": "", "error": "", "model": ""}
	var ra := _header(headers, "retry-after")
	if ra != "" and ra.is_valid_float():
		r["retry_after"] = float(ra)
	var json := JSON.new()
	var parsed = json.data if text != "" and json.parse(text) == OK else null
	if code != 200:
		var msg := ""
		if parsed is Dictionary and parsed.get("error") is Dictionary:
			msg = "%s: %s" % [parsed["error"].get("type", ""), parsed["error"].get("message", "")]
		r["error"] = msg if msg != "" else "HTTP %d" % code
		if code == 0:
			r["status"] = "network"
			r["retry"] = true
		elif code == 401:
			r["key_rejected"] = true
			if msg.contains("CORS requests are not allowed"):
				r["error"] = "This organization does not allow browser requests (CORS). Use the desktop build. " + msg
		elif code == 429 or code == 408 or code == 409 or code >= 500:
			r["retry"] = true
		# 400 / 403 / 404 / 413: never retried
		return r
	if not (parsed is Dictionary):
		r["status"] = "bad_json"
		r["error"] = "reply was not JSON"
		return r
	r["usage"] = parsed.get("usage", {}) if parsed.get("usage") is Dictionary else {}
	r["model"] = String(parsed.get("model", ""))
	var stop := String(parsed.get("stop_reason", ""))
	r["stop_reason"] = stop
	if stop == "refusal":
		r["status"] = "refusal"
		var sd = parsed.get("stop_details")
		r["error"] = "refused (%s)" % (String(sd.get("category", "")) if sd is Dictionary and sd.get("category") != null else "no category")
		return r
	if stop == "max_tokens":
		r["status"] = "max_tokens"
		r["error"] = "ran out of tokens"
		return r
	var content = parsed.get("content", [])
	if content is Array:
		for block in content:
			# thinking blocks (empty text by default) and fallback blocks are skipped
			if block is Dictionary and String(block.get("type", "")) == "tool_use":
				var inp = block.get("input")
				if inp is String:   # defensive: some proxies stringify; parse, never string-match
					inp = JSON.parse_string(inp)
				if not (inp is Dictionary):
					r["status"] = "bad_json"
					r["error"] = "tool input was not an object"
					return r
				r["status"] = "ok"
				r["tool"] = String(block.get("name", ""))
				r["input"] = inp
				return r
	r["status"] = "no_tool"
	r["error"] = "no tool call in the reply (stop_reason %s)" % stop
	return r

static func backoff(attempt: int, retry_after: float) -> float:
	if retry_after > 0.0:
		return minf(retry_after, Tuning.f("weaver.backoff_max", 30.0) * 2.0)
	return minf(Tuning.f("weaver.backoff_max", 30.0), Tuning.f("weaver.backoff_base", 2.0) * pow(2.0, attempt))

## Send asynchronously; emits finished(job_id, result) once (after retries).
func send(job_id: int, body: Dictionary, timeout: float) -> void:
	_busy[job_id] = true
	var payload := JSON.stringify(body)
	var headers := build_headers(key, body, is_web())
	var attempt := 0
	var result: Dictionary = {}
	while true:
		var http := HTTPRequest.new()
		http.timeout = timeout
		add_child(http)
		var err := http.request(String(Tuning.v("weaver.api_url", "https://api.anthropic.com/v1/messages")), headers, HTTPClient.METHOD_POST, payload)
		if err != OK:
			http.queue_free()
			result = {"status": "network", "code": 0, "retry": false, "error": "could not start request (%d)" % err, "key_rejected": false}
			break
		var res: Array = await http.request_completed
		http.queue_free()
		var code: int = res[1] if int(res[0]) == HTTPRequest.RESULT_SUCCESS else 0
		var text: String = (res[3] as PackedByteArray).get_string_from_utf8()
		result = parse_response(code, res[2], text)
		if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
			result["error"] = "network error (%d)" % int(res[0])
		if not result.get("retry", false) or attempt >= Tuning.i("weaver.max_retries", 3) or not is_inside_tree():
			break
		await get_tree().create_timer(backoff(attempt, float(result.get("retry_after", 0.0))), true, false, true).timeout
		attempt += 1
	result["attempts"] = attempt + 1
	_busy.erase(job_id)
	finished.emit(job_id, result)

func busy() -> bool:
	return not _busy.is_empty()
