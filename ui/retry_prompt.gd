class_name RetryPrompt
extends Control
## After a death: a short choice outside the fiction. "Return (costs N
## merit)" restarts the same life (Game.retry); "Let go" goes on to the
## bardo. Keyboard (arrows/WASD + E/Enter/Space), gamepad (stick/d-pad + A),
## mouse and touch (two big buttons) all work. Input is ignored for
## retry.arm_seconds after it opens, and until held buttons are released,
## so a trigger still held from the death cannot choose by accident.

signal chosen(option: String)

var options: Array = []
var cost := 0.0
var merit := 0.0
var selected := 0
var _armed_at := 0.0
var _font: Font

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font = ThemeDB.fallback_font

func open(opts: Array, cost_value: float, merit_value: float) -> void:
	options = opts
	cost = cost_value
	merit = merit_value
	selected = options.find("let_go")   # the gentle default
	_armed_at = Time.get_ticks_msec() / 1000.0 + Tuning.f("retry.arm_seconds", 0.6)
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_redraw()

func _armed() -> bool:
	return Time.get_ticks_msec() / 1000.0 >= _armed_at

func _rects() -> Array:
	var sz := get_viewport_rect().size
	var w := minf(sz.x * 0.36, 460.0)
	var h := maxf(sz.y * 0.14, 72.0)
	var gap := sz.x * 0.04
	var total := w * options.size() + gap * (options.size() - 1)
	var out := []
	for i in range(options.size()):
		out.append(Rect2(Vector2((sz.x - total) * 0.5 + i * (w + gap), sz.y * 0.55), Vector2(w, h)))
	return out

func _label(opt: String) -> String:
	if opt == "return":
		return "Return (costs %s merit)" % _num(cost)
	return "Let go"

static func _num(v: float) -> String:
	return str(int(v)) if absf(v - roundf(v)) < 0.01 else "%.1f" % v

func _choose(i: int) -> void:
	if i < 0 or i >= options.size():
		return
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	chosen.emit(String(options[i]))

func _input(e: InputEvent) -> void:
	if not visible:
		return
	var tap: bool = (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	if tap:
		get_viewport().set_input_as_handled()
		if not _armed():
			return
		var rs := _rects()
		for i in range(rs.size()):
			if rs[i].has_point(e.position):
				_choose(i)
				return
		return
	if e is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		return
	if not _armed():
		return
	if e.is_action_pressed("strafe_left") or e.is_action_pressed("turn_left") or e.is_action_pressed("move_forward"):
		selected = maxi(0, selected - 1)
		queue_redraw()
	elif e.is_action_pressed("strafe_right") or e.is_action_pressed("turn_right") or e.is_action_pressed("move_back"):
		selected = mini(options.size() - 1, selected + 1)
		queue_redraw()
	elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):
		_choose(selected)
	else:
		return
	get_viewport().set_input_as_handled()

func _process(_d: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if not visible:
		return
	var sz := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.55))
	draw_string(_font, Vector2(0, sz.y * 0.4), "You died.", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 34)
	draw_string(_font, Vector2(0, sz.y * 0.4 + 40), "merit %s" % _num(merit), HORIZONTAL_ALIGNMENT_CENTER, sz.x, 18, Color(0.8, 0.8, 0.7))
	var rs := _rects()
	var a := 1.0 if _armed() else 0.5
	for i in range(rs.size()):
		var r: Rect2 = rs[i]
		var sel := i == selected
		draw_rect(r, Color(0.15, 0.15, 0.18, 0.9 * a))
		draw_rect(r, Color(1, 0.9, 0.6, a) if sel else Color(0.6, 0.6, 0.6, a), false, 4.0 if sel else 2.0)
		var fs := int(clampf(r.size.y * 0.3, 18, 30))
		draw_string(_font, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.35), _label(String(options[i])), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1, 1, 1, a))
