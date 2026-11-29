class_name DevMenu
extends Control
## Developer affordances for playtests and previews. On when Tuning
## "dev.enabled" is true (default in preview builds) or with --dev 1 /
## ?dev=1 in the web URL; ?dev=0 turns it off.
##
##   F2 or `      open/close this menu (touch: the DEV button)
##   F3           skip to the next realm in the list
##   F4           end this life now (on to the bardo)
## The sim pauses while the menu is open.

signal closed

var main
var enabled := false
var _box: VBoxContainer
var _status: Label
var _realms: Array = []
const SPEEDS := [1.0, 2.0, 4.0, 0.5]
var _speed_i := 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dir := DirAccess.open("res://data/realms")
	for fn in (Array(dir.get_files()) if dir else []):
		var f := String(fn)
		if f.ends_with(".json"):
			_realms.append(f.get_basename())
	_realms.sort()
	# Wheel order first, the rest after.
	var order := ["hell", "ghosts", "animals", "asuras", "gods", "humans", "bardo", "finale", "practice_breath", "sandbox"]
	_realms.sort_custom(func(a, b): return _rank(order, a) < _rank(order, b))
	_build()
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	# Under a CanvasLayer anchors have no parent rect: size by hand.
	size = get_viewport_rect().size

func _rank(order: Array, id: String) -> int:
	var i := order.find(id)
	return i if i >= 0 else 100

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 24
	scroll.offset_top = 16
	scroll.offset_right = -24
	scroll.offset_bottom = -16
	add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_box)
	_title("DEV  (F2 close · F3 next realm · F4 end life)")
	_status = Label.new()
	_box.add_child(_status)
	_title("Go to realm")
	var g := _row()
	for id in _realms:
		_button(g, id, _jump.bind(id))
	_title("Animal body (then Animals)")
	g = _row()
	for b in AnimalBodies.ids():
		_button(g, b, _body.bind(b))
	_title("This life")
	g = _row()
	_button(g, "End life -> bardo", func(): _end({"cause": "dev", "exit": "dev"}))
	_button(g, "Die", func(): _close(); main.world.player.damage(99999.0))
	_button(g, "Serve sentence", func(): _close(); if main.world.sentence.enabled: main.world.sentence.remaining = 0.01)
	_button(g, "Heal", func(): main.world.player.heal(99999.0); _refresh())
	_button(g, "God mode", func(): Game.flags["dev_god"] = not Game.flags.get("dev_god", false); _refresh())
	_button(g, "Speed", func(): _speed_i = (_speed_i + 1) % SPEEDS.size(); Engine.time_scale = SPEEDS[_speed_i]; _refresh())
	_button(g, "Overlay", func(): main.overlay.visible = not main.overlay.visible)
	_title("Karma")
	for k in Karma.KEYS:
		g = _row()
		var l := Label.new()
		l.text = k
		l.custom_minimum_size = Vector2(150, 0)
		g.add_child(l)
		_button(g, "−", _karma.bind(k, -0.15))
		_button(g, "+", _karma.bind(k, 0.15))
	g = _row()
	_button(g, "+10 merit", func(): Game.karma.merit += 10.0; _refresh())
	_button(g, "Open human gate", func(): Game.gates["human"] = true; _refresh())
	_button(g, "Reset karma", func(): Game.karma = Karma.new(); _refresh())
	_button(g, "New run", func(): _close(); Game.new_run(); main.start_life(Game.start_realm()))
	_button(g, "Close", _close)

func _title(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
	_box.add_child(l)

func _row() -> HFlowContainer:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 6)
	r.add_theme_constant_override("v_separation", 6)
	_box.add_child(r)
	return r

func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(110, 44)   # finger-sized
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _refresh() -> void:
	if main == null or main.world == null:
		return
	var w: World = main.world
	var parts := []
	for k in Karma.KEYS:
		parts.append("%s %.2f/%.2f" % [k.substr(0, 4), Game.karma.fast[k], Game.karma.slow[k]])
	_status.text = "realm %s · life %d · merit %.1f · gate %s · god %s · speed x%s\n%s\n%s" % [
		w.realm_id, Game.life, Game.karma.merit, "open" if Game.gates.get("human", false) else "closed",
		"on" if Game.flags.get("dev_god", false) else "off", SPEEDS[_speed_i], "  ".join(parts),
		"sentence %.0fs left" % w.sentence.remaining if w.sentence.enabled else "no sentence"]

func _karma(k: String, d: float) -> void:
	Game.karma.fast[k] = clampf(Game.karma.fast[k] + d, 0.0, 1.0)
	Game.karma.slow[k] = clampf(Game.karma.slow[k] + d, 0.0, 1.0)
	_refresh()

func _jump(id: String) -> void:
	_close()
	main.start_life(StringName(id))

func _body(b: String) -> void:
	var st: Dictionary = Game.flags.get("animals", {"removed": [], "use": {}, "next_body": ""})
	st["next_body"] = b
	Game.flags["animals"] = st
	_jump("animals")

func _end(info: Dictionary) -> void:
	_close()
	main.world.end_life(info)

func next_realm() -> void:
	var i := _realms.find(String(main.world.realm_id))
	_jump(_realms[(i + 1) % _realms.size()])

func open() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()

func _close() -> void:
	visible = false
	closed.emit()

func toggle() -> void:
	if visible:
		_close()
	else:
		open()

func _unhandled_input(e: InputEvent) -> void:
	if not enabled or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	match e.keycode:
		KEY_F2, KEY_QUOTELEFT:
			toggle()
		KEY_F3:
			next_realm()
		KEY_F4:
			_end({"cause": "dev", "exit": "dev"})
		_:
			return
	get_viewport().set_input_as_handled()
