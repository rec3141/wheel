class_name InputReader
extends Node
## Turns devices into InputFrames. Gamepad first, full keyboard and mouse.
## All bindings are InputMap actions so they can be remapped.

const ACTIONS := {
	"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
	"strafe_left": [KEY_A], "strafe_right": [KEY_D],
	"turn_left": [KEY_LEFT, KEY_Q], "turn_right": [KEY_RIGHT],
	"action": [KEY_SPACE, KEY_CTRL], "interact": [KEY_E, KEY_F],
	"sprint": [KEY_SHIFT], "debug_overlay": [KEY_F1], "pause": [KEY_ESCAPE],
}
const PAD_BUTTONS := {"interact": JOY_BUTTON_A, "sprint": JOY_BUTTON_LEFT_STICK, "pause": JOY_BUTTON_START, "debug_overlay": JOY_BUTTON_BACK}
const PAD_AXES := {
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"strafe_left": [JOY_AXIS_LEFT_X, -1.0], "strafe_right": [JOY_AXIS_LEFT_X, 1.0],
	"turn_left": [JOY_AXIS_RIGHT_X, -1.0], "turn_right": [JOY_AXIS_RIGHT_X, 1.0],
	"action": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}

var _mouse_dx := 0.0
var _mouse_fire := false
## On-screen touch layer, merged into every frame when present.
var touch: TouchControls
var _prev_action := false
var _prev_interact := false
## Accessibility: hold vs toggle for held inputs.
var toggle_sprint := false
var _sprint_on := false

static func ensure_actions() -> void:
	for a in ACTIONS:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a, 0.15)
		for k in ACTIONS[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
		if PAD_BUTTONS.has(a):
			var jb := InputEventJoypadButton.new()
			jb.button_index = PAD_BUTTONS[a]
			InputMap.action_add_event(a, jb)
		if PAD_AXES.has(a):
			var ja := InputEventJoypadMotion.new()
			ja.axis = PAD_AXES[a][0]
			ja.axis_value = PAD_AXES[a][1]
			InputMap.action_add_event(a, ja)
	# The mouse fires through _mouse_fire below, not the InputMap, so touches
	# (which Godot emulates as mouse clicks for the menus) never fire the gun.

func _ready() -> void:
	ensure_actions()

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_dx += e.relative.x
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		_mouse_fire = false
	elif e.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Real mouse clicks that no menu took: capture the pointer, or fire.
## Touch-emulated clicks (device DEVICE_ID_EMULATION) are ignored here.
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed \
			and e.device != InputEvent.DEVICE_ID_EMULATION:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			_mouse_fire = true

func sample(dt: float) -> InputFrame:
	var f := InputFrame.new()
	f.move = Vector2(Input.get_axis("strafe_left", "strafe_right"), Input.get_axis("move_back", "move_forward"))
	if f.move.length() > 1.0:
		f.move = f.move.normalized()
	var turn := Input.get_axis("turn_left", "turn_right")
	f.look = turn * Tuning.f("player.stick_turn_rate", 3.0) * dt + _mouse_dx * Tuning.f("player.mouse_sens", 0.0035)
	_mouse_dx = 0.0
	if touch and touch.visible:
		f.move = (f.move + touch.move).limit_length(1.0)
		f.look += touch.take_look() * Tuning.f("player.touch_sens", 0.006)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_mouse_fire = false
	f.action = Input.is_action_pressed("action") or _mouse_fire or (touch != null and touch.action)
	f.action_pressed = f.action and not _prev_action
	_prev_action = f.action
	f.trigger = maxf(Input.get_action_strength("action"), 1.0 if f.action else 0.0)
	f.interact = Input.is_action_pressed("interact") or (touch != null and touch.interact)
	f.interact_pressed = f.interact and not _prev_interact
	_prev_interact = f.interact
	if touch and touch.visible and touch.sprint:
		f.sprint = true
	elif toggle_sprint:
		if Input.is_action_just_pressed("sprint"):
			_sprint_on = not _sprint_on
		f.sprint = _sprint_on
	else:
		f.sprint = Input.is_action_pressed("sprint")
	return f
