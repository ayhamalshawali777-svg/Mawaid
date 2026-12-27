extends RefCounted
## Small reusable UI widgets built on Icons: IconView, Chip (HUD stat), ToolBtn (toolbar), RoundBtn (icon-only button).

const Ui = preload("res://scripts/ui/ui.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Tr = preload("res://scripts/systems/i18n.gd")


## A square that just draws one icon.
class IconView extends Control:
	var icon := ""
	var color := Color.WHITE
	var back := Color(0, 0, 0, 0)   # optional rounded background
	var pad := 0.78
	func _init(id: String = "", size_px: float = 24.0, col: Color = Color.WHITE, bg: Color = Color(0, 0, 0, 0)) -> void:
		icon = id
		color = col
		back = bg
		custom_minimum_size = Vector2(size_px, size_px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_icon(id: String, col: Color = Color.WHITE) -> void:
		icon = id
		color = col
		queue_redraw()
	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.5
		if back.a > 0.0:
			Icons.rr(self, Rect2(Vector2.ZERO, size), back, r * 0.5)
		Icons.draw(self, icon, size * 0.5, r * pad, color)


## Child control that runs a draw callback; children always draw above the parent Button's style box.
class Painter extends Control:
	var fn: Callable
	func _init(f: Callable) -> void:
		fn = f
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		fn.call(self)


## HUD statistic: icon, small caption, value. Value colour can be changed.
class Chip extends HBoxContainer:
	var icon_view
	var cap: Label
	var val: Label
	func _init(icon_id: String, caption: String, min_w: float, icon_col: Color = Color.WHITE) -> void:
		add_theme_constant_override("separation", 6)
		custom_minimum_size = Vector2(min_w, 0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_view = IconView.new(icon_id, 30.0, icon_col)
		icon_view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(icon_view)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		cap = Ui.label(caption, Ui.hs(12), Ui.C_DIM, HORIZONTAL_ALIGNMENT_LEFT, false)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(cap)
		val = Ui.label("", Ui.hs(19), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, false)
		val.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(val)
	func set_value(text: String, col: Color = Color(0.93, 0.95, 1.0)) -> void:
		val.text = text
		val.add_theme_color_override("font_color", col)


## A number with its icon and a short caption (goal and limits of a stage, the result).
class Tile extends PanelContainer:
	func _init(icon_id: String, value: String, caption: String, col: Color = Color.WHITE, w: float = 122.0) -> void:
		custom_minimum_size = Vector2(w, 0)
		var st := Ui.box(Color(0.1, 0.13, 0.18, 0.75), 14, Color(1, 1, 1, 0.07), 1)
		st.content_margin_left = 6
		st.content_margin_right = 6
		st.content_margin_top = 8
		st.content_margin_bottom = 6
		add_theme_stylebox_override("panel", st)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		add_child(v)
		var iv := IconView.new(icon_id, 30.0, col)
		iv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(iv)
		var n := Ui.label(value, 23, col.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER)
		n.text_direction = Control.TEXT_DIRECTION_LTR
		n.add_theme_font_override("font", Ui.bold(false))
		v.add_child(n)
		var c := Ui.label(caption, 13, Ui.C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
		c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(c)


## On / off switch.
class Switch extends Button:
	var on := false
	var _k := 0.0
	func _init(is_on: bool) -> void:
		on = is_on
		_k = 1.0 if on else 0.0
		custom_minimum_size = Vector2(84, 44)
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		set_process(false)
		pressed.connect(func():
			on = not on
			set_process(true))
	func _process(delta: float) -> void:
		_k = move_toward(_k, 1.0 if on else 0.0, delta * 8.0)
		queue_redraw()
		if is_equal_approx(_k, 1.0 if on else 0.0):
			set_process(false)
	func _draw() -> void:
		var r := Rect2(size.x * 0.5 - 34.0, size.y * 0.5 - 17.0, 68, 34)
		Icons.rr(self, r.grow(2.0), Color(0, 0, 0, 0.3), 19)
		Icons.rr(self, r, Color(0.36, 0.43, 0.53).lerp(Color(0.2, 0.7, 0.4), _k), 17)
		draw_circle(Vector2(lerpf(r.position.x + 17.0, r.end.x - 17.0, _k), r.get_center().y), 13.0, Color.WHITE)


## A message on a dark rounded strip with an icon.
class Pill extends PanelContainer:
	var icon_view: IconView
	var lbl: Label
	func _init(px: int) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", 9)
		h.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
		add_child(h)
		icon_view = IconView.new("star", 26.0)
		icon_view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(icon_view)
		lbl = Ui.label("", px, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(lbl)
	func set_look(icon_id: String, col: Color) -> void:
		icon_view.set_icon(icon_id, col)
		var st := Ui.box(Color(0.09, 0.115, 0.155, 0.92), 17, Color(col, 0.75), 2)
		st.content_margin_left = 16
		st.content_margin_right = 16
		st.content_margin_top = 5
		st.content_margin_bottom = 5
		add_theme_stylebox_override("panel", st)


## Toolbar button: big icon on top, label and cost underneath, accent colour bar, selected glow.
class ToolBtn extends Button:
	var tool_id := ""
	var accent := Color.WHITE
	var icon_id := ""
	var lbl: Label
	var cost: Label
	var free_n := 0                 # how many free uses the player holds of this tool (perk cards): shown as a badge
	var cost_text := ""
	var cost_col := Color.WHITE
	func _init(tid: String, icon_name: String, label_text: String, cost_str: String, accent_col: Color, w: float = 92.0) -> void:
		cost_text = cost_str
		tool_id = tid
		icon_id = icon_name
		accent = accent_col
		custom_minimum_size = Vector2(w, 82)
		focus_mode = Control.FOCUS_NONE
		toggle_mode = true
		add_theme_stylebox_override("normal", Ui.box(Color(0.231, 0.283, 0.352, 0.96), 12, Color(1, 1, 1, 0.08), 1))
		add_theme_stylebox_override("hover", Ui.box(Color(0.327, 0.400, 0.496, 0.98), 12, Color(1, 1, 1, 0.18), 1))
		var sel := Ui.box(Color(0.390, 0.485, 0.608, 1.0), 12, accent_col, 3)
		add_theme_stylebox_override("pressed", sel)
		add_theme_stylebox_override("hover_pressed", sel)
		var fs: int = Ui.hs(13) if w >= 88.0 else Ui.hs(12)
		lbl = Ui.label(label_text, fs, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		lbl.offset_top = -41
		lbl.offset_bottom = -20
		lbl.clip_text = true
		add_child(lbl)
		cost_col = accent_col.lightened(0.35)
		cost = Ui.label(cost_str, Ui.hs(12), cost_col, HORIZONTAL_ALIGNMENT_CENTER, false)
		cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		cost.offset_top = -20
		cost.offset_bottom = -2
		add_child(cost)
		add_child(Painter.new(_paint))
	func _ready() -> void:
		# shrink the caption until the whole word fits the button
		var f: Font = lbl.get_theme_font("font")
		var fs: int = lbl.get_theme_font_size("font_size")
		while fs > 11 and f.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > custom_minimum_size.x - 6.0:
			fs -= 1
		lbl.add_theme_font_size_override("font_size", fs)
	## The normal price text (changes when a skill makes the tool cheaper).
	func set_base_cost(text: String) -> void:
		if text == cost_text:
			return
		cost_text = text
		if free_n == 0:
			cost.text = text
	## Shows "2x" and "FREE" while the player holds free uses of this tool; back to the normal price at zero.
	func set_free(n: int, free_text: String) -> void:
		if n == free_n:
			return
		free_n = n
		cost.text = free_text if n > 0 else cost_text
		cost.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55) if n > 0 else cost_col)
		for ch in get_children():
			if ch is Painter:
				ch.queue_redraw()
	func _paint(ci: Control) -> void:
		_paint_icon(ci)
		if free_n > 0:
			var f: Font = ci.get_theme_default_font()
			var txt := "%d\u00d7" % free_n
			var fs := 15
			var tw: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var pill := Rect2(ci.size.x - tw - 14.0, 1.0, tw + 11.0, 20.0)
			Icons.rr(ci, pill.grow(1.5), Color(0.05, 0.25, 0.1, 0.95), 10)
			Icons.rr(ci, pill, Color(0.25, 0.8, 0.4), 9)
			ci.draw_string(f, Vector2(pill.position.x + 5.5, pill.position.y + 15.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.02, 0.2, 0.06))
	func _paint_icon(ci: Control) -> void:
		var c := Vector2(ci.size.x * 0.5, 23.0)
		if icon_id.begins_with("t"):
			if icon_id == "t5":
				Icons.rr(ci, Rect2(c.x - 17, c.y - 17, 34, 34), Color(0.96, 0.96, 0.98), 9)
				Icons.draw(ci, icon_id, c, 12.0, Color(0.9, 0.15, 0.15))
			else:
				Icons.rr(ci, Rect2(c.x - 17, c.y - 17, 34, 34), accent.darkened(0.12), 9)
				Icons.draw(ci, icon_id, c, 12.0, Color.WHITE)
		else:
			Icons.draw(ci, icon_id, c, 16.0, Color.WHITE)


## Round-ish icon-only button (zoom buttons, speed buttons, menu button).
class RoundBtn extends Button:
	var icon_id := ""
	var icon_col := Color.WHITE
	var icon_scale := 0.5
	func _init(id: String, w: float = 44.0, h: float = 36.0, col: Color = Color.WHITE) -> void:
		icon_id = id
		icon_col = col
		custom_minimum_size = Vector2(w, h)
		focus_mode = Control.FOCUS_NONE
		add_theme_stylebox_override("normal", Ui.box(Color(0.267, 0.325, 0.400, 0.92), 10, Color(1, 1, 1, 0.1), 1))
		add_theme_stylebox_override("hover", Ui.box(Color(0.386, 0.476, 0.592, 0.96), 10, Color(1, 1, 1, 0.22), 1))
		var p := Ui.box(Color(0.27, 0.34, 0.54, 1.0), 10, Ui.C_ACCENT, 2)
		add_theme_stylebox_override("pressed", p)
		add_theme_stylebox_override("hover_pressed", p)
		add_child(Painter.new(_paint))
	func _paint(ci: Control) -> void:
		var r: float = minf(ci.size.x, ci.size.y) * icon_scale * 0.62
		Icons.draw(ci, icon_id, ci.size * 0.5, r, icon_col)
	func set_icon(id: String) -> void:
		icon_id = id
		for ch in get_children():
			ch.queue_redraw()
