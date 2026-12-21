extends Control
## Main menu, stage select, how-to-play and settings, over an animated night-city backdrop.

const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const SettingsView = preload("res://scripts/ui/settings_view.gd")
const HelpView = preload("res://scripts/ui/help_view.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Art = preload("res://scripts/game/art.gd")
const W = preload("res://scripts/ui/widgets.gd")
const LoopPath = preload("res://scripts/ui/loop_path.gd")

signal play_stage(id: int)


var content: Control
var screen := "home"
var traffic


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Ui.theme()
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(Backdrop.new())
	traffic = Traffic.new()
	add_child(traffic)
	add_child(_make_vignette())
	content = Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(content)
	_show_home()


func _make_vignette() -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1), Color(0.92, 0.94, 1.0), Color(0.35, 0.38, 0.55)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 144
	var vg := TextureRect.new()
	vg.texture = tex
	vg.stretch_mode = TextureRect.STRETCH_SCALE
	vg.size = Vector2(1280, 720)
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	vg.material = mat
	return vg


# ---------------------------------------------------------------- backdrop + traffic
class Backdrop extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.17, 0.14))
		for y in 18:
			for x in 32:
				var n := Art.hash2(x, y, 4)
				draw_rect(Rect2(x * 40, y * 40, 40, 40), Color(0.12 + n * 0.03, 0.2 + n * 0.04, 0.16 + n * 0.03, 0.55))
		# link roads between the rings
		for seg in [[Vector2(640, 50), Vector2(640, 210)], [Vector2(60, 360), Vector2(300, 360)], [Vector2(980, 360), Vector2(1220, 360)], [Vector2(640, 510), Vector2(640, 670)]]:
			draw_line(seg[0], seg[1], Color(0.6, 0.6, 0.58), 34.0)
			draw_line(seg[0], seg[1], Color(0.17, 0.18, 0.21), 28.0)
			draw_dashed_line(seg[0], seg[1], Color(1, 1, 1, 0.4), 1.8, 8.0)
		for rc in LoopPath.RINGS:
			var pts := PackedVector2Array()
			var per := LoopPath.length(rc)
			var n := 220
			for i in n + 1:
				pts.append(LoopPath.at(rc, per * float(i) / float(n))[0])
			draw_polyline(pts, Color(0.6, 0.6, 0.58), 36.0, true)
			draw_polyline(pts, Color(0.17, 0.18, 0.21), 30.0, true)
			draw_polyline(pts, Color(1, 1, 1, 0.35), 1.8, true)
		# scenery in the gaps
		for h in [[96, 150], [190, 60], [310, 70], [1140, 140], [1000, 62], [880, 70], [100, 520], [200, 630], [1160, 520], [1050, 640], [520, 60], [760, 640], [190, 250], [1070, 440], [400, 640]]:
			Art.house(self, h[0], h[1], 38, (h[0] + h[1]) % 5, true)
		var font := ThemeDB.fallback_font
		Art.garage(self, 190, 300, 76, D.TYPES[0]["color"], 0, font)
		Art.garage(self, 1030, 320, 76, D.TYPES[1]["color"], 1, font)
		Art.garage(self, 170, 440, 76, D.TYPES[2]["color"], 2, font)
		Art.garage(self, 1040, 190, 76, D.TYPES[4]["color"], 4, font)
		for i in 60:
			var p := Vector2(Art.hash2(i, 1, 77) * 1280.0, Art.hash2(i, 2, 77) * 720.0)
			var ok := true
			for rc in LoopPath.RINGS:
				var inner: Rect2 = rc.grow(-26.0)
				var outer: Rect2 = rc.grow(26.0)
				if outer.has_point(p) and not inner.has_point(p):
					ok = false
			if ok and Rect2(180, 280, 130, 270).has_point(p):
				ok = false
			if ok and Rect2(1020, 180, 100, 300).has_point(p):
				ok = false
			if ok:
				Art.tree(self, p, 12.0 + Art.hash2(i, 3, 77) * 6.0, Art.hash2(i, 4, 77))
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.03, 0.05, 0.16, 0.38))
		# lit windows and garage glow
		for h in [[96, 150], [190, 60], [310, 70], [1140, 140], [1000, 62], [880, 70], [100, 520], [200, 630], [1160, 520], [1050, 640], [520, 60], [760, 640], [190, 250], [1070, 440], [400, 640]]:
			draw_rect(Rect2(h[0] + 9, h[1] + 24, 6, 4), Color(1.0, 0.82, 0.4, 0.95))
			draw_rect(Rect2(h[0] + 22, h[1] + 24, 6, 4), Color(1.0, 0.82, 0.4, 0.95))
			Art.glow(self, Vector2(h[0] + 19, h[1] + 19), 36.0, Color(1.0, 0.8, 0.4, 0.35))
		for g in [[190, 300, 0], [1030, 320, 1], [170, 440, 2], [1040, 190, 4]]:
			var gc: Color = D.TYPES[g[2]]["color"]
			Art.glow(self, Vector2(g[0] + 38, g[1] + 38), 80.0, Color(gc.r, gc.g, gc.b, 0.4))
			Icons.rr(self, Rect2(g[0] + 5, g[1] + 5, 64, 28), Color(gc.r, gc.g, gc.b, 0.35), 6)


class Traffic extends Node2D:
	var t := 0.0
	var cars: Array = []

	func _init() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 16:
			cars.append({"ring": i % 3, "s": rng.randf(), "col": D.TYPES[rng.randi() % 5]["color"], "spd": rng.randf_range(0.04, 0.07), "dir": 1.0 if i % 2 == 0 else 1.0})

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		for c in cars:
			var rc: Rect2 = LoopPath.RINGS[c["ring"]]
			var per := LoopPath.length(rc)
			var lane := 7.0 if c["ring"] % 2 == 0 else -7.0
			var info := LoopPath.at(rc, (c["s"] + t * c["spd"]) * per)
			var ang: float = info[1]
			var pos: Vector2 = info[0] + Vector2.from_angle(ang + PI / 2.0) * lane
			var fwd := Vector2.from_angle(ang)
			var side := fwd.orthogonal()
			Art.glow(self, pos + fwd * 22.0, 28.0, Color(1.0, 0.95, 0.65, 0.4))
			Art.glow(self, pos + fwd * 8.0, 14.0, Color(1.0, 0.95, 0.7, 0.4))
			Art.car(self, pos, ang, c["col"])
			Art.glow(self, pos - fwd * 11.0, 10.0, Color(1.0, 0.15, 0.1, 0.45))


# ---------------------------------------------------------------- helpers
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


## Big menu button with an icon on its start side.
func _menu_button(icon: String, text: String, size: Vector2, accent: Color = Color(0, 0, 0, 0), font_size: int = 22) -> Button:
	var b := Ui.button(text, size, accent)
	b.add_theme_font_size_override("font_size", font_size)
	var ar := Tr.is_ar()
	b.add_child(W.Painter.new(func(ci: Control):
		var x: float = ci.size.x - 34.0 if ar else 34.0
		Icons.draw(ci, icon, Vector2(x, ci.size.y * 0.5), minf(ci.size.y * 0.3, 15.0), Color.WHITE)))
	return b


func _show_home() -> void:
	screen = "home"
	_clear_content()
	var v := _center_box(10)
	var title := Ui.label("GARAGE CITY", 92, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	title.add_theme_constant_override("shadow_offset_y", 5)
	v.add_child(title)
	var ar := Ui.label("مدينة الكراجات", 40, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)
	ar.add_theme_font_override("font", Tr.font_ar())
	ar.text_direction = Control.TEXT_DIRECTION_RTL
	ar.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	ar.add_theme_constant_override("outline_size", 8)
	v.add_child(ar)
	var tag := Ui.label(Tr.t("menu.tagline"), 21, Color(0.82, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	tag.add_theme_constant_override("outline_size", 6)
	v.add_child(tag)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 16)
	v.add_child(sp)
	var b1 := _menu_button("play", Tr.t("menu.play"), Vector2(360, 64), Ui.C_GOOD, 28)
	b1.pressed.connect(func(): _snd(); _show_stages())
	v.add_child(b1)
	var b2 := _menu_button("help", Tr.t("menu.howto"), Vector2(360, 54))
	b2.pressed.connect(func(): _snd(); _show_help())
	v.add_child(b2)
	var bs := _menu_button("gear", Tr.t("menu.settings"), Vector2(360, 54))
	bs.pressed.connect(func(): _snd(); _show_settings())
	v.add_child(bs)
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		var b3 := _menu_button("cross", Tr.t("menu.quit"), Vector2(360, 54))
		b3.pressed.connect(func(): get_tree().quit())
		v.add_child(b3)
	var tot := 0
	for s in D.STAGES:
		tot += Save.stars(s["id"])
	var sr := HBoxContainer.new()
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	sr.add_theme_constant_override("separation", 8)
	sr.add_child(W.IconView.new("star", 26, Color(1.0, 0.82, 0.25)))
	var sl := Ui.label("%d / %d" % [tot, D.STAGES.size() * 3], 20, Ui.C_DIM)
	sl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	sl.add_theme_constant_override("outline_size", 5)
	sr.add_child(sl)
	v.add_child(sr)


func _show_stages() -> void:
	screen = "stages"
	_clear_content()
	var v := _center_box(14)
	var head := Ui.label(Tr.t("menu.choose"), 44, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	head.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	head.add_theme_constant_override("outline_size", 10)
	v.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	v.add_child(grid)
	for s in D.STAGES:
		grid.add_child(_stage_card(s))
	grid.add_child(_stage_card(D.ENDLESS))
	var back := _menu_button("home", Tr.t("menu.back"), Vector2(220, 52))
	back.pressed.connect(func(): _snd(); _show_home())
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(back)
	v.add_child(hb)


func _stage_card(s: Dictionary) -> Control:
	var id: int = s["id"]
	var unlocked: bool = Save.endless_unlocked() if id == 0 else Save.unlocked(id)
	var accent: Color = D.TYPES[s["types"][0]]["color"]
	var b := Button.new()
	b.custom_minimum_size = Vector2(390, 124)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not unlocked
	var base := Ui.box(Color(0.1, 0.13, 0.2, 0.94), 16, Color(1, 1, 1, 0.12), 2)
	var hov := Ui.box(Color(0.15, 0.19, 0.3, 0.97), 16, accent, 2)
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("disabled", Ui.box(Color(0.08, 0.1, 0.15, 0.9), 16, Color(1, 1, 1, 0.06), 2))
	var rtl := Tr.is_ar()
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	b.add_child(m)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 14)
	hb.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	m.add_child(hb)
	# number badge
	var badge := W.Painter.new(func(ci: Control):
		var c := ci.size * 0.5
		ci.draw_circle(c + Vector2(0, 3), 34.0, Color(0, 0, 0, 0.35))
		ci.draw_circle(c, 34.0, accent.darkened(0.35) if unlocked else Color(0.2, 0.23, 0.3))
		ci.draw_arc(c, 31.0, 0, TAU, 32, accent if unlocked else Color(0.3, 0.34, 0.42), 3.0)
		if not unlocked:
			Icons.draw(ci, "lock", c, 17.0, Color(0.6, 0.65, 0.75))
		elif id == 0:
			Icons.draw(ci, "flag", c, 18.0, Color.WHITE))
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	badge.custom_minimum_size = Vector2(72, 72)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(badge)
	if unlocked and id > 0:
		var nl := Ui.label(str(id), 36, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_child(nl)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	hb.add_child(v)
	var l2 := Ui.label(Tr.t("stage.%d.name" % id), 25, Ui.C_TEXT if unlocked else Color(0.5, 0.55, 0.65))
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l2.clip_text = true
	v.add_child(l2)
	# garage types + weather
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	for ti in s["types"]:
		var ink := Color(0.1, 0.12, 0.18) if ti == D.T_WASH else (Color(0.9, 0.12, 0.12) if ti == D.T_ER else Color.WHITE)
		var iv := W.IconView.new("t%d" % ti, 24, ink if unlocked else Color(0.5, 0.55, 0.65), D.TYPES[ti]["color"] if unlocked else Color(0.2, 0.23, 0.3))
		row.add_child(iv)
	var wicon := ""
	match str(s["weather"]):
		"rain":
			wicon = "rain"
		"fog":
			wicon = "fog"
		"night", "nightfog":
			wicon = "moon"
	if wicon != "":
		row.add_child(W.IconView.new(wicon, 24, Color(0.75, 0.85, 1.0) if unlocked else Color(0.4, 0.45, 0.55)))
	v.add_child(row)
	if not unlocked:
		var need := Tr.t("menu.locked_endless") if id == 0 else Tr.t("menu.locked", [id - 1])
		var l3 := Ui.label(need, 15, Color(0.55, 0.6, 0.7))
		l3.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l3)
	elif id == 0:
		var l4 := Ui.label(Tr.t("menu.best", [Save.best_endless()]), 17, Ui.C_GOOD)
		l4.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l4)
	else:
		var sr := HBoxContainer.new()
		sr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sr.add_theme_constant_override("separation", 10)
		sr.add_child(Ui.StarRow.new(Save.stars(id), 11.0))
		var gl := Ui.label(Tr.t("card.goal", [int(s["goal"])]), 14, Ui.C_DIM)
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sr.add_child(gl)
		v.add_child(sr)
	b.pressed.connect(func(): _snd(); play_stage.emit(id))
	return b


func _show_help() -> void:
	screen = "help"
	_clear_content()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(cc)
	var hv := HelpView.new()
	hv.closed.connect(_show_home)
	cc.add_child(hv)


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
