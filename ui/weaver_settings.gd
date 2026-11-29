class_name WeaverSettings
extends Control
## Settings for the Weaver (docs/WEAVER.md): API key entry, remember-key
## opt-in (stored in user:// separately from the save), model, feature
## toggles, budgets, usage, and a "what was sent" viewer showing every
## request body exactly as sent (key masked) with its result. Opens with F9,
## from the pause menu (W), or the touch WEAVER button under INFO. Pauses the
## game while open; outside the fiction like the pause menu.

var weaver: Weaver
var _was_paused := false
var _key: LineEdit
var _status: Label
var _remember: CheckBox
var _enabled: CheckBox
var _rebirths: CheckBox
var _sync: CheckBox
var _mock: CheckBox
var _model: OptionButton
var _per_life: SpinBox
var _requests: SpinBox
var _per_session: SpinBox
var _usage: Label
var _sent_pick: OptionButton
var _sent: TextEdit
var _syncing := false

func _ready() -> void:
	add_to_group("weaver_settings")
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 100   # above the HUD and touch buttons
	visible = false
	_build()
	if weaver:
		weaver.changed.connect(_refresh)

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.07, 0.09, 0.96)
	sb.border_color = Color(0.45, 0.4, 0.3)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	panel.add_child(cols)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(440, 0)
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	_label(left, "The Weaver", 24)
	_label(left, "Optional. With your own Anthropic API key, Claude writes new rebirths between lives and places small coincidences from your own play. Off by default; the game is complete without it. Only a compact digest of play is sent (stances, karma, habits, witness lines), directly to api.anthropic.com. Never the save.", 13, Color(0.8, 0.8, 0.75)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if WeaverClient.is_web():
		_label(left, "In the browser your key stays in this browser and is sent only to api.anthropic.com.", 12, Color(0.9, 0.75, 0.5)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status = _label(left, "", 15, Color(0.95, 0.85, 0.55))
	var krow := HBoxContainer.new()
	left.add_child(krow)
	_key = LineEdit.new()
	_key.secret = true
	_key.placeholder_text = "API key (sk-ant-...)"
	_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_key.text_submitted.connect(func(_t): _use_key())
	krow.add_child(_key)
	_button(krow, "Use key", _use_key)
	_button(krow, "Forget", func(): weaver.forget_key(); _key.text = "")
	_remember = _check(left, "Remember key on this device (own file in user://, not the save)")
	_enabled = _check(left, "Weaver on")
	_rebirths = _check(left, "New rebirths between lives (realm variants, animal bodies)")
	_sync = _check(left, "Synchronicity during play")
	_mock = _check(left, "Mock: canned answers, no network (when no key is set)")
	var mrow := HBoxContainer.new()
	left.add_child(mrow)
	_label(mrow, "Model", 14)
	_model = OptionButton.new()
	for m in Tuning.v("weaver.models", ["claude-opus-5-5"]):
		_model.add_item(String(m))
	_model.item_selected.connect(func(_i): _apply())
	mrow.add_child(_model)
	_per_life = _spin(left, "Interventions per life", 0, 6)
	_requests = _spin(left, "Requests per life", 0, 10)
	_per_session = _spin(left, "Rebirths authored per session", 0, 5)
	_usage = _label(left, "", 12, Color(0.7, 0.75, 0.8))
	_label(left, "F9 / Esc: close", 12, Color(0.6, 0.6, 0.6))
	_button(left, "Close", close)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	_label(right, "What the Weaver sent", 18)
	_sent_pick = OptionButton.new()
	_sent_pick.item_selected.connect(func(_i): _show_sent())
	right.add_child(_sent_pick)
	_sent = TextEdit.new()
	_sent.editable = false
	_sent.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sent.add_theme_font_size_override("font_size", 11)
	_sent.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	right.add_child(_sent)

func _label(parent: Node, text: String, size: int, color := Color(1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if parent is VBoxContainer:
		l.custom_minimum_size = Vector2(400, 0)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _check(parent: Node, text: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.toggled.connect(func(_on): _apply())
	parent.add_child(c)
	return c

func _spin(parent: Node, text: String, lo: int, hi: int) -> SpinBox:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := _label(row, text, 14)
	l.custom_minimum_size = Vector2(260, 0)
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.value_changed.connect(func(_v): _apply())
	row.add_child(s)
	return s

func _use_key() -> void:
	weaver.set_key(_key.text)
	_key.text = ""
	_refresh()

## Controls -> settings (saved to user://weaver_settings.json; never the key
## unless remember is ticked, and then in its own file).
func _apply() -> void:
	if _syncing or weaver == null:
		return
	var s := weaver.settings
	s["remember_key"] = _remember.button_pressed
	s["enabled"] = _enabled.button_pressed
	s["rebirths"] = _rebirths.button_pressed
	s["synchronicity"] = _sync.button_pressed
	s["mock"] = _mock.button_pressed
	s["model"] = _model.get_item_text(_model.selected) if _model.selected >= 0 else s["model"]
	s["interventions_per_life"] = int(_per_life.value)
	s["requests_per_life"] = int(_requests.value)
	s["variants_per_session"] = int(_per_session.value)
	weaver.save_settings()

## Settings -> controls.
func _refresh() -> void:
	if weaver == null or _status == null:
		return
	_syncing = true
	var s := weaver.settings
	_remember.button_pressed = s.get("remember_key", false)
	_enabled.button_pressed = s.get("enabled", false)
	_rebirths.button_pressed = s.get("rebirths", true)
	_sync.button_pressed = s.get("synchronicity", true)
	_mock.button_pressed = s.get("mock", false)
	for i in range(_model.item_count):
		if _model.get_item_text(i) == String(s.get("model", "")):
			_model.select(i)
	_per_life.value = int(s.get("interventions_per_life", 3))
	_requests.value = int(s.get("requests_per_life", 4))
	_per_session.value = int(s.get("variants_per_session", 2))
	var key_line := "key: none" if weaver.key == "" else "key: set (...%s)%s" % [weaver.key.right(4), ", remembered" if s.get("remember_key", false) else ", this session only"]
	_status.text = "%s   %s" % [weaver.status, key_line]
	_status.add_theme_color_override("font_color", Color(1, 0.5, 0.4) if weaver.key_error != "" else Color(0.95, 0.85, 0.55))
	var st := weaver.stats
	_usage.text = "Requests %d   tokens in %d / out %d   cache read %d / written %d\nVariants %s   rejected answers %d" % [
		st["requests"], st["input_tokens"], st["output_tokens"], st["cache_read_input_tokens"], st["cache_creation_input_tokens"],
		", ".join(PackedStringArray(weaver.registry.variant_ids())) if not weaver.registry.variant_ids().is_empty() else "none", weaver.rejections.size()]
	var keep := _sent_pick.selected
	_sent_pick.clear()
	for e in weaver.sent_log:
		_sent_pick.add_item("#%d %s %s %s" % [e["n"], e["kind"], "(mock)" if e.get("mock", false) else "", e["result"].get("status", "pending")])
	if _sent_pick.item_count > 0:
		_sent_pick.select(keep if keep >= 0 and keep < _sent_pick.item_count else _sent_pick.item_count - 1)
	_syncing = false
	_show_sent()

func _show_sent() -> void:
	if weaver == null or weaver.sent_log.is_empty():
		_sent.text = "Nothing has been sent yet.\n\nWhen the Weaver is on, each request appears here exactly as it goes to POST %s: headers (key masked) and the full JSON body, including the digest of play." % Tuning.v("weaver.api_url", "")
		return
	var i := clampi(_sent_pick.selected, 0, weaver.sent_log.size() - 1)
	var e: Dictionary = weaver.sent_log[i]
	var lines := ["POST " + String(Tuning.v("weaver.api_url", "")), "sent " + String(e["at"]) + ("  (mock: nothing left this device)" if e.get("mock", false) else "")]
	lines.append_array(Array(e["headers"]))
	lines.append("")
	lines.append("result: " + JSON.stringify(e["result"], "", false))
	lines.append("")
	lines.append("--- the user message (the digest of play) ---")
	for m in e["body"].get("messages", []):
		for c in m.get("content", []):
			lines.append(String(c.get("text", "")))
	lines.append("")
	lines.append("--- the full request body, exactly as sent (the system prompt and tools are the same on every call) ---")
	lines.append(JSON.stringify(e["body"], "  ", false))
	_sent.text = "\n".join(PackedStringArray(lines))

func open(pause := true) -> void:
	_was_paused = get_tree().paused
	position = Vector2.ZERO
	size = get_viewport_rect().size
	visible = true
	if pause:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()

func open_from_pause() -> void:
	open(true)

func close() -> void:
	visible = false
	get_tree().paused = _was_paused
	if not _was_paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func toggle() -> void:
	if visible:
		close()
	else:
		open()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_F9:
			toggle()
			get_viewport().set_input_as_handled()
		elif visible and e.physical_keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
