class_name PauseMenu
extends Control
## Pause: a plain menu outside the fiction. The pause action (Esc / Start)
## toggles it and pauses the tree, so the sim stops. Quitting keeps the run:
## the save holds the start of the current life, which resumes with the
## same seed.

var _font: Font

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font = ThemeDB.fallback_font

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause"):
		set_paused(not visible)
		get_viewport().set_input_as_handled()
	elif visible and e is InputEventKey and e.pressed and e.physical_keycode == KEY_W:
		get_tree().call_group("weaver_settings", "open_from_pause")
		get_viewport().set_input_as_handled()
	elif visible and e is InputEventKey and e.pressed and e.physical_keycode == KEY_Q:
		Game.save()
		get_tree().quit()
	elif visible and e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_B:
		set_paused(false)

func set_paused(on: bool) -> void:
	visible = on
	get_tree().paused = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	queue_redraw()

func _draw() -> void:
	var sz := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.6))
	draw_string(_font, Vector2(0, sz.y * 0.4), "Paused", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 36)
	draw_string(_font, Vector2(0, sz.y * 0.4 + 48), "Esc / Start: resume      Q: quit (you will resume at the start of this life)", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 18, Color(0.85, 0.85, 0.85))
	draw_string(_font, Vector2(0, sz.y * 0.4 + 76), "W: the Weaver (optional, your own API key)", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 16, Color(0.75, 0.7, 0.55))
