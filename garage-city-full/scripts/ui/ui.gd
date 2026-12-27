extends RefCounted
## Shared UI helpers: theme, styled buttons, star rows.

const C_BG := Color(0.202, 0.245, 0.301)
const C_BTN := Color(0.317, 0.388, 0.480)
const C_BTN_H := Color(0.426, 0.526, 0.656)
const C_BTN_P := Color(0.29, 0.36, 0.56)
const C_TEXT := Color(0.96, 0.97, 1.0)
const C_DIM := Color(0.76, 0.82, 0.92)
const C_ACCENT := Color(1.0, 0.78, 0.25)
const C_GOOD := Color(0.4, 0.88, 0.55)
const C_BAD := Color(1.0, 0.4, 0.35)

const Ui_ACCENT_FILL := Color(0.98, 0.74, 0.22)
const Tr = preload("res://scripts/systems/i18n.gd")
const Save = preload("res://scripts/systems/save.gd")

static var _theme: Theme = null


## Player-chosen text size: 0 normal, 1 large (default), 2 extra large.
static func text_scale() -> float:
	match int(Save.get_setting("text_size")):
		0:
			return 1.0
		2:
			return 1.4
	return 1.2


## Like ts() but capped, for the crowded in-game bars so they never overflow the screen.
static func hs(size: int) -> int:
	var k := minf(text_scale(), 1.25)
	if Tr.is_ar():
		k *= 0.8      # the Arabic face is visually larger and taller
	return int(round(float(size) * k))


## Scales a font size by the text-size setting; small captions never drop below 15 px when enlarged.
static func ts(size: int) -> int:
	var sc := text_scale()
	var v: int = int(round(float(size) * sc))
	if sc > 1.01:
		v = maxi(v, 15)
	return v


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
	var s := box(Color(0.175, 0.215, 0.272, alpha), radius, Color(0.62, 0.74, 0.95, 0.42), 2)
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
	t.default_font_size = ts(18)
	t.set_color("font_color", "Label", C_TEXT)
	for cls in ["Button", "CheckButton"]:
		t.set_stylebox("normal", cls, box(C_BTN))
		t.set_stylebox("hover", cls, box(C_BTN_H))
		t.set_stylebox("pressed", cls, box(C_BTN_P, 10, C_ACCENT, 2))
		t.set_stylebox("hover_pressed", cls, box(C_BTN_P, 10, C_ACCENT, 2))
		t.set_stylebox("disabled", cls, box(Color(0.263, 0.315, 0.384)))
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
		t.set_color("font_color", cls, C_TEXT)
		t.set_color("font_hover_color", cls, Color.WHITE)
		t.set_color("font_pressed_color", cls, Color.WHITE)
		t.set_color("font_disabled_color", cls, Color(0.45, 0.5, 0.6))
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	for pair in [["slider", Color(0.386, 0.476, 0.592)], ["grabber_area", Ui_ACCENT_FILL], ["grabber_area_highlight", Ui_ACCENT_FILL.lightened(0.15)]]:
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
	_theme.default_font_size = ts(18)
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
	springy(b)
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


## The main button of a screen: filled with its colour.
static func fill_button(text: String, min_size: Vector2, col: Color, ink: Color = Color.WHITE) -> Button:
	var b := button(text, min_size)
	for st in [["normal", col], ["hover", col.lightened(0.1)], ["pressed", col.darkened(0.12)], ["hover_pressed", col.darkened(0.12)]]:
		var s := box(st[1], 14)
		s.border_width_bottom = 5
		s.border_color = col.darkened(0.3)
		s.border_blend = false
		b.add_theme_stylebox_override(st[0], s)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, ink)
	b.add_theme_font_override("font", bold())
	return b


## Makes a button give way a little under the finger.
static func springy(b: Button) -> Button:
	b.button_down.connect(func() -> void: _press(b, 0.96))
	b.button_up.connect(func() -> void: _press(b, 1.0))
	return b


static func _press(b: Button, to: float) -> void:
	if b.is_inside_tree():
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(to, to), 0.07)


## Shrinks the text of a button until it fits next to its icon.
static func fit(b: Button, room: float, size: int) -> void:
	var f: Font = Tr.font()
	while size > 11 and f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
		size -= 1
	b.add_theme_font_size_override("font_size", size)


static var _bold := {}


## The bold face of the current language (or of the given one), for titles and numbers.
static func bold(ar: bool = Tr.is_ar()) -> Font:
	if not _bold.has(ar):
		var v := FontVariation.new()
		v.base_font = Tr.font_ar() if ar else ThemeDB.fallback_font
		if ar:
			v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
		else:
			v.variation_embolden = 0.5
		_bold[ar] = v
	return _bold[ar]


## A heading: bold, with a dark outline so it reads on any picture.
static func title(text: String, size: int, color: Color = C_ACCENT, ar: bool = Tr.is_ar(), scaled: bool = true) -> Label:
	var l := label(text, size, color, HORIZONTAL_ALIGNMENT_CENTER, scaled)
	l.text_direction = (Control.TEXT_DIRECTION_RTL if ar else Control.TEXT_DIRECTION_LTR) as Control.TextDirection
	l.add_theme_font_override("font", bold(ar))
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.07, 0.13, 0.85))
	l.add_theme_constant_override("outline_size", maxi(6, size / 6))
	return l


static func label(text: String, size: int = 18, color: Color = C_TEXT, align: int = -1, scaled: bool = true) -> Label:
	if align < 0:
		align = Tr.start_align()
	var l := Label.new()
	l.text = text
	l.text_direction = Tr.text_dir() as Control.TextDirection
	l.layout_direction = Control.LAYOUT_DIRECTION_LTR         # "right" stays right, also inside a mirrored row
	if Tr.is_ar():
		l.language = "ar"
		l.add_theme_constant_override("line_spacing", -7)     # the Arabic font has very tall lines
	l.add_theme_font_size_override("font_size", ts(size) if scaled else size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align as HorizontalAlignment
	if size >= 28:                          # headings
		l.add_theme_font_override("font", bold())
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
	var _t := 9.0
	## With `pop` the earned stars jump in one after the other.
	func _init(n: int = 0, r: float = 14.0, pop: bool = false) -> void:
		count = n
		size_r = r
		_t = 0.0 if pop else 9.0
		set_process(pop)
		custom_minimum_size = Vector2(total * (r * 2.3), r * 2.2)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t > 2.4:
			set_process(false)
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
			var k: float = clampf((_t - 0.25 - 0.35 * i) / 0.3, 0.0, 1.0)
			if i >= count or k < 1.0:
				draw_colored_polygon(_star(c, size_r), Color(0.33, 0.4, 0.5))
			if i < count and k > 0.0:
				var r: float = size_r * (k + 0.45 * sin(k * PI))
				draw_colored_polygon(_star(c, r), Color(0.86, 0.6, 0.08))
				draw_colored_polygon(_star(c - Vector2(0, r * 0.05), r * 0.86), Color(1.0, 0.84, 0.28))
