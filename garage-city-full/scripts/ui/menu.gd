extends Control
## Main menu, stage select, how-to-play and settings, over an animated night-city backdrop.

const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const SettingsView = preload("res://scripts/ui/settings_view.gd")
const BackupView = preload("res://scripts/ui/backup_view.gd")
const HelpView = preload("res://scripts/ui/help_view.gd")
const SkillTreeView = preload("res://scripts/ui/skill_tree_view.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Art = preload("res://scripts/game/art.gd")
const W = preload("res://scripts/ui/widgets.gd")
const LoopPath = preload("res://scripts/ui/loop_path.gd")
const Lv = preload("res://scripts/core/levels.gd")
const Sk = preload("res://scripts/core/skills.gd")

signal play_stage(id: int)


var content: Control
var screen := "home"
var traffic
var _quit_dlg: Control = null
var _region := 0                 # the region whose stages were open (the skill tree returns there)
var _skills_from := "world"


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
			draw_line(seg[0], seg[1], Color(0.288, 0.309, 0.336), 28.0)
			draw_dashed_line(seg[0], seg[1], Color(1, 1, 1, 0.4), 1.8, 8.0)
		for rc in LoopPath.RINGS:
			var pts := PackedVector2Array()
			var per := LoopPath.length(rc)
			var n := 220
			for i in n + 1:
				pts.append(LoopPath.at(rc, per * float(i) / float(n))[0])
			draw_polyline(pts, Color(0.6, 0.6, 0.58), 36.0, true)
			draw_polyline(pts, Color(0.288, 0.309, 0.336), 30.0, true)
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
				Art.tree(self, p + Vector2(0, 14), 12.0 + Art.hash2(i, 3, 77) * 6.0, Art.hash2(i, 4, 77))
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.03, 0.05, 0.16, 0.38))
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.36, 0.5, 0.72, 0.26))     # slate-blue tint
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
## Back from a stage: a campaign stage returns to the stages of its region (Back leads on to the main menu), the daily
## challenge and the endless city return to the home page. Stars, coins and unlocks are read again.
func reset(from_stage: int = 0) -> void:
	_close_quit()
	if from_stage > 0:
		_show_levels(Lv.region_of(from_stage))
	else:
		_show_home()


## "Quit the game?" small confirmation box.
func _ask_quit() -> void:
	if _quit_dlg != null:
		return
	var dlg := Control.new()
	dlg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dlg.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.1, 0.17, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.panel_box(18, 0.98, 22))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)
	var t := Ui.label(Tr.t("quit.title"), 34, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, false)
	t.custom_minimum_size = Vector2(440, 0)
	v.add_child(t)
	var body := Ui.label(Tr.t("quit.body"), 22, Ui.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	body.custom_minimum_size = Vector2(440, 0)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	hb.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	var yes := Ui.button(Tr.t("quit.yes"), Vector2(210, 58), Color(0.9, 0.35, 0.3))
	yes.pressed.connect(func(): _snd(); get_tree().quit())
	hb.add_child(yes)
	var no := Ui.button(Tr.t("quit.no"), Vector2(210, 58), Color(0.3, 0.8, 0.45))
	no.pressed.connect(func(): _snd(); _close_quit())
	hb.add_child(no)
	v.add_child(hb)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(panel)
	dlg.add_child(cc)
	add_child(dlg)
	_quit_dlg = dlg


## A small message box with one OK button (reuses the quit box slot so only one box is open at a time).
func _show_notice(title: String, body_text: String) -> void:
	if _quit_dlg != null:
		return
	var dlg := Control.new()
	dlg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dlg.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.1, 0.17, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.panel_box(18, 0.98, 22))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)
	var t := Ui.label(title, 34, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, false)
	t.custom_minimum_size = Vector2(480, 0)
	v.add_child(t)
	var body := Ui.label(body_text, 22, Ui.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	body.custom_minimum_size = Vector2(480, 0)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	var ok := Ui.button(Tr.t("notice.ok"), Vector2(210, 58), Color(0.3, 0.8, 0.45))
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func(): _snd(); _close_quit())
	v.add_child(ok)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(panel)
	dlg.add_child(cc)
	add_child(dlg)
	_quit_dlg = dlg


func _close_quit() -> void:
	if _quit_dlg != null:
		_quit_dlg.queue_free()
		_quit_dlg = null


func _clear_content() -> void:
	for ch in content.get_children():
		ch.queue_free()


func _snd() -> void:
	Snd.sfx("click")


## Android back button / Esc: go up one screen, or quit from the home screen.
func on_back() -> void:
	if screen == "home":
		if not OS.has_feature("web"):
			if _quit_dlg != null:
				_close_quit()            # back again = stay
			else:
				_ask_quit()
	elif screen == "levels":
		_show_world()
	elif screen == "skills":
		_close_skills()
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
	b.add_theme_font_size_override("font_size", Ui.ts(font_size))
	var ar := Tr.is_ar()
	b.add_child(W.Painter.new(func(ci: Control):
		var x: float = ci.size.x - 34.0 if ar else 34.0
		Icons.draw(ci, icon, Vector2(x, ci.size.y * 0.5), minf(ci.size.y * 0.3, 15.0), Color.WHITE)))
	return b


func _show_home() -> void:
	screen = "home"
	_clear_content()
	var v := _center_box(4)
	var title := Ui.label("PIT STOP CITY", 84, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	title.add_theme_constant_override("shadow_offset_y", 5)
	v.add_child(title)
	var ar := Ui.label("مدينة المحطات", 36, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)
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
	sp.custom_minimum_size = Vector2(0, 6)
	v.add_child(sp)
	var b1 := _menu_button("play", Tr.t("menu.play"), Vector2(380, 62), Ui.C_GOOD, 28)
	b1.pressed.connect(func(): _snd(); _show_world())
	v.add_child(b1)
	var mode_row := HBoxContainer.new()
	mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_row.add_theme_constant_override("separation", 10)
	v.add_child(mode_row)
	var bd := Ui.button(Tr.t("menu.daily"), Vector2(190, 52), Color(1.0, 0.6, 0.25))
	bd.pressed.connect(func():
		_snd()
		play_stage.emit(-1))
	mode_row.add_child(bd)
	var be := Ui.button(Tr.t("menu.endless2"), Vector2(190, 52), Color(0.4, 0.7, 1.0))
	be.pressed.connect(func():
		_snd()
		if Save.endless_unlocked():
			play_stage.emit(0)
		else:
			_show_notice(Tr.t("menu.endless2"), Tr.t("menu.endless_need", [Save.finished_stages(), Lv.LEVEL_COUNT])))      # a tap explains what is missing
	if not Save.endless_unlocked():
		be.modulate = Color(1, 1, 1, 0.7)
		var lk := W.IconView.new("lock", 26.0, Color(0.9, 0.93, 1.0))       # locked until every stage is finished; a tap says why
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lk.position = Vector2(190 - 6 - 26 if Tr.is_ar() else 6, 13)
		be.add_child(lk)
	mode_row.add_child(be)
	var dl: int = Save.daily_level()
	var won: int = Save.daily_coins(Lv.daily_key())
	var most: int = Sk.daily_max(dl, Lv.daily_duration(dl), int(Lv.daily_targets(dl)[2]), Save.skill_levels())
	var lh := Ui.label(Tr.t("daily.claimed", [won, most, dl]) if won > 0 else Tr.t("daily.prize", [most, dl]), 15, Ui.C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	lh.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	lh.add_theme_constant_override("outline_size", 5)
	v.add_child(lh)
	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_theme_constant_override("separation", 10)
	v.add_child(row2)
	var b2 := Ui.button(Tr.t("menu.howto"), Vector2(190, 50))
	b2.pressed.connect(func(): _snd(); _show_help())
	row2.add_child(b2)
	var bs := Ui.button(Tr.t("menu.settings"), Vector2(190, 50))
	bs.pressed.connect(func(): _snd(); _show_settings())
	row2.add_child(bs)
	if not OS.has_feature("web"):
		var b3 := Ui.button("✖  " + Tr.t("menu.quit"), Vector2(150, 50), Color(0.9, 0.35, 0.3))
		b3.pressed.connect(func(): _snd(); _ask_quit())
		row2.add_child(b3)
	var tot: int = Save.total_stars()
	var sr := HBoxContainer.new()
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	sr.add_theme_constant_override("separation", 8)
	sr.add_child(W.IconView.new("star", 26, Color(1.0, 0.82, 0.25)))
	var sl := Ui.label("%d / %d" % [tot, Lv.LEVEL_COUNT * 3], 20, Ui.C_DIM)
	sl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	sl.add_theme_constant_override("outline_size", 5)
	sr.add_child(sl)
	var bk := Ui.button("☁ " + Tr.t("backup.menu"), Vector2(0, 38))     # optional progress backup (no account)
	bk.add_theme_font_size_override("font_size", Ui.ts(16))
	bk.pressed.connect(func(): _snd(); _open_backup())
	sr.add_child(bk)
	v.add_child(sr)


func _open_backup() -> void:
	var bv := BackupView.open(self)
	bv.restored.connect(_show_home)           # refresh the star count behind the dialog


## Coins and the skill-tree button in the top corner of the world / stage screens.
func _corner_skills() -> void:
	var ar := Tr.is_ar()
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.layout_direction = Control.LAYOUT_DIRECTION_LTR          # same top-right spot in both languages
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", Ui.box(Color(0.08, 0.1, 0.15, 0.95), 24, Color(1.0, 0.8, 0.28, 0.7), 2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.layout_direction = Control.LAYOUT_DIRECTION_RTL if ar else Control.LAYOUT_DIRECTION_LTR
	chip.add_child(h)
	var ic := W.IconView.new("coin", 34, Color.WHITE, Color(0.85, 0.62, 0.1))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var cl := Ui.label(str(Save.coins()), 28, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(cl)
	box.add_child(chip)
	var sb := _menu_button("star", Tr.t("menu.skills"), Vector2(300, 56), Color(1.0, 0.8, 0.28), 21)
	sb.pressed.connect(func(): _snd(); _show_skills())
	box.add_child(sb)
	# pinned to the top right with a margin, growing leftwards; the holder stays left-to-right so Arabic does not mirror the anchors
	var holder := Control.new()
	holder.layout_direction = Control.LAYOUT_DIRECTION_LTR
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.offset_left = -36.0
	box.offset_right = -36.0
	box.offset_top = 14.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	holder.add_child(box)
	content.add_child(holder)


func _show_skills() -> void:
	_skills_from = screen
	screen = "skills"
	_clear_content()
	var sv := SkillTreeView.new()
	sv.closed.connect(_close_skills)
	content.add_child(sv)


func _close_skills() -> void:
	if _skills_from == "levels":
		_show_levels(_region)
	else:
		_show_world()


func _show_world() -> void:
	screen = "world"
	_clear_content()
	var v := _center_box(18)
	var head := Ui.label(Tr.t("menu.world"), 44, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	head.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	head.add_theme_constant_override("outline_size", 10)
	v.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	v.add_child(row)
	for r in Lv.REGION_COUNT:
		row.add_child(_region_card(r))
	var back := _menu_button("home", Tr.t("menu.back"), Vector2(220, 52))
	back.pressed.connect(func(): _snd(); _show_home())
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(back)
	v.add_child(hb)
	_corner_skills()


const THEME_COL := {
	"meadow": [Color(0.36, 0.62, 0.3), Color(0.25, 0.46, 0.22)],
	"autumn": [Color(0.62, 0.5, 0.25), Color(0.46, 0.32, 0.16)],
	"oldtown": [Color(0.38, 0.42, 0.52), Color(0.431, 0.494, 0.576)],
	"desert": [Color(0.84, 0.68, 0.4), Color(0.7, 0.5, 0.26)],
	"snow": [Color(0.82, 0.88, 0.95), Color(0.6, 0.7, 0.82)],
}


func _region_card(r: int) -> Control:
	var reg: Dictionary = Lv.REGIONS[r]
	var unlocked: bool = Save.unlocked(r * Lv.PER_REGION + 1)
	var cols: Array = THEME_COL[reg["theme"]]
	var b := Button.new()
	b.custom_minimum_size = Vector2(236, 412)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not unlocked
	var base := Ui.box(Color(0.200, 0.252, 0.320, 0.94), 18, Color(1, 1, 1, 0.12), 2)
	var hov := Ui.box(Color(0.300, 0.378, 0.480, 0.97), 18, cols[0], 3)
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("disabled", Ui.box(Color(0.155, 0.192, 0.240, 0.9), 18, Color(1, 1, 1, 0.06), 2))
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	b.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)
	var theme_key: String = reg["theme"]
	var art := W.Painter.new(func(ci: Control):
		var rc := Rect2(Vector2.ZERO, ci.size)
		Icons.rr(ci, rc, cols[0] if unlocked else Color(0.359, 0.411, 0.480), 12.0)
		# a tiny landscape: river band, roads, little houses
		var w := ci.size.x
		var h := ci.size.y
		var dark: Color = cols[1] if unlocked else Color(0.287, 0.329, 0.384)
		ci.draw_rect(Rect2(0, h * 0.62, w, h * 0.38), dark.lerp(cols[0], 0.3))
		if r == 1 or r == 4:
			ci.draw_rect(Rect2(w * 0.55, 0, w * 0.18, h), Color(0.3, 0.55, 0.85, 0.9) if unlocked else Color(0.371, 0.439, 0.528))
		ci.draw_rect(Rect2(0, h * 0.5, w, 7), Color(0.479, 0.521, 0.576) if theme_key != "desert" else Color(0.32, 0.28, 0.25))
		ci.draw_rect(Rect2(w * 0.3, h * 0.2, 7, h * 0.7), Color(0.479, 0.521, 0.576))
		for k in 4:
			var hx := w * (0.12 + 0.22 * k)
			var hy := h * (0.26 if k % 2 == 0 else 0.7)
			var hc: Color = [Color(0.85, 0.4, 0.35), Color(0.35, 0.6, 0.9), Color(0.95, 0.75, 0.3), Color(0.5, 0.8, 0.5)][k]
			ci.draw_rect(Rect2(hx, hy, 18, 16), hc if unlocked else Color(0.519, 0.571, 0.640))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(hx - 2, hy), Vector2(hx + 9, hy - 9), Vector2(hx + 20, hy)]), (hc.darkened(0.3)) if unlocked else Color(0.439, 0.491, 0.560))
		if not unlocked:
			Icons.draw(ci, "lock", ci.size * 0.5, 22.0, Color(0.7, 0.75, 0.85)))
	art.custom_minimum_size = Vector2(0, 110)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(art)
	var nm := Ui.label(Tr.t("region.%d.name" % r), 25, Ui.C_TEXT if unlocked else Color(0.5, 0.55, 0.65), HORIZONTAL_ALIGNMENT_CENTER)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nm)
	var ds := Ui.label(Tr.t("region.%d.desc" % r), 15, Ui.C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(ds)
	var info := Ui.label(Tr.t("menu.region_stars", [Save.region_stars(r), Lv.PER_REGION * 3]) if unlocked else Tr.t("menu.region_locked"), 17, Ui.C_GOOD if unlocked else Color(0.55, 0.6, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	b.pressed.connect(func(): _snd(); _show_levels(r))
	return b


func _show_levels(r: int) -> void:
	screen = "levels"
	_region = r
	_clear_content()
	var v := _center_box(14)
	var head := Ui.label(Tr.t("region.%d.name" % r), 44, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	head.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	head.add_theme_constant_override("outline_size", 10)
	v.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	v.add_child(grid)
	for k in Lv.PER_REGION:
		grid.add_child(_stage_card(D.stage_by_id(r * Lv.PER_REGION + k + 1)))
	var back := _menu_button("home", Tr.t("menu.back"), Vector2(220, 52))
	back.pressed.connect(func(): _snd(); _show_world())
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(back)
	v.add_child(hb)
	_corner_skills()


func _stage_card(s: Dictionary) -> Control:
	var id: int = s["id"]
	var unlocked: bool = Save.endless_unlocked() if id == 0 else Save.unlocked(id)
	var accent: Color = D.TYPES[s["types"][0]]["color"]
	var b := Button.new()
	b.custom_minimum_size = Vector2(390, 124)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not unlocked
	var base := Ui.box(Color(0.200, 0.252, 0.320, 0.94), 16, Color(1, 1, 1, 0.12), 2)
	var hov := Ui.box(Color(0.300, 0.378, 0.480, 0.97), 16, accent, 2)
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("disabled", Ui.box(Color(0.155, 0.192, 0.240, 0.9), 16, Color(1, 1, 1, 0.06), 2))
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
		ci.draw_circle(c, 34.0, accent.darkened(0.35) if unlocked else Color(0.359, 0.411, 0.480))
		ci.draw_arc(c, 31.0, 0, TAU, 32, accent if unlocked else Color(0.527, 0.590, 0.672), 3.0)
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
		var iv := W.IconView.new("t%d" % ti, 24, ink if unlocked else Color(0.5, 0.55, 0.65), D.TYPES[ti]["color"] if unlocked else Color(0.359, 0.411, 0.480))
		row.add_child(iv)
	var wicon := ""
	match str(s["weather"]):
		"rain", "storm":
			wicon = "rain"
		"fog":
			wicon = "fog"
		"night", "nightfog":
			wicon = "moon"
		"snow", "sand":
			wicon = "cloud"
	if wicon != "":
		row.add_child(W.IconView.new(wicon, 24, Color(0.75, 0.85, 1.0) if unlocked else Color(0.4, 0.45, 0.55)))
	if unlocked:
		var mech: Array = []
		if s["oneways"].size() > 0 or s["tools"].has("oneway") and id == 13:
			mech.append("oneway")
		if float(s["vip"]) > 0.0:
			mech.append("vip")
		if float(s["combo"]) > 0.0:
			mech.append("combo")
		if bool(s["power_cut"]):
			mech.append("bolt")
		if bool(s["festival"]):
			mech.append("party")
		for mi in mech:
			row.add_child(W.IconView.new(mi, 22, Color(1, 1, 1)))
	v.add_child(row)
	if not unlocked:
		var need := Tr.t("menu.endless_locked", [Lv.LEVEL_COUNT]) if id == 0 else Tr.t("menu.locked", [id - 1])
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
