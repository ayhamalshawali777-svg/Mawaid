extends Control
## Main menu, stage select, how-to-play and settings, in front of a living 3D town (menu_town.gd).

const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const SettingsView = preload("res://scripts/ui/settings_view.gd")
const BackupView = preload("res://scripts/ui/backup_view.gd")
const HelpView = preload("res://scripts/ui/help_view.gd")
const SkillTreeView = preload("res://scripts/ui/skill_tree_view.gd")
const AlbumView = preload("res://scripts/ui/album_view.gd")
const Ch = preload("res://scripts/core/challenges.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const W = preload("res://scripts/ui/widgets.gd")
const MenuTown = preload("res://scripts/world3d/menu_town.gd")
const Thumb = preload("res://scripts/ui/thumbs.gd")
const Lv = preload("res://scripts/core/levels.gd")
const Sk = preload("res://scripts/core/skills.gd")

signal play_stage(id: int)


var town: MenuTown
var shade: Control
var content: Control
var screen := "home"
var _quit_dlg: Control = null
var _region := 0                 # the region whose stages were open (the skill tree returns there)
var _skills_from := "world"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Ui.theme()
	mouse_filter = Control.MOUSE_FILTER_PASS
	town = MenuTown.new()
	add_child(town)
	shade = W.Painter.new(_paint_shade)
	add_child(shade)
	content = Control.new()                 # the menus keep their 1280 x 720 in the middle of a wider or taller window
	content.set_anchors_preset(Control.PRESET_CENTER)
	content.offset_left = -640
	content.offset_right = 640
	content.offset_top = -360
	content.offset_bottom = 360
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	_show_home()


## The town makes room for the stage: it leaves the tree (nothing of it is drawn then) and comes back with the menu.
func sleep() -> void:
	if town.get_parent() != null:
		remove_child(town)


func wake() -> void:
	if town.get_parent() == null:
		add_child(town)
		move_child(town, 0)
		town.awake()


## Darkens the picture where the texts are: the side with the buttons on the home page, all of it behind the cards.
func _paint_shade(ci: Control) -> void:
	var z := ci.size
	var ink := Color(0.035, 0.055, 0.095)
	if screen != "home":
		ci.draw_rect(Rect2(Vector2.ZERO, z), Color(ink, 0.58))
		return
	var ar := Tr.is_ar()
	var w := minf(z.x * 0.5 + 90.0, 860.0)
	var x0 := z.x if ar else 0.0
	var x1 := z.x - w if ar else w
	var xm := lerpf(x0, x1, 0.52)
	var a := Color(ink, 0.9)
	var b := Color(ink, 0.62)
	var c := Color(ink, 0.0)
	ci.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(xm, 0), Vector2(xm, z.y), Vector2(x0, z.y)]), PackedColorArray([a, b, b, a]))
	ci.draw_polygon(PackedVector2Array([Vector2(xm, 0), Vector2(x1, 0), Vector2(x1, z.y), Vector2(xm, z.y)]), PackedColorArray([b, c, c, b]))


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
	shade.queue_redraw()
	town.side = (-1.0 if Tr.is_ar() else 1.0) if screen == "home" else 0.0
	for ch in content.get_children():
		ch.queue_free()


func _snd() -> void:
	Snd.sfx("click")


## Esc: go up one screen, or quit from the home screen.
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
	var ar := Tr.is_ar()
	var hold := _ltr_layer()
	var v := VBoxContainer.new()               # one column at the side where reading starts; the town has the rest
	v.layout_direction = Control.LAYOUT_DIRECTION_RTL if ar else Control.LAYOUT_DIRECTION_LTR
	v.add_theme_constant_override("separation", 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	hold.add_child(v)                          # (first in the tree: the direction of the parent counts for the place)
	v.position = Vector2(1280.0 - HOME_W - 56.0 if ar else 56.0, 10)
	v.size = Vector2(HOME_W, 700)
	# the name in the player's language, the other one small underneath
	var side := HORIZONTAL_ALIGNMENT_RIGHT if ar else HORIZONTAL_ALIGNMENT_LEFT
	var big := Ui.title("مدينة المحطات" if ar else "PIT STOP CITY", 54 if ar else 58, Color.WHITE, ar, false)
	big.horizontal_alignment = side
	v.add_child(big)
	var row0 := HBoxContainer.new()
	row0.add_theme_constant_override("separation", 12)
	v.add_child(row0)
	var badge := Ui.label("3D", 22, Color(0.1, 0.12, 0.16), HORIZONTAL_ALIGNMENT_CENTER, false)
	badge.add_theme_font_override("font", Ui.bold(false))
	badge.custom_minimum_size = Vector2(52, 34)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_stylebox_override("normal", Ui.box(Ui.C_ACCENT, 9))
	row0.add_child(badge)
	var tag := Ui.label(Tr.t("menu.tagline"), 17, Color(0.8, 0.87, 0.95), side, false)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row0.add_child(tag)
	v.add_child(_gap(6))

	# play: goes on where the player stopped
	var b1 := Ui.fill_button(Tr.t("menu.play"), Vector2(HOME_W, 96), Color(0.16, 0.62, 0.38))
	b1.add_theme_font_size_override("font_size", Ui.hs(32))
	b1.pressed.connect(func(): _snd(); _show_world())
	v.add_child(b1)
	var next := mini(Save.finished_stages() + 1, Lv.LEVEL_COUNT)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b1.get_theme_stylebox(st).content_margin_bottom = 28
	var sub := Ui.label(Tr.t("menu.next", [next, Tr.t("stage.%d.name" % next)]), _size(16), Color(0.9, 1.0, 0.93), HORIZONTAL_ALIGNMENT_CENTER, false)
	sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	sub.offset_top = -40
	sub.offset_bottom = -10
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b1.add_child(sub)
	b1.add_child(W.Painter.new(func(ci: Control):
		var c := Vector2(ci.size.x - 54.0 if ar else 54.0, ci.size.y * 0.5 - 2.0)
		ci.draw_circle(c, 27.0, Color(1, 1, 1, 0.18), true, -1.0, true)
		Icons.draw(ci, "play", c + Vector2(2, 0), 14.0, Color.WHITE)))

	var dl: int = Save.daily_level()
	var won: int = Save.daily_coins(Lv.daily_key())
	var most: int = Sk.daily_max(dl, Lv.daily_duration(dl), int(Lv.daily_targets(dl)[2]), Save.skill_levels())
	var bd := _mode_button("flag", Tr.t("menu.daily"), Tr.t("daily.won", [won, most]) if won > 0 else Tr.t("daily.upto", [most]), Color(1.0, 0.62, 0.25), true)
	bd.pressed.connect(func():
		_snd()
		play_stage.emit(-1))
	v.add_child(bd)
	var open := Save.endless_unlocked()
	var be := _mode_button("house" if open else "lock", Tr.t("menu.endless2"), Tr.t("menu.best", [Save.best_endless()]) if open else Tr.t("menu.endless_short", [Save.finished_stages(), Lv.LEVEL_COUNT]), Color(0.42, 0.72, 1.0), open)
	be.pressed.connect(func():
		_snd()
		if Save.endless_unlocked():
			play_stage.emit(0)
		else:
			_show_notice(Tr.t("menu.endless2"), Tr.t("menu.endless_need", [Save.finished_stages(), Lv.LEVEL_COUNT])))      # a tap explains what is missing
	v.add_child(be)
	v.add_child(_gap(6))

	var row2 := GridContainer.new()
	row2.columns = 2
	row2.add_theme_constant_override("h_separation", 12)
	row2.add_theme_constant_override("v_separation", 10)
	v.add_child(row2)
	for it in [["star", "menu.skills", _show_skills], ["album", "menu.album", _show_album], ["help", "menu.howto", _show_help], ["gear", "menu.settings", _show_settings], ["cloud", "backup.menu", _open_backup], ["cross", "menu.quit", _ask_quit]]:
		var act: Callable = it[2]
		var sb := _small_button(it[0], Tr.t(it[1]))
		sb.pressed.connect(func(): _snd(); act.call())
		row2.add_child(sb)

	# stars and coins in the free corner
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 10)
	chips.layout_direction = Control.LAYOUT_DIRECTION_LTR
	chips.add_child(_chip("star", "%d / %d" % [Save.total_stars(), Lv.LEVEL_COUNT * 3], Color(1.0, 0.82, 0.25), Color(0, 0, 0, 0)))
	chips.add_child(_chip("coin", str(Save.coins()), Color.WHITE, Color(0.85, 0.62, 0.1)))
	chips.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if ar else Control.PRESET_TOP_RIGHT)
	chips.offset_top = 20
	if ar:
		chips.offset_left = 24
	else:
		chips.offset_left = -24
		chips.offset_right = -24
		chips.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hold.add_child(chips)


const HOME_W := 470.0


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


## A full-screen layer that Arabic does not mirror.
func _ltr_layer() -> Control:
	var holder := Control.new()
	holder.layout_direction = Control.LAYOUT_DIRECTION_LTR
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(holder)
	return holder


## Daily challenge / endless city: picture, name and one line about it.
func _mode_button(icon: String, text: String, line: String, col: Color, open: bool) -> Button:
	var ar := Tr.is_ar()
	var b := Ui.button(text, Vector2(HOME_W, 74), col)
	b.layout_direction = Control.LAYOUT_DIRECTION_LTR          # (a right-to-left button would swap the sides once more)
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT if ar else HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", _size(19))
	b.add_theme_font_override("font", Ui.bold())
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var bx: StyleBoxFlat = b.get_theme_stylebox(st)
		bx.set_corner_radius_all(14)
		if ar:
			bx.content_margin_right = 70
		else:
			bx.content_margin_left = 70
		if line != "":
			bx.content_margin_bottom = 32
	if line != "":
		var l := Ui.label(line, _size(14), col.lightened(0.45), Tr.start_align(), false)
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -37
		l.offset_bottom = -9
		l.offset_left = 8 if ar else 70
		l.offset_right = -70 if ar else -8
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	if not open:
		b.modulate = Color(1, 1, 1, 0.72)
	b.add_child(W.Painter.new(func(ci: Control):
		var c := Vector2(ci.size.x - 37.0 if ar else 37.0, ci.size.y * 0.5 - 2.0)
		ci.draw_circle(c, 23.0, Color(col, 0.25))
		Icons.draw(ci, icon, c, 13.0, Color.WHITE)))
	return b


func _small_button(icon: String, text: String) -> Button:
	var ar := Tr.is_ar()
	var b := Ui.button(text, Vector2((HOME_W - 12.0) / 2.0, 50))
	Ui.fit(b, b.custom_minimum_size.x - 54.0, _size(16))
	for st in [["normal", Color(0.24, 0.295, 0.375)], ["hover", Color(0.31, 0.38, 0.48)], ["pressed", Color(0.2, 0.25, 0.32)], ["hover_pressed", Color(0.2, 0.25, 0.32)]]:
		var bx := Ui.box(st[1], 12)
		if ar:
			bx.content_margin_right = 42
			bx.content_margin_left = 6
		else:
			bx.content_margin_left = 42
			bx.content_margin_right = 6
		b.add_theme_stylebox_override(st[0], bx)
	b.add_child(W.Painter.new(func(ci: Control):
		Icons.draw(ci, icon, Vector2(ci.size.x - 25.0 if ar else 25.0, ci.size.y * 0.5), 11.0, Ui.C_DIM)))
	return b


func _open_backup() -> void:
	var bv := BackupView.open(self)
	bv.restored.connect(_show_home)           # refresh the star count behind the dialog


## Stars, coins and (on the stage screens) the upgrade-tree button in the top right corner, the same spot in both languages.
func _corner(with_tree: bool) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.layout_direction = Control.LAYOUT_DIRECTION_LTR
	box.add_child(_chip("star", "%d / %d" % [Save.total_stars(), Lv.LEVEL_COUNT * 3], Color(1.0, 0.82, 0.25), Color(0, 0, 0, 0)))
	box.add_child(_chip("coin", str(Save.coins()), Color.WHITE, Color(0.85, 0.62, 0.1)))
	if with_tree:
		var sb := _menu_button("star", Tr.t("menu.skills"), Vector2(270, 56), Color(1.0, 0.8, 0.28), 20)
		sb.pressed.connect(func(): _snd(); _show_skills())
		box.add_child(sb)
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.offset_left = -24.0
	box.offset_right = -24.0
	box.offset_top = 16.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ltr_layer().add_child(box)


func _chip(icon: String, text: String, ink: Color, back: Color) -> Control:
	var chip := PanelContainer.new()
	chip.custom_minimum_size = Vector2(0, 56)
	var st := Ui.box(Color(0.1, 0.13, 0.19, 0.94), 28, Color(1.0, 0.8, 0.28, 0.55), 2)
	st.content_margin_left = 14
	st.content_margin_right = 18
	chip.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 9)
	h.layout_direction = Control.LAYOUT_DIRECTION_LTR
	chip.add_child(h)
	var ic := W.IconView.new(icon, 30, ink, back)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var cl := Ui.label(text, 24, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER, false)
	cl.text_direction = Control.TEXT_DIRECTION_LTR
	cl.add_theme_font_override("font", Ui.bold(false))
	cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(cl)
	return chip


## Heading and back button of the stage screens: the back button always sits in the top left corner, away from the cards.
func _head(text: String, back: Callable) -> void:
	var hold := _ltr_layer()
	var b := _menu_button("back", Tr.t("menu.back"), Vector2(170, 56), Color(0, 0, 0, 0), 20)
	b.position = Vector2(24, 16)
	b.pressed.connect(func(): _snd(); back.call())
	hold.add_child(b)
	var t := Ui.title(text, 40, Ui.C_ACCENT, Tr.is_ar(), false)
	t.position = Vector2(0, 84)
	t.size = Vector2(1280, 60)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hold.add_child(t)


func _show_skills() -> void:
	_skills_from = screen
	screen = "skills"
	_clear_content()
	var sv := SkillTreeView.new()
	sv.closed.connect(_close_skills)
	content.add_child(sv)


func _close_skills() -> void:
	if _skills_from == "home":
		_show_home()
	elif _skills_from == "levels":
		_show_levels(_region)
	else:
		_show_world()


func _show_world() -> void:
	screen = "world"
	_clear_content()
	_head(Tr.t("menu.world"), _show_home)
	_corner(true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_top = 168
	row.offset_bottom = -82
	content.add_child(row)
	for r in Lv.REGION_COUNT:
		row.add_child(_region_card(r))


const THEME_COL := {
	"meadow": Color(0.42, 0.78, 0.4), "autumn": Color(0.95, 0.62, 0.28), "oldtown": Color(0.6, 0.68, 0.95),
	"desert": Color(0.98, 0.8, 0.42), "snow": Color(0.62, 0.86, 1.0),
}


## A card: dark, with a coloured edge when the finger or mouse is on it.
func _card(size: Vector2, col: Color, open: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not open
	var base := Ui.box(Color(0.165, 0.205, 0.265, 0.96), 18, Color(col, 0.35), 2)
	base.shadow_size = 10
	base.shadow_color = Color(0, 0, 0, 0.35)
	base.shadow_offset = Vector2(0, 4)
	var hov: StyleBoxFlat = base.duplicate()
	hov.bg_color = Color(0.22, 0.275, 0.355, 0.98)
	hov.border_color = col
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("disabled", Ui.box(Color(0.13, 0.162, 0.21, 0.94), 18, Color(1, 1, 1, 0.07), 2))
	return Ui.springy(b)


func _card_box(b: Button, sep: int) -> VBoxContainer:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	b.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", sep)
	m.add_child(v)
	return v


## Font size for the cards: follows the text-size setting as far as there is room.
static func _size(px: int) -> int:
	return int(round(float(px) * minf(Ui.text_scale(), 1.25) * (0.95 if Tr.is_ar() else 1.0)))


func _text(text: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER, wrap: bool = false) -> Label:
	var l := Ui.label(text, _size(size), col, align, false)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _region_card(r: int) -> Control:
	var reg: Dictionary = Lv.REGIONS[r]
	var unlocked: bool = Save.unlocked(r * Lv.PER_REGION + 1)
	var theme_key: String = reg["theme"]
	var col: Color = THEME_COL[theme_key]
	var b := _card(Vector2(236, 450), col, unlocked)
	var v := _card_box(b, 6)
	var art := Thumb.new("region%d_%s" % [r, "ar" if Tr.is_ar() else "en"], REGION_PIC, not unlocked)
	v.add_child(art)
	if not unlocked:
		art.add_child(W.Painter.new(_paint_lock))
	var nm := _text(Tr.t("region.%d.name" % r), 25, Ui.C_TEXT if unlocked else LOCKED_INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	nm.add_theme_font_override("font", Ui.bold())
	v.add_child(nm)
	var ds := _text(Tr.t("region.%d.desc" % r), 17, Ui.C_DIM if unlocked else LOCKED_INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(ds)
	if unlocked:
		var have: int = Save.region_stars(r)
		var most: int = Lv.PER_REGION * 3
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.layout_direction = Control.LAYOUT_DIRECTION_LTR
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(W.IconView.new("star", 26, Color(1.0, 0.82, 0.25)))
		var n := _text("%d / %d" % [have, most], 21, Color.WHITE)
		n.text_direction = Control.TEXT_DIRECTION_LTR
		line.add_child(n)
		v.add_child(line)
		var bar := W.Painter.new(func(ci: Control):
			Icons.rr(ci, Rect2(Vector2.ZERO, ci.size), Color(0, 0, 0, 0.35), 5)
			if have > 0:
				Icons.rr(ci, Rect2(ci.size.x * (1.0 - float(have) / most) if Tr.is_ar() else 0.0, 0, ci.size.x * float(have) / most, ci.size.y), col, 5))
		bar.custom_minimum_size = Vector2(0, 10)
		v.add_child(bar)
	else:
		v.add_child(_text(Tr.t("menu.region_locked"), 16, LOCKED_INK, HORIZONTAL_ALIGNMENT_CENTER, true))
	b.pressed.connect(func(): _snd(); _show_levels(r))
	return b


const LOCKED_INK := Color(0.58, 0.64, 0.74)


func _paint_lock(ci: Control) -> void:
	var c := ci.size * 0.5
	ci.draw_circle(c, 30.0, Color(0.08, 0.1, 0.15, 0.8))
	Icons.draw(ci, "lock", c, 16.0, Color(0.85, 0.9, 1.0))


func _show_levels(r: int) -> void:
	screen = "levels"
	_region = r
	_clear_content()
	_head(Tr.t("region.%d.name" % r), _show_world)
	_corner(true)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	grid.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	var mid := HBoxContainer.new()             # centres the cards (a mirrored grid cannot be placed by its own position)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.position = Vector2(0, 156)
	mid.size = Vector2(1280, CARD.y * 2.0 + 18.0)
	mid.add_child(grid)
	_ltr_layer().add_child(mid)
	for k in Lv.PER_REGION:
		grid.add_child(_stage_card(D.stage_by_id(r * Lv.PER_REGION + k + 1)))


const CARD := Vector2(392, 260)
const STAGE_PIC := Vector2(372, 146)
const REGION_PIC := Vector2(216, 158)


## One stage: its real map, number, name, stars and goal, the garages it has and what is special about it.
func _stage_card(s: Dictionary) -> Control:
	var id: int = s["id"]
	var unlocked: bool = Save.unlocked(id)
	var got: int = Save.stars(id)
	var ar := Tr.is_ar()
	var accent: Color = THEME_COL[str(s["theme"])]
	var b := _card(CARD, accent, unlocked)
	var v := _card_box(b, 4)
	var map := Thumb.new("stage%d" % id, STAGE_PIC, not unlocked)
	v.add_child(map)
	# icons of what is special, in the corner opposite to the number
	var marks: Array = []
	match str(s["weather"]):
		"rain", "storm":
			marks.append(["rain", Color(0.75, 0.88, 1.0)])
		"fog":
			marks.append(["fog", Color(0.9, 0.94, 1.0)])
		"night", "nightfog":
			marks.append(["moon", Color(0.85, 0.88, 1.0)])
		"snow", "sand":
			marks.append(["cloud", Color.WHITE])
	if s["oneways"].size() > 0 or s["tools"].has("oneway") and id == 13:
		marks.append(["oneway", Color.WHITE])
	if float(s["vip"]) > 0.0:
		marks.append(["vip", Color.WHITE])
	if float(s["combo"]) > 0.0:
		marks.append(["combo", Color.WHITE])
	if bool(s["power_cut"]):
		marks.append(["bolt", Color.WHITE])
	if bool(s["festival"]):
		marks.append(["party", Color.WHITE])
	if not unlocked:
		map.add_child(W.Painter.new(_paint_lock))
	map.add_child(W.Painter.new(func(ci: Control):
		var x: float = ci.size.x - 27.0 if ar else 27.0
		ci.draw_circle(Vector2(x, 27), 22.0, Color(0.07, 0.09, 0.14, 0.85))
		ci.draw_arc(Vector2(x, 27), 20.5, 0, TAU, 40, accent if unlocked else LOCKED_INK, 2.5, true)
		var f := Ui.bold(false)
		var tw: float = f.get_string_size(str(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		ci.draw_string(f, Vector2(x - tw * 0.5, 35), str(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color.WHITE if unlocked else LOCKED_INK)
		if not marks.is_empty():
			var w := marks.size() * 26.0 + 8.0
			var x0: float = 8.0 if ar else ci.size.x - w - 8.0
			Icons.rr(ci, Rect2(x0, 8, w, 28), Color(0.07, 0.09, 0.14, 0.75), 14)
			for k in marks.size():
				Icons.draw(ci, marks[k][0], Vector2(x0 + 17.0 + k * 26.0, 22), 9.0, marks[k][1])))
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.layout_direction = Control.LAYOUT_DIRECTION_RTL if ar else Control.LAYOUT_DIRECTION_LTR
	v.add_child(top)
	var nm := _text(Tr.t("stage.%d.name" % id), 24, Ui.C_TEXT if unlocked else LOCKED_INK, Tr.start_align())
	nm.add_theme_font_override("font", Ui.bold())
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	top.add_child(nm)
	if unlocked:
		var sr := Ui.StarRow.new(got, 12.0)
		sr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(sr)
	var low := HBoxContainer.new()
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	low.layout_direction = top.layout_direction
	low.add_theme_constant_override("separation", 5)
	v.add_child(low)
	var info := _text(Tr.t("card.goal", [int(s["goal"])]) if unlocked else Tr.t("menu.locked", [id - 1]), 17, Ui.C_DIM if unlocked else LOCKED_INK, Tr.start_align())
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.clip_text = true
	low.add_child(info)
	if unlocked:                                   # the two challenges: done ones light up
		var mask: int = Save.challenges(id)
		for k in Ch.of(id).size():
			var on: bool = mask & (1 << k) != 0
			var cv := W.IconView.new("check" if on else Ch.icon(Ch.of(id)[k]), 24, Color.WHITE if on else Color(1, 1, 1, 0.5), Color(0.9, 0.58, 0.15) if on else Color(0.28, 0.33, 0.42))
			cv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			low.add_child(cv)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(8, 0)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		low.add_child(gap)
	for ti in s["types"]:
		var ink := Color(0.1, 0.12, 0.18) if ti == D.T_WASH else (Color(0.9, 0.12, 0.12) if ti == D.T_ER else Color.WHITE)
		var iv := W.IconView.new("t%d" % ti, 24, ink if unlocked else LOCKED_INK, D.TYPES[ti]["color"] if unlocked else Color(0.25, 0.3, 0.38))
		iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		low.add_child(iv)
	b.pressed.connect(func(): _snd(); play_stage.emit(id))
	return b


func _show_album() -> void:
	screen = "album"
	_clear_content()
	var av := AlbumView.new()
	av.closed.connect(_show_home)
	content.add_child(av)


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
