extends RefCounted
## Shared UI helpers: theme, styled buttons, star rows.

const C_BG := Color(0.106, 0.129, 0.188)
const C_PANEL := Color(0.118, 0.141, 0.2)
const C_BTN := Color(0.165, 0.2, 0.3)
const C_BTN_H := Color(0.22, 0.27, 0.41)
const C_BTN_P := Color(0.29, 0.36, 0.56)
const C_TEXT := Color(0.91, 0.93, 0.97)
const C_DIM := Color(0.62, 0.68, 0.8)
const C_ACCENT := Color(1.0, 0.78, 0.25)
const C_GOOD := Color(0.4, 0.88, 0.55)
const C_BAD := Color(1.0, 0.4, 0.35)

const Ui_ACCENT_FILL := Color(0.98, 0.74, 0.22)
const Tr = preload("res://scripts/systems/i18n.gd")

static var _theme: Theme = null


static func box(bg: Color, radius: int = 10, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


## Glassy dark panel with soft shadow, used for modals, cards and the HUD.
static func panel_box(radius: int = 18, alpha: float = 0.96, shadow: int = 18) -> StyleBoxFlat:
	var s := box(Color(0.09, 0.115, 0.17, alpha), radius, Color(0.45, 0.55, 0.8, 0.35), 2)
	s.shadow_size = shadow
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_offset = Vector2(0, 6)
	s.content_margin_left = 16
	s.content_margin_right = 16
	return s


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = 18
	t.set_color("font_color", "Label", C_TEXT)
	for cls in ["Button", "CheckButton"]:
		t.set_stylebox("normal", cls, box(C_BTN))
		t.set_stylebox("hover", cls, box(C_BTN_H))
		t.set_stylebox("pressed", cls, box(C_BTN_P, 10, C_ACCENT, 2))
		t.set_stylebox("hover_pressed", cls, box(C_BTN_P, 10, C_ACCENT, 2))
		t.set_stylebox("disabled", cls, box(Color(0.14, 0.17, 0.24)))
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
		t.set_color("font_color", cls, C_TEXT)
		t.set_color("font_hover_color", cls, Color.WHITE)
		t.set_color("font_pressed_color", cls, Color.WHITE)
		t.set_color("font_disabled_color", cls, Color(0.45, 0.5, 0.6))
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	for pair in [["slider", Color(0.2, 0.25, 0.37)], ["grabber_area", Ui_ACCENT_FILL], ["grabber_area_highlight", Ui_ACCENT_FILL.lightened(0.15)]]:
		var sb := box(pair[1], 6)
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		t.set_stylebox(pair[0], "HSlider", sb)
	_theme = t
	refresh_font()
	return t


## Call after the language changes so every Control picks up the right font.
static func refresh_font() -> void:
	if _theme == null:
		return
	if Tr.is_ar():
		_theme.default_font = Tr.font()
	else:
		_theme.default_font = null


static func button(text: String, min_size: Vector2 = Vector2(0, 48), accent: Color = Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.text_direction = Tr.text_dir() as Control.TextDirection
	if accent.a > 0.0:
		var n := box(C_BTN, 10, accent, 0)
		n.border_width_bottom = 5
		n.border_color = accent
		b.add_theme_stylebox_override("normal", n)
		var h := box(C_BTN_H, 10, accent, 0)
		h.border_width_bottom = 5
		h.border_color = accent
		b.add_theme_stylebox_override("hover", h)
		var p := box(C_BTN_P, 10, C_ACCENT, 2)
		p.border_width_bottom = 5
		b.add_theme_stylebox_override("pressed", p)
		b.add_theme_stylebox_override("hover_pressed", p)
	return b


static func label(text: String, size: int = 18, color: Color = C_TEXT, align: int = -1) -> Label:
	if align < 0:
		align = Tr.start_align()
	var l := Label.new()
	l.text = text
	l.text_direction = Tr.text_dir() as Control.TextDirection
	if Tr.is_ar():
		l.language = "ar"
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align as HorizontalAlignment
	return l


static func star_points(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI / 2.0 + float(i) * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	return pts


class StarRow extends Control:
	var count := 0
	var total := 3
	var size_r := 14.0
	func _init(n: int = 0, r: float = 14.0) -> void:
		count = n
		size_r = r
		custom_minimum_size = Vector2(total * (r * 2.3), r * 2.2)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _star(c: Vector2, r: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for k in 10:
			var ang := -PI / 2.0 + float(k) * PI / 5.0
			var rr := r if k % 2 == 0 else r * 0.45
			pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
		return pts
	func _draw() -> void:
		for i in total:
			var c := Vector2(size_r * 1.15 + i * size_r * 2.3, size_r * 1.1)
			var pts := _star(c, size_r)
			if i < count:
				draw_colored_polygon(pts, Color(1.0, 0.82, 0.25))
			else:
				draw_colored_polygon(pts, Color(0.22, 0.27, 0.38))
