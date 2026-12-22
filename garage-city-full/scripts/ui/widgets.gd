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


## Toolbar button: big icon on top, label and cost underneath, accent colour bar, selected glow.
class ToolBtn extends Button:
	var tool_id := ""
	var accent := Color.WHITE
	var icon_id := ""
	var lbl: Label
	var cost: Label
	func _init(tid: String, icon_name: String, label_text: String, cost_text: String, accent_col: Color, w: float = 92.0) -> void:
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
		cost = Ui.label(cost_text, Ui.hs(12), accent_col.lightened(0.35), HORIZONTAL_ALIGNMENT_CENTER, false)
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
	func _paint(ci: Control) -> void:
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
