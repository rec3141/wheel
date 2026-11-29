class_name TouchControls
extends Control
## On-screen controls for phones in landscape, in the style of mobile DOOM
## ports: a floating move stick on the left, drag-to-look on the right,
## FIRE / USE / RUN buttons bottom right, overlay toggle top left.
## InputReader merges this into each InputFrame. Shown automatically on
## touchscreens, or with the --touch command-line flag.

signal overlay_toggled
signal dev_toggled
signal weaver_toggled   ## the WEAVER button under INFO (ui/weaver_settings.gd)
var dev_enabled := false

const STICK_R := 90.0
var move := Vector2.ZERO
var action := false
var interact := false
var sprint := false
var _look_px := 0.0

var _stick_finger := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _look_finger := -1
var _look_last := Vector2.ZERO
var _button_fingers: Dictionary = {}   ## finger -> button name
var _font: Font

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font

## Pixels of horizontal look drag since last call.
func take_look() -> float:
	var v := _look_px
	_look_px = 0.0
	return v

func _buttons() -> Dictionary:
	var s := get_viewport_rect().size
	var r := s.y * 0.11
	s.y -= 64.0   # keep clear of the HUD status bar
	var b := {
		"fire": [Vector2(s.x - r * 1.5, s.y - r * 1.6), r * 1.15, Color(0.75, 0.12, 0.1), "FIRE"],
		"use": [Vector2(s.x - r * 3.9, s.y - r * 1.2), r * 0.85, Color(0.15, 0.55, 0.25), "USE"],
		"run": [Vector2(s.x - r * 1.6, s.y - r * 4.2), r * 0.8, Color(0.25, 0.3, 0.6), "RUN"],
		"menu": [Vector2(r * 0.9, r * 0.9), r * 0.55, Color(0.2, 0.3, 0.6), "INFO"],
	}
	b["weaver"] = [Vector2(r * 0.9, r * 2.15), r * 0.5, Color(0.45, 0.35, 0.15), "WEAVER"]
	if dev_enabled:
		b["dev"] = [Vector2(r * 2.3, r * 0.9), r * 0.55, Color(0.55, 0.4, 0.1), "DEV"]
	return b

func _hit_button(p: Vector2) -> String:
	var b := _buttons()
	for k in b:
		if p.distance_to(b[k][0]) <= b[k][1] * 1.1:
			return k
	return ""

func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventScreenTouch:
		var p: Vector2 = e.position
		if e.pressed:
			var b := _hit_button(p)
			if b != "":
				_button_fingers[e.index] = b
				_press(b, true)
			elif p.x < get_viewport_rect().size.x * 0.45 and _stick_finger < 0:
				_stick_finger = e.index
				_stick_origin = p
				_stick_pos = p
			elif _look_finger < 0:
				_look_finger = e.index
				_look_last = p
		else:
			if _button_fingers.has(e.index):
				_press(_button_fingers[e.index], false)
				_button_fingers.erase(e.index)
			if e.index == _stick_finger:
				_stick_finger = -1
				move = Vector2.ZERO
			if e.index == _look_finger:
				_look_finger = -1
		get_viewport().set_input_as_handled()
		queue_redraw()
	elif e is InputEventScreenDrag:
		if e.index == _stick_finger:
			_stick_pos = e.position
			var d: Vector2 = (_stick_pos - _stick_origin) / STICK_R
			if d.length() > 1.0:
				d = d.normalized()
			move = Vector2(d.x, -d.y)
		elif e.index == _look_finger:
			_look_px += e.position.x - _look_last.x
			_look_last = e.position
		get_viewport().set_input_as_handled()
		queue_redraw()

func _press(b: String, down: bool) -> void:
	match b:
		"fire":
			action = down
		"use":
			interact = down
		"run":
			if down:
				sprint = not sprint
		"menu":
			if down:
				overlay_toggled.emit()
		"dev":
			if down:
				dev_toggled.emit()
		"weaver":
			if down:
				weaver_toggled.emit()

func _draw() -> void:
	var b := _buttons()
	for k in b:
		var c: Color = b[k][2]
		var on: bool = (k == "fire" and action) or (k == "use" and interact) or (k == "run" and sprint)
		draw_circle(b[k][0], b[k][1], Color(c, 0.85 if on else 0.45))
		draw_arc(b[k][0], b[k][1], 0, TAU, 48, Color(1, 1, 1, 0.5), 2.0)
		var fs := int(b[k][1] * 0.42)
		draw_string(_font, b[k][0] + Vector2(-b[k][1], fs * 0.35), b[k][3], HORIZONTAL_ALIGNMENT_CENTER, b[k][1] * 2.0, fs, Color(1, 1, 1, 0.9))
	if _stick_finger >= 0:
		draw_circle(_stick_origin, STICK_R, Color(1, 1, 1, 0.12))
		draw_arc(_stick_origin, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.4), 2.0)
		var k := _stick_origin + (_stick_pos - _stick_origin).limit_length(STICK_R)
		draw_circle(k, STICK_R * 0.38, Color(1, 1, 1, 0.35))
	else:
		var s := get_viewport_rect().size
		var hint := Vector2(s.y * 0.28, s.y - s.y * 0.28)
		draw_arc(hint, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.18), 2.0)
		draw_string(_font, hint + Vector2(-STICK_R, 6), "MOVE", HORIZONTAL_ALIGNMENT_CENTER, STICK_R * 2.0, 16, Color(1, 1, 1, 0.3))
