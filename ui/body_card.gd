class_name BodyCard
extends Control
## The Animals realm's silhouette card: a small card showing a body (bat,
## dog, moth). Bus "animal_card" {body, next} shows the NEXT body when an
## animal life ends; "animal_body" {body} shows the current body briefly at
## the start of a life. Drawn at native resolution over everything (UI).
## Uses the body's card sprite (assets/sprites/<card>.png, default card_<body>)
## when present, else a drawn silhouette.

var _body := ""
var _name := ""
var _card := ""
var _next := false
var _until := 0.0
var _shown := 0.0
var _font: Font

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	Bus.subscribe(&"animal_card", _on_card)
	Bus.subscribe(&"animal_body", _on_body)

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _on_card(d: Dictionary) -> void:
	_show(d, true, Tuning.f("animals.card_seconds", 5.0))

func _on_body(d: Dictionary) -> void:
	_show(d, false, Tuning.f("animals.card_seconds", 5.0) * 0.5)

func _show(d: Dictionary, next: bool, secs: float) -> void:
	_body = String(d.get("body", ""))
	_name = String(d.get("name", _body))
	_card = String(d.get("card", ""))
	if _card == "":
		_card = "card_" + _body
	_next = next
	_shown = _now()
	_until = _shown + secs

func _process(_d: float) -> void:
	if _body != "":
		queue_redraw()

func _draw() -> void:
	var now := _now()
	if _body == "" or now > _until:
		return
	var a := clampf(minf((now - _shown) / 0.4, (_until - now) / 0.6), 0.0, 1.0)
	var sz := size
	var card := Vector2(minf(220.0, sz.x * 0.3), minf(260.0, sz.y * 0.42))
	var r := Rect2(Vector2(sz.x - card.x - 24.0, 24.0), card)
	draw_rect(r, Color(0.93, 0.9, 0.82, 0.92 * a))
	draw_rect(r.grow(-6), Color(0.1, 0.1, 0.12, 0.92 * a), false, 2.0)
	var art := Rect2(r.position + Vector2(16, 16), Vector2(card.x - 32, card.y - 64))
	var tex := Assets.tex("res://assets/sprites/%s.png" % _card)
	var ink := Color(0.08, 0.08, 0.1, a)
	if tex:
		draw_texture_rect(tex, art, false, Color(1, 1, 1, a))
	else:
		for poly in silhouette(_body):
			var pts := PackedVector2Array()
			for p in poly:
				pts.append(art.position + Vector2(p.x, p.y) * art.size)
			draw_colored_polygon(pts, ink)
	var label := ("next: " if _next else "") + _name
	draw_string(_font, Vector2(r.position.x, r.end.y - 18), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, ink)

## Unit-square polygons for the fallback silhouettes.
static func silhouette(body: String) -> Array:
	match body:
		"bat":
			return [[Vector2(0.5, 0.35), Vector2(0.62, 0.42), Vector2(0.98, 0.3), Vector2(0.9, 0.55),
				Vector2(0.78, 0.5), Vector2(0.7, 0.62), Vector2(0.58, 0.56), Vector2(0.5, 0.72),
				Vector2(0.42, 0.56), Vector2(0.3, 0.62), Vector2(0.22, 0.5), Vector2(0.1, 0.55),
				Vector2(0.02, 0.3), Vector2(0.38, 0.42)],
				[Vector2(0.44, 0.38), Vector2(0.46, 0.28), Vector2(0.5, 0.34), Vector2(0.54, 0.28), Vector2(0.56, 0.38)]]
		"dog":
			return [[Vector2(0.12, 0.45), Vector2(0.7, 0.42), Vector2(0.78, 0.3), Vector2(0.86, 0.26),
				Vector2(0.97, 0.34), Vector2(0.92, 0.42), Vector2(0.82, 0.44), Vector2(0.8, 0.6),
				Vector2(0.76, 0.85), Vector2(0.7, 0.85), Vector2(0.68, 0.62), Vector2(0.3, 0.62),
				Vector2(0.26, 0.85), Vector2(0.2, 0.85), Vector2(0.18, 0.6), Vector2(0.06, 0.4)],
				[Vector2(0.84, 0.27), Vector2(0.86, 0.14), Vector2(0.9, 0.28)]]
		"moth":
			return [[Vector2(0.5, 0.3), Vector2(0.75, 0.12), Vector2(0.95, 0.2), Vector2(0.85, 0.45),
				Vector2(0.95, 0.7), Vector2(0.7, 0.75), Vector2(0.52, 0.55), Vector2(0.5, 0.8),
				Vector2(0.48, 0.55), Vector2(0.3, 0.75), Vector2(0.05, 0.7), Vector2(0.15, 0.45),
				Vector2(0.05, 0.2), Vector2(0.25, 0.12)],
				[Vector2(0.49, 0.3), Vector2(0.42, 0.12), Vector2(0.5, 0.26), Vector2(0.58, 0.12), Vector2(0.51, 0.3)]]
	return [[Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.7, 0.7), Vector2(0.3, 0.7)]]
