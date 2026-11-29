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
	_draw_realm_hooks(sz)
	if w.realm and w.realm.has_method("hud_data"):
		_draw_realm_data(sz, w.realm.hud_data())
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
	# render/pipeline.gd draws the tint under the safety limiter when it can
	if w.realm and w.realm.screen_tint.a > 0.0 and not Pipeline.handles_screen_tint:
		draw_rect(Rect2(Vector2.ZERO, sz), w.realm.screen_tint)

## Realm HUD hooks (realms/realm.gd): weapon sprite, top lines, screen tint.
func _draw_realm_hooks(sz: Vector2) -> void:
	var r = w.realm
	if r == null:
		return
	var ws := String(r.weapon_sprite)
	if ws != "":
		var gt := Assets.tex("res://assets/hud/%s.png" % ws)
		var gw := sz.y * 0.32
		var gpos := Vector2(sz.x * 0.5 - gw * 0.5, sz.y - 64.0 - gw * (0.45 if ws.ends_with("lowered") else 0.95))
		if gt:
			draw_texture_rect(gt, Rect2(gpos, Vector2(gw, gw)), false)
		else:
			# placeholder gun: barrel and grip; a flash when firing
			var col := Color(0.25, 0.22, 0.2)
			draw_rect(Rect2(gpos + Vector2(gw * 0.42, gw * 0.2), Vector2(gw * 0.16, gw * 0.6)), col)
			draw_rect(Rect2(gpos + Vector2(gw * 0.3, gw * 0.65), Vector2(gw * 0.4, gw * 0.35)), col.darkened(0.3))
			if ws.ends_with("fire"):
				draw_circle(gpos + Vector2(gw * 0.5, gw * 0.12), gw * 0.14, Color(1.0, 0.85, 0.3, 0.9))
	var y := 34.0
	for line in r.hud_lines():
		draw_string(_font, Vector2(0, y), String(line), HORIZONTAL_ALIGNMENT_CENTER, sz.x, 22, Color(1, 0.95, 0.8))
		y += 26.0

func _face_mood() -> String:
	var frac := w.player.hp / w.player.max_hp
	if not w.player.alive:
		return "dead"
	if frac < 0.3:
		return "hurt"
	return String(w.data.get("hud", {}).get("face", "calm"))

## Realm HUD data (realms that define hud_data(), e.g. asuras): a ranked
## board top-right ({board: [{label, kills, current?, rival?}], board_title})
## and a row of pips ({pips, pips_max, pips_label}) above the bottom bar.
func _draw_realm_data(sz: Vector2, d: Dictionary) -> void:
	var rows: Array = d.get("board", [])
	if rows.size() > 0:
		var x := sz.x - 250.0
		var y := 24.0
		draw_rect(Rect2(x - 10, y - 18, 240, 26 + rows.size() * 20), Color(0.02, 0.03, 0.05, 0.6))
		draw_string(_font, Vector2(x, y), String(d.get("board_title", "")), HORIZONTAL_ALIGNMENT_LEFT, 220, 16, Color(0.7, 0.8, 0.95))
		for i in range(rows.size()):
			var r: Dictionary = rows[i]
			y += 20.0
			var col := Color(0.85, 0.88, 0.95)
			if r.get("current", false):
				col = Color(1.0, 0.95, 0.5)
			elif r.get("rival", false):
				col = Color(1.0, 0.45, 0.4)
			draw_string(_font, Vector2(x, y), "%d. %s" % [i + 1, String(r.get("label", ""))], HORIZONTAL_ALIGNMENT_LEFT, 170, 15, col)
			draw_string(_font, Vector2(x + 170, y), str(int(r.get("kills", 0))), HORIZONTAL_ALIGNMENT_RIGHT, 50, 15, col)
	var mx := int(d.get("pips_max", 0))
	if mx > 0:
		var n := int(d.get("pips", 0))
		var px := 250.0
		var py := sz.y - 32.0
		draw_string(_font, Vector2(px, py + 6), String(d.get("pips_label", "")), HORIZONTAL_ALIGNMENT_LEFT, 60, 14, Color(0.8, 0.8, 0.85))
		for i in range(mx):
			var c := Vector2(px + 70 + i * 18, py)
			draw_circle(c, 6.0, Color(0.9, 0.3, 0.25) if i < n else Color(0.25, 0.25, 0.3))
