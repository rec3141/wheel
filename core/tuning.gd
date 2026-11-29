extends Node
## Every tunable number lives in res://data/tuning.json and is read through
## here by dotted path: Tuning.f("stance.window"). Overrides (accessibility
## settings, tests) layer on top without touching the file. F5 in a debug
## build reloads the file during a playtest.

const PATH := "res://data/tuning.json"
var _base: Dictionary = {}
var _over: Dictionary = {}

func _ready() -> void:
	reload()

func reload() -> void:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("tuning.json missing")
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_base = parsed
	else:
		push_error("tuning.json did not parse")

func v(path: String, default = null):
	if _over.has(path):
		return _over[path]
	var node = _base
	for part in path.split("."):
		if node is Dictionary and node.has(part):
			node = node[part]
		else:
			return default
	return node

func f(path: String, default := 0.0) -> float:
	return float(v(path, default))

func i(path: String, default := 0) -> int:
	return int(v(path, default))

func set_override(path: String, value) -> void:
	_over[path] = value

func clear_overrides() -> void:
	_over.clear()

func _unhandled_key_input(e: InputEvent) -> void:
	if OS.is_debug_build() and e is InputEventKey and e.pressed and e.keycode == KEY_F5:
		reload()
		print("[tuning] reloaded")
