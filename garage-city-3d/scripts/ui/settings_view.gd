extends PanelContainer
## Settings panel (language, picture, sounds, text size). Used by the menu and the pause screen.

const Ui = preload("res://scripts/ui/ui.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Save = preload("res://scripts/systems/save.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const W = preload("res://scripts/ui/widgets.gd")
const BackupView = preload("res://scripts/ui/backup_view.gd")

signal closed
signal language_changed

var _reset_armed := false


func _ready() -> void:
	theme = Ui.theme()
	custom_minimum_size = Vector2(940, 0)
	_build()


func _build() -> void:
	for ch in get_children():
		ch.queue_free()
	_reset_armed = false
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var scroll := ScrollContainer.new()      # rows scroll if too tall (big font / Arabic); buttons stay fixed
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var pad := MarginContainer.new()         # keeps the rows clear of the scroll bar
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 22)
	pad.add_theme_constant_override("margin_left", 6)
	pad.add_child(v)
	scroll.add_child(pad)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	outer.add_child(scroll)
	m.add_child(outer)
	v.add_child(Ui.label(Tr.t("set.title"), 34, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))

	# language
	var row := _row(v, Tr.t("set.language"), "flag")
	var cur: String = Save.get_setting("lang")
	var b_en := _choice("English", cur == "en", Callable(self, "_set_lang").bind("en"))
	var b_ar := _choice("العربية", cur == "ar", Callable(self, "_set_lang").bind("ar"))
	b_ar.add_theme_font_override("font", Tr.font_ar())
	row.add_child(b_en)
	row.add_child(b_ar)

	# picture quality
	var qrow := _row(v, Tr.t("set.quality"), "gear")
	var q: int = int(Save.get_setting("quality"))
	for i in 3:
		qrow.add_child(_choice(Tr.t("set.quality.%d" % i), q == i, Callable(self, "_set_quality").bind(i)))

	# sound effects
	_toggle_with_slider(v, Tr.t("set.sfx"), "speaker", "sfx_on", "sfx_vol", true)
	# music
	_toggle_with_slider(v, Tr.t("set.music"), "note", "music_on", "music_vol", false)
	_toggle_with_slider(v, Tr.t("set.city"), "garage", "city_on", "city_vol", false)
	# tune
	var trow := _row(v, Tr.t("set.tune"), "note")
	var track: int = int(Save.get_setting("music_track"))
	for i in 3:
		trow.add_child(_choice(Tr.t("set.tune.%d" % i), track == i, Callable(self, "_set_track").bind(i)))

	# text size
	var srow := _row(v, Tr.t("set.textsize"), "zoom_in")
	var tsz: int = int(Save.get_setting("text_size"))
	for i in 3:
		srow.add_child(_choice(Tr.t("set.text.%d" % i), tsz == i, Callable(self, "_set_text_size").bind(i)))

	# switches (two per line to keep the panel short)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	grid.layout_direction = _dir()
	v.add_child(grid)
	_pair(grid, Tr.t("set.full"), "fullscreen")
	_pair(grid, Tr.t("set.symbols"), "symbols")
	_pair(grid, Tr.t("set.fps"), "show_fps")
	_pair(grid, Tr.t("set.rays"), "rays")
	_pair(grid, Tr.t("set.blur"), "motion_blur")

	var brow := _row(v, Tr.t("backup.title"), "cloud")
	var bb := Ui.button(Tr.t("backup.menu"), Vector2(260, 48))
	bb.pressed.connect(func(): Snd.sfx("click"); BackupView.open(self))
	brow.add_child(bb)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 14)
	var reset := Ui.button(Tr.t("set.reset"), Vector2(220, 48))
	reset.pressed.connect(_on_reset.bind(reset))
	bottom.add_child(reset)
	var close := Ui.button(Tr.t("set.close"), Vector2(180, 48), Ui.C_GOOD)
	close.pressed.connect(func(): Snd.sfx("click"); closed.emit())
	bottom.add_child(close)
	outer.add_child(bottom)
	scroll.custom_minimum_size = Vector2(0, minf(v.get_combined_minimum_size().y, 560.0))


func _dir() -> int:
	return Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR


func _row(parent: Control, title: String, icon: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.layout_direction = _dir()
	h.add_theme_constant_override("separation", 10)
	var iv := W.IconView.new(icon, 34, Ui.C_ACCENT, Color(1.0, 0.8, 0.3, 0.13))
	iv.pad = 0.6
	iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(iv)
	var l := Ui.label(title, 20, Ui.C_TEXT)
	l.custom_minimum_size = Vector2(260, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	parent.add_child(h)
	return h


func _pair(grid: GridContainer, title: String, key: String) -> void:
	var l := Ui.label(title, 17, Ui.C_TEXT)
	l.custom_minimum_size = Vector2(290, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grid.add_child(l)
	var b := _onoff(key)
	b.custom_minimum_size = Vector2(100, 46)
	grid.add_child(b)


func _choice(text: String, selected: bool, cb: Callable) -> Button:
	var b := Ui.button(text, Vector2(160, 48), Ui.C_ACCENT if selected else Color(0, 0, 0, 0))
	b.toggle_mode = true
	b.set_pressed_no_signal(selected)
	b.pressed.connect(cb)
	return b


func _onoff(key: String) -> Button:
	var b := W.Switch.new(bool(Save.get_setting(key)))
	b.pressed.connect(func():
		Save.set_setting(key, not bool(Save.get_setting(key)))
		if key == "fullscreen":
			apply_window()
		elif key in ["rays", "motion_blur"]:
			for t in get_tree().get_nodes_in_group("town3d"):
				t.env.quality()
		Snd.apply()
		Snd.sfx("click"))
	return b


func _toggle_with_slider(parent: Control, title: String, icon: String, on_key: String, vol_key: String, is_sfx: bool) -> void:
	var row := _row(parent, title, icon)
	row.add_child(_onoff(on_key))
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = float(Save.get_setting(vol_key))
	sl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	sl.custom_minimum_size = Vector2(380, 40)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(func(val: float):
		Save.set_setting(vol_key, val)
		Snd.apply())
	if is_sfx:
		sl.drag_ended.connect(func(_c: bool): Snd.sfx("ding"))
	elif vol_key == "city_vol":
		sl.drag_ended.connect(func(_c: bool): Snd.city_preview())
	row.add_child(sl)


func _set_lang(code: String) -> void:
	Save.set_setting("lang", code)
	Ui.refresh_font()
	Snd.sfx("click")
	language_changed.emit()
	_build()


## Full screen or a window. Only in the finished game: the tests bring their own window.
static func apply_window() -> void:
	if not OS.has_feature("template"):
		return
	var full: bool = bool(Save.get_setting("fullscreen"))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)
	if not full:
		var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var size := Vector2i(Vector2(area.size) * 0.8)
		size.x = mini(size.x, size.y * 16 / 9)
		size.y = size.x * 9 / 16
		DisplayServer.window_set_size(size)
		DisplayServer.window_set_position(area.position + (area.size - size) / 2)


func _set_quality(i: int) -> void:
	Save.set_setting("quality", i)
	Save.set_setting("auto_quality", false)
	Snd.sfx("click")
	for t in get_tree().get_nodes_in_group("town3d"):
		t.set_quality()
	_build()


func _set_text_size(i: int) -> void:
	Save.set_setting("text_size", i)
	Ui.refresh_font()
	Snd.sfx("click")
	language_changed.emit()
	_build()


func _set_track(i: int) -> void:
	Save.set_setting("music_track", i)
	Save.set_setting("music_on", true)
	Snd.apply()
	_build()


func _on_reset(btn: Button) -> void:
	if _reset_armed:
		Save.reset_progress()
		Snd.sfx("click")
		btn.text = Tr.t("set.reset_done")
		_reset_armed = false
		return
	_reset_armed = true
	btn.text = Tr.t("set.reset_sure")
