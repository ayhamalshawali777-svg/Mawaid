extends Control
## Optional "Back up progress" dialog (menu and settings). No account and no server: the progress becomes a short
## code the player can copy, e-mail to themselves, and paste again on another device. See systems/backup.gd.

const Ui = preload("res://scripts/ui/ui.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Save = preload("res://scripts/systems/save.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const Backup = preload("res://scripts/systems/backup.gd")

signal closed
signal restored

var _email: LineEdit
var _paste: LineEdit
var _status: Label
var _code_lbl: Label


## Opens the dialog on top of `host` (any Control). Returns it so the caller can listen to `restored`.
static func open(host: Control) -> Control:
	var v: Control = load("res://scripts/ui/backup_view.gd").new()
	host.add_child(v)
	return v


func _ready() -> void:
	theme = Ui.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.1, 0.17, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.panel_box(18, 0.98, 22))
	cc.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 6)
	panel.add_child(m)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	m.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)

	v.add_child(_text(Tr.t("backup.title"), 30, Ui.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(_wrap(Tr.t("backup.explain"), 16, Ui.C_DIM))

	# ---- save: the code, copy, e-mail
	_code_lbl = _text(Backup.current_code(), 30, Color(1.0, 0.9, 0.45), HORIZONTAL_ALIGNMENT_CENTER)
	_code_lbl.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_code_lbl.text_direction = Control.TEXT_DIRECTION_LTR
	_code_lbl.language = "en"
	v.add_child(_code_lbl)
	var row := _hbox()
	var copy := Ui.button(Tr.t("backup.copy"), Vector2(230, 50), Ui.C_GOOD)
	copy.pressed.connect(_on_copy)
	row.add_child(copy)
	v.add_child(row)
	v.add_child(_text(Tr.t("backup.email_label"), 16, Ui.C_DIM))
	var erow := _hbox()
	_email = _field("name@example.com", String(Save.get_setting("backup_email")), 360)
	erow.add_child(_email)
	var send := Ui.button(Tr.t("backup.send"), Vector2(230, 50), Ui.C_GOOD)
	send.pressed.connect(_on_email)
	erow.add_child(send)
	v.add_child(erow)

	# ---- restore
	v.add_child(HSeparator.new())
	v.add_child(_text(Tr.t("backup.restore_title"), 18, Ui.C_TEXT))
	var rrow := _hbox()
	_paste = _field(Tr.t("backup.paste_hint"), "", 360)
	rrow.add_child(_paste)
	var pb := Ui.button(Tr.t("backup.paste"), Vector2(120, 50))
	pb.pressed.connect(_on_paste)
	rrow.add_child(pb)
	var rb := Ui.button(Tr.t("backup.restore"), Vector2(150, 50), Ui.C_GOOD)
	rb.pressed.connect(_on_restore)
	rrow.add_child(rb)
	v.add_child(rrow)

	_status = _wrap("", 16, Ui.C_GOOD)
	v.add_child(_status)
	var close := Ui.button(Tr.t("set.close"), Vector2(200, 50), Ui.C_GOOD)
	close.pressed.connect(func(): Snd.sfx("click"); closed.emit(); queue_free())
	var crow := _hbox()
	crow.add_child(close)
	outer.add_child(crow)
	custom_minimum_size = Vector2(0, 0)
	panel.custom_minimum_size = Vector2(800, 0)
	scroll.custom_minimum_size = Vector2(0, minf(v.get_combined_minimum_size().y, 600.0))


func on_back() -> bool:
	closed.emit()
	queue_free()
	return true


func _on_copy() -> void:
	Snd.sfx("click")
	DisplayServer.clipboard_set(_code_lbl.text)
	_say(Tr.t("backup.copied"), Ui.C_GOOD)


func _on_email() -> void:
	Snd.sfx("click")
	var mail := _email.text.strip_edges()
	if not Save.is_valid_email(mail):
		_say(Tr.t("backup.bad_email"), Ui.C_BAD)
		return
	Save.set_setting("backup_email", mail)          # remembered on this device only, to pre-fill next time
	var ok := Backup.email_draft(mail, Tr.t("backup.mail_subject"), Tr.t("backup.mail_body") % _code_lbl.text)
	if ok:
		_say(Tr.t("backup.mail_opened"), Ui.C_GOOD)
	else:
		DisplayServer.clipboard_set(_code_lbl.text)
		_say(Tr.t("backup.no_mail_app"), Ui.C_DIM)


func _on_paste() -> void:
	Snd.sfx("click")
	_paste.text = DisplayServer.clipboard_get().substr(0, 400)


func _on_restore() -> void:
	Snd.sfx("click")
	var r := Backup.restore(_paste.text)
	if not r["ok"]:
		_say(Tr.t(String(r["error"])), Ui.C_BAD)
		return
	var n := int(r["gained_stars"])
	_say(Tr.t("backup.restored") % n if n > 0 else Tr.t("backup.nothing_new"), Ui.C_GOOD)
	_code_lbl.text = Backup.current_code()
	restored.emit()


func _say(text: String, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)


# ---- small builders ----
func _text(t: String, size: int, color: Color, align: int = -1) -> Label:
	return Ui.label(t, size, color, align)


func _wrap(t: String, size: int, color: Color) -> Label:
	var l := Ui.label(t, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(760, 0)
	return l


func _hbox() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	h.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	return h


func _field(hint: String, value: String, width: int) -> LineEdit:
	var f := LineEdit.new()
	f.placeholder_text = hint
	f.text = value
	f.max_length = 400
	f.custom_minimum_size = Vector2(width, 50)
	f.layout_direction = Control.LAYOUT_DIRECTION_LTR      # addresses and codes are always written left to right
	f.add_theme_font_size_override("font_size", Ui.ts(20))
	return f
