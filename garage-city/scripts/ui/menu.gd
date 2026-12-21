extends Control
## Main menu, stage select and help screens, with an animated city backdrop.

const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const SettingsView = preload("res://scripts/ui/settings_view.gd")

signal play_stage(id: int)

var content: Control
var t := 0.0
var cars: Array = []
var screen := "home"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Ui.theme()
	mouse_filter = Control.MOUSE_FILTER_PASS
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 14:
		cars.append({"s": rng.randf(), "lane": rng.randi() % 3, "col": D.TYPES[rng.randi() % 5]["color"], "spd": rng.randf_range(0.05, 0.1)})
	content = Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(content)
	_show_home()


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _loop_pos(lane: int, s: float) -> Vector2:
	# rectangular loops of different sizes
	var rect: Rect2 = [Rect2(140, 110, 1000, 500), Rect2(300, 200, 680, 320), Rect2(60, 50, 1160, 620)][lane]
	var per: float = (rect.size.x + rect.size.y) * 2.0
	var d: float = fposmod(s, 1.0) * per
	if d < rect.size.x:
		return rect.position + Vector2(d, 0)
	d -= rect.size.x
	if d < rect.size.y:
		return rect.position + Vector2(rect.size.x, d)
	d -= rect.size.y
	if d < rect.size.x:
		return rect.position + Vector2(rect.size.x - d, rect.size.y)
	d -= rect.size.x
	return rect.position + Vector2(0, rect.size.y - d)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.13, 0.17, 0.25))
	for y in 18:
		for x in 32:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(x * 40, y * 40, 40, 40), Color(0.14, 0.18, 0.27))
	for rect in [Rect2(140, 110, 1000, 500), Rect2(300, 200, 680, 320), Rect2(60, 50, 1160, 620)]:
		draw_rect(rect, Color(0.25, 0.29, 0.38), false, 16.0)
		draw_rect(rect, Color(0.5, 0.55, 0.66, 0.5), false, 1.5)
	for c in cars:
		var p0: Vector2 = _loop_pos(c["lane"], c["s"] + t * c["spd"])
		var p1: Vector2 = _loop_pos(c["lane"], c["s"] + t * c["spd"] + 0.002)
		draw_set_transform(p0, (p1 - p0).angle(), Vector2.ONE)
		draw_rect(Rect2(-9, -5, 18, 10), c["col"])
		draw_rect(Rect2(1, -4, 5, 8), Color(0.15, 0.2, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.07, 0.12, 0.45))


func _clear_content() -> void:
	for ch in content.get_children():
		ch.queue_free()


func _snd() -> void:
	Snd.sfx("click")


## Android back button / Esc: go up one screen, or quit from the home screen.
func on_back() -> void:
	if screen == "home":
		if not OS.has_feature("web"):
			get_tree().quit()
	else:
		_show_home()


func _center_box(sep: int = 14) -> VBoxContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	cc.add_child(v)
	return v


func _show_home() -> void:
	screen = "home"
	_clear_content()
	var v := _center_box(12)
	var title := Ui.label("GARAGE CITY", 88, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	title.add_theme_constant_override("outline_size", 10)
	v.add_child(title)
	var ar := Ui.label("مدينة الكراجات", 40, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)
	ar.add_theme_font_override("font", Tr.font_ar())
	ar.text_direction = Control.TEXT_DIRECTION_RTL
	v.add_child(ar)
	v.add_child(Ui.label(Tr.t("menu.tagline"), 22, Ui.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 14)
	v.add_child(sp)
	var b1 := Ui.button(Tr.t("menu.play"), Vector2(340, 62), Ui.C_GOOD)
	b1.add_theme_font_size_override("font_size", 26)
	b1.pressed.connect(func(): _snd(); _show_stages())
	v.add_child(b1)
	var b2 := Ui.button(Tr.t("menu.howto"), Vector2(340, 52))
	b2.pressed.connect(func(): _snd(); _show_help())
	v.add_child(b2)
	var bs := Ui.button(Tr.t("menu.settings"), Vector2(340, 52))
	bs.pressed.connect(func(): _snd(); _show_settings())
	v.add_child(bs)
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		var b3 := Ui.button(Tr.t("menu.quit"), Vector2(340, 52))
		b3.pressed.connect(func(): get_tree().quit())
		v.add_child(b3)
	var tot := 0
	for s in D.STAGES:
		tot += Save.stars(s["id"])
	v.add_child(Ui.label(Tr.t("menu.stars", [tot, D.STAGES.size() * 3]), 18, Ui.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))


func _show_stages() -> void:
	screen = "stages"
	_clear_content()
	var v := _center_box(16)
	v.add_child(Ui.label(Tr.t("menu.choose"), 44, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	v.add_child(grid)
	for s in D.STAGES:
		grid.add_child(_stage_card(s))
	grid.add_child(_stage_card(D.ENDLESS))
	var back := Ui.button(Tr.t("menu.back"), Vector2(200, 52))
	back.pressed.connect(func(): _snd(); _show_home())
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(back)
	v.add_child(hb)


func _stage_card(s: Dictionary) -> Control:
	var id: int = s["id"]
	var unlocked: bool = Save.endless_unlocked() if id == 0 else Save.unlocked(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(380, 118)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not unlocked
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	b.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	m.add_child(v)
	var head := Tr.t("menu.endless") if id == 0 else Tr.t("menu.stage", [id])
	var l1 := Ui.label(head, 15, Ui.C_DIM)
	l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l1)
	var l2 := Ui.label(Tr.t("stage.%d.name" % id), 26, Ui.C_TEXT if unlocked else Color(0.5, 0.55, 0.65))
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l2)
	if not unlocked:
		var need := Tr.t("menu.locked_endless") if id == 0 else Tr.t("menu.locked", [id - 1])
		var l3 := Ui.label(need, 16, Color(0.5, 0.55, 0.65))
		l3.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l3)
	elif id == 0:
		var l4 := Ui.label(Tr.t("menu.best", [Save.best_endless()]), 18, Ui.C_GOOD)
		l4.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l4)
	else:
		v.add_child(Ui.StarRow.new(Save.stars(id), 13.0))
	b.pressed.connect(func(): _snd(); play_stage.emit(id))
	return b


func _show_help() -> void:
	screen = "help"
	_clear_content()
	var v := _center_box(14)
	v.add_child(Ui.label(Tr.t("help.title"), 44, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var panel := PanelContainer.new()
	v.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(m)
	var txt := Ui.label("", 19, Ui.C_TEXT)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.custom_minimum_size = Vector2(960, 0)
	txt.add_theme_font_size_override("font_size", 18)
	txt.text = Tr.t("help.body")
	m.add_child(txt)
	var back := Ui.button(Tr.t("menu.back"), Vector2(200, 52))
	back.pressed.connect(func(): _snd(); _show_home())
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(back)
	v.add_child(hb)


func _show_settings() -> void:
	screen = "settings"
	_clear_content()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(cc)
	var sv := SettingsView.new()
	sv.closed.connect(_show_home)
	sv.language_changed.connect(_on_language_changed)
	cc.add_child(sv)


func _on_language_changed() -> void:
	# Texts of the other screens are rebuilt when they are opened; keep the settings screen as it is.
	pass
