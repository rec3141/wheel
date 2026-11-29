class_name Hud
extends Control
## Native-resolution HUD over the world: crosshair, health, the face, realm
## name and a message line. Realms push text with Bus "hud_message"
## {text, seconds}. Every audio cue that matters has a visual twin here:
## Bus "cue" {name, text} shows a short caption.

var w: World
var _msg := ""
var _msg_until := 0.0
var _cue := ""
var _cue_until := 0.0
var _font: Font

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	Bus.subscribe(&"hud_message", _on_msg)
	Bus.subscribe(&"cue", _on_cue)

func _on_msg(d: Dictionary) -> void:
	_msg = String(d.get("text", ""))
	_msg_until = Time.get_ticks_msec() / 1000.0 + float(d.get("seconds", 4.0))

func _on_cue(d: Dictionary) -> void:
	_cue = String(d.get("text", d.get("name", "")))
	_cue_until = Time.get_ticks_msec() / 1000.0 + 2.5

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var sz := get_viewport_rect().size
	var c := sz * 0.5
	draw_line(c - Vector2(8, 0), c + Vector2(8, 0), Color(1, 1, 1, 0.6), 2)
	draw_line(c - Vector2(0, 8), c + Vector2(0, 8), Color(1, 1, 1, 0.6), 2)
	if w == null:
		return
	var hud: Dictionary = w.data.get("hud", {})
	var bar_h := 64.0
	draw_rect(Rect2(0, sz.y - bar_h, sz.x, bar_h), Color(0, 0, 0, 0.55))
	if hud.get("health", true):
		var frac := w.player.hp / w.player.max_hp
		draw_rect(Rect2(20, sz.y - 40, 200, 16), Color(0.2, 0.05, 0.05))
		draw_rect(Rect2(20, sz.y - 40, 200 * frac, 16), Color(0.8, 0.15, 0.1))
	var face := Assets.tex("res://assets/hud/face_%s.png" % _face_mood())
	if face:
		var fs := bar_h - 8
		draw_texture_rect(face, Rect2(sz.x * 0.5 - fs * 0.5, sz.y - bar_h + 4, fs, fs), false)
	draw_string(_font, Vector2(sz.x - 260, sz.y - 26), String(w.data.get("name", w.realm_id)), HORIZONTAL_ALIGNMENT_RIGHT, 240, 20)
	var now := Time.get_ticks_msec() / 1000.0
	if now < _msg_until:
		draw_string(_font, Vector2(0, sz.y * 0.28), _msg, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 26)
	if now < _cue_until:
		draw_string(_font, Vector2(0, sz.y - bar_h - 16), "[" + _cue + "]", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 18, Color(0.85, 0.85, 0.7))

func _face_mood() -> String:
	var frac := w.player.hp / w.player.max_hp
	if not w.player.alive:
		return "dead"
	if frac < 0.3:
		return "hurt"
	return String(w.data.get("hud", {}).get("face", "calm"))
