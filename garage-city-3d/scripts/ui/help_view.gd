extends PanelContainer
## Illustrated, animated "How to play" pager. Used from the main menu and from the pause screen.
## The pages come from lessons.gd; a page about something the player has not reached yet stays locked.

const Ui = preload("res://scripts/ui/ui.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const W = preload("res://scripts/ui/widgets.gd")
const Lessons = preload("res://scripts/core/lessons.gd")
const HelpArt = preload("res://scripts/ui/help_art.gd")

signal closed

const ART_W := 540.0
const ART_H := 260.0
const SCALE := 1.04

var page := 0
var art
var lbl_title: Label
var lbl_body: Label
var btn_prev: Button
var btn_next: Button
var btn_close: Button
var chips: Array = []


func _ready() -> void:
	theme = Ui.theme()
	custom_minimum_size = Vector2(780, 0)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 18)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(W.IconView.new("help", 34, Ui.C_ACCENT))
	lbl_title = Ui.label("", 30, Ui.C_ACCENT)
	lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(lbl_title)
	# always visible, so the guide can be closed from any page
	btn_close = Ui.button("✕  " + Tr.t("set.close"), Vector2(150, 46), Color(0.9, 0.35, 0.3))
	btn_close.pressed.connect(func():
		Snd.sfx("click")
		closed.emit())
	head.add_child(btn_close)
	v.add_child(head)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(ART_W * SCALE, ART_H * SCALE)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.clip_contents = true
	v.add_child(holder)
	art = HelpArt.new()
	art.scale = Vector2(SCALE, SCALE)
	holder.add_child(art)
	lbl_body = Ui.label("", 17, Ui.C_TEXT)
	lbl_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_body.custom_minimum_size = Vector2(720, 0)
	# the text scrolls if a long page (or a large font) needs more room, so the buttons never leave the screen
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(740, 168)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(lbl_body)
	v.add_child(sc)
	# all pages at a glance: tap one to open it
	var grid := GridContainer.new()
	grid.columns = int(ceil(Lessons.PAGES.size() / 2.0))
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.layout_direction = Control.LAYOUT_DIRECTION_RTL if Tr.is_ar() else Control.LAYOUT_DIRECTION_LTR
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	for i in Lessons.PAGES.size():
		var open: bool = Lessons.open(Lessons.PAGES[i][0])
		var c := W.RoundBtn.new(Lessons.PAGES[i][2] if open else "lock", 51, 36, Color.WHITE if open else Color(1, 1, 1, 0.35))
		c.toggle_mode = true
		c.pressed.connect(func():
			Snd.sfx("click")
			page = i
			_show())
		grid.add_child(c)
		chips.append(c)
	v.add_child(grid)
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 14)
	btn_prev = Ui.button(Tr.t("help.prev"), Vector2(150, 48))
	btn_prev.pressed.connect(func(): _go(-1))
	nav.add_child(btn_prev)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(170, 48)
	nav.add_child(gap)
	btn_next = Ui.button(Tr.t("help.next"), Vector2(150, 48), Ui.C_GOOD)
	btn_next.pressed.connect(func(): _go(1))
	nav.add_child(btn_next)
	v.add_child(nav)
	_show()


func _go(dir: int) -> void:
	Snd.sfx("click")
	var np := page + dir
	if np >= Lessons.PAGES.size():
		closed.emit()
		return
	if np < 0:
		return
	page = np
	_show()


func _show() -> void:
	var p: Array = Lessons.PAGES[page]
	var open: bool = Lessons.open(p[0])
	lbl_title.text = Tr.t("help.%s.t" % p[0]) if open else Tr.t("help.locked.t")
	lbl_body.text = Tr.t("help.%s.b" % p[0]) if open else Tr.t("help.locked.b", [p[1]])
	art.page = p[0] if open else "locked"
	art.t = 0.0
	btn_prev.disabled = page == 0
	btn_prev.modulate.a = 0.4 if page == 0 else 1.0
	btn_next.text = Tr.t("help.done") if page == Lessons.PAGES.size() - 1 else Tr.t("help.next")
	for i in chips.size():
		chips[i].set_pressed_no_signal(i == page)
