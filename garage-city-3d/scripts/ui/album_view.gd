extends Control
## The album: stickers for what the player has reached, a postcard of every finished town, and the paints some stickers bring.
## Looks like an open book. Everything is drawn once when it changes, not every frame.

const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const W = preload("res://scripts/ui/widgets.gd")
const Ach = preload("res://scripts/core/achievements.gd")
const Lv = preload("res://scripts/core/levels.gd")
const Sticker = preload("res://scripts/ui/sticker.gd")
const D = preload("res://scripts/core/data.gd")
const S = preload("res://scripts/game/sprites.gd")
const Town = preload("res://scripts/game/town_art.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Pics = preload("res://scripts/game/pics.gd")

signal closed

const PAPER := Color(0.96, 0.925, 0.84)
const INK := Color(0.27, 0.2, 0.15)
const FAINT := Color(0.5, 0.42, 0.34)
const BOOK := Rect2(40, 84, 1200, 616)
const TABS := [["stickers", "star"], ["cards", "house"], ["paints", "car"]]

var tab := "stickers"
var chosen := ""
var body: Control
var tab_btns := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Ui.theme()
	S.ensure()
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	Save.claim_stickers()                       # (from an older version: what was reached long ago is stuck in now)
	var bg := W.Painter.new(_paint_book)
	add_child(bg)
	var back := Ui.button("✕  " + Tr.t("set.close"), Vector2(150, 50), Color(0.9, 0.35, 0.3))
	back.position = Vector2(40, 20)
	back.pressed.connect(func():
		Snd.sfx("click")
		closed.emit())
	add_child(back)
	for k in TABS.size():
		var t: Array = TABS[k]
		var b := Ui.button(Tr.t("al." + t[0]), Vector2(250, 58), Color(1.0, 0.8, 0.35))
		b.toggle_mode = true
		b.pressed.connect(func():
			Snd.sfx("click")
			_open(t[0]))
		b.position = Vector2(BOOK.end.x - 20.0 - 258.0 * (k + 1 if Tr.is_ar() else 3 - k), 22)
		add_child(b)
		tab_btns[t[0]] = b
	body = Control.new()
	body.position = BOOK.position
	body.size = BOOK.size
	add_child(body)
	_open("stickers")


func _paint_book(ci: Control) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Color(0.05, 0.07, 0.11, 0.55))
	Icons.rr(ci, BOOK.grow(12.0), Color(0.36, 0.17, 0.11), 20)
	Icons.rr(ci, BOOK.grow(8.0), Color(0.55, 0.27, 0.17), 17)
	for k in 3:
		Icons.rr(ci, Rect2(BOOK.position + Vector2(-2 + k, 2 - k), BOOK.size + Vector2(4 - k * 2, 2)), PAPER.darkened(0.2 - k * 0.07), 10)
	Icons.rr(ci, BOOK, PAPER, 10)
	var mx := BOOK.get_center().x
	for k in 14:                                 # the fold in the middle
		var a := 0.13 * (1.0 - k / 14.0)
		ci.draw_rect(Rect2(mx - 2.0 - k * 2.0, BOOK.position.y, 2, BOOK.size.y), Color(0.3, 0.2, 0.1, a))
		ci.draw_rect(Rect2(mx + k * 2.0, BOOK.position.y, 2, BOOK.size.y), Color(0.3, 0.2, 0.1, a * 0.8))


func _open(t: String) -> void:
	tab = t
	for k in tab_btns:
		tab_btns[k].set_pressed_no_signal(k == t)
		tab_btns[k].modulate = Color.WHITE if k == t else Color(1, 1, 1, 0.62)
	for ch in body.get_children():
		ch.queue_free()
	match t:
		"stickers":
			_stickers()
		"cards":
			_cards()
		"paints":
			_paints()


## A tappable picture without a frame.
func _cell(rect: Rect2, paint: Callable, tap: Callable) -> Button:
	var b := Button.new()
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_child(W.Painter.new(paint))
	b.pressed.connect(tap)
	return b


func _text(rect: Rect2, text: String, size: int, col: Color, wrap := false) -> Label:
	var l := Ui.label(text, size, col, HORIZONTAL_ALIGNMENT_CENTER, false)
	l.position = rect.position
	l.size = rect.size
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = not wrap
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ------------------------------------------------------------------ stickers
func _stickers() -> void:
	var n := Ach.ORDER.size()
	var w := 143.0
	for k in n:
		var id: String = Ach.ORDER[k]
		var col := k % 8
		if Tr.is_ar():
			col = 7 - col
		var x: float = 14.0 + col * w + (16.0 if col > 3 else 0.0)
		var r := Rect2(x, 16.0 + (k / 8) * 160.0, w, 152.0)
		var on: bool = Save.sticker(id)
		var secret: bool = not on and Save.reached() < int(Ach.LIST[id][6])
		body.add_child(_cell(r, func(ci: Control) -> void:
			var c := Vector2(ci.size.x * 0.5, 62)
			if chosen == id:
				Icons.rr(ci, Rect2(4, 0, ci.size.x - 8, ci.size.y), Color(0.85, 0.62, 0.25, 0.28), 14)
			if on:
				Sticker.draw(ci, c, 52.0, id, true)
			else:                                   # the empty place in the book
				ci.draw_circle(c, 50.0, Color(0.3, 0.2, 0.1, 0.07))
				ci.draw_arc(c, 50.0, 0, TAU, 40, Color(0.45, 0.35, 0.25, 0.4), 2.0, true)
				Icons.draw(ci, "lock" if secret else Ach.LIST[id][0], c, 22.0, Color(0.4, 0.32, 0.25, 0.45))
				ci.draw_circle(c, 30.0, Color(PAPER, 0.55))
				if not secret and Ach.goal(id) > 1:       # how far
					var u: float = float(Ach.have(id, Save.album_numbers())) / float(Ach.goal(id))
					if u > 0.0:
						ci.draw_arc(c, 50.0, -PI / 2.0, -PI / 2.0 + TAU * u, 40, Color(0.35, 0.68, 0.35), 5.0, true)
			, func():
			Snd.sfx("click")
			chosen = id
			_open("stickers")))
		body.add_child(_text(Rect2(r.position + Vector2(2, 118), Vector2(w - 4, 30)), "؟" if secret and Tr.is_ar() else ("?" if secret else Tr.t("st." + id)), 15, INK if on else FAINT))
	# what the chosen one is about
	var line := Tr.t("al.hint")
	var more := "%s: %s" % [Tr.t("al.stickers"), Tr.t("al.count", [Save.stickers(), n])]
	if chosen != "":
		var info: Array = Ach.LIST[chosen]
		if not Save.sticker(chosen) and Save.reached() < int(info[6]):
			line = Tr.t("al.secret", [int(info[6])])
			more = ""
		else:
			line = "%s:  %s" % [Tr.t("st." + chosen), Tr.t("st.%s.d" % chosen)]
			more = Tr.t("al.pays", [int(info[4])])
			if int(info[3]) > 1:
				more = "%s     %s" % [Tr.t("al.count", [Ach.have(chosen, Save.album_numbers()), int(info[3])]), more]
			if info[5] != "":
				more += "     " + Tr.t("al.brings", [Tr.t("paint." + str(info[5]).left(-1))])
	var bar := W.Painter.new(func(ci: Control) -> void: Icons.rr(ci, Rect2(150, 508, 900, 92), Color(0.62, 0.42, 0.24, 0.16), 16))
	body.add_child(bar)
	body.add_child(_text(Rect2(160, 512, 880, 44), line, 21, INK))
	body.add_child(_text(Rect2(160, 554, 880, 38), more, 17, FAINT))


# ------------------------------------------------------------------ postcards
func _cards() -> void:
	var sc := ScrollContainer.new()
	sc.position = Vector2(10, 10)
	sc.size = BOOK.size - Vector2(20, 20)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var hold := Control.new()
	hold.custom_minimum_size = Vector2(1150, 12.0 + 8 * 206.0)
	hold.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(hold)
	for id in range(1, Lv.LEVEL_COUNT + 1):
		var col: int = (id - 1) % 4
		if Tr.is_ar():
			col = 3 - col
		var card := Postcard.new(id)
		card.position = Vector2(18.0 + col * 284.0 + (12.0 if col > 1 else 0.0), 12.0 + ((id - 1) / 4) * 206.0)
		card.size = Vector2(262, 186)
		card.pivot_offset = card.size * 0.5
		card.rotation = (float(hash(id * 7) % 100) / 100.0 - 0.5) * 0.09
		hold.add_child(card)


class Postcard extends Control:
	var id := 1
	var pic: Texture2D

	func _init(n: int) -> void:
		id = n
		mouse_filter = Control.MOUSE_FILTER_PASS
		if Save.stars(id) > 0:
			pic = load("res://assets/pics/stage%d.res" % id)

	func _draw() -> void:
		var f := Tr.font()
		if pic == null:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.2, 0.1, 0.06))
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 0.35, 0.25, 0.35), false, 2.0)
			Icons.draw(self, "lock", size * 0.5 - Vector2(0, 12), 18.0, Color(0.4, 0.32, 0.25, 0.5))
			draw_string(f, Vector2(0, size.y - 34), str(id), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, FAINT)
			return
		draw_rect(Rect2(Vector2(5, 7), size), Color(0, 0, 0, 0.22))
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.995, 0.97))
		draw_texture_rect(pic, Rect2(9, 9, size.x - 18, 130), false)
		# greeting across the sky
		var g := Tr.t("al.greet")
		draw_string_outline(f, Vector2(18, 34), g, HORIZONTAL_ALIGNMENT_RIGHT if Tr.is_ar() else HORIZONTAL_ALIGNMENT_LEFT, size.x - 36, 17, 6, Color(0.15, 0.1, 0.1, 0.75))
		draw_string(f, Vector2(18, 34), g, HORIZONTAL_ALIGNMENT_RIGHT if Tr.is_ar() else HORIZONTAL_ALIGNMENT_LEFT, size.x - 36, 17, Color(1.0, 0.93, 0.7))
		draw_string(f, Vector2(10, 165), Tr.t("stage.%d.name" % id), HORIZONTAL_ALIGNMENT_RIGHT if Tr.is_ar() else HORIZONTAL_ALIGNMENT_LEFT, size.x - 96, 18, INK) if not Tr.is_ar() else draw_string(f, Vector2(86, 165), Tr.t("stage.%d.name" % id), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 96, 18, INK)
		var x0: float = 20.0 if Tr.is_ar() else size.x - 66.0
		for k in 3:
			Icons.draw(self, "star", Vector2(x0 + k * 23.0, 160), 10.0, Color(1.0, 0.74, 0.15) if k < Save.stars(id) else Color(0.8, 0.77, 0.7))
		# postmark with the number of the stage
		var c := Vector2(size.x - 38, 112) if not Tr.is_ar() else Vector2(38, 112)
		draw_circle(c, 23.0, Color(1, 1, 1, 0.82))
		draw_arc(c, 21.0, 0, TAU, 40, Color(0.75, 0.2, 0.2, 0.9), 2.2, true)
		draw_arc(c, 16.5, 0, TAU, 36, Color(0.75, 0.2, 0.2, 0.7), 1.2, true)
		draw_string(f, c + Vector2(-20, 7), str(id), HORIZONTAL_ALIGNMENT_CENTER, 40, 18, Color(0.75, 0.2, 0.2))


# ------------------------------------------------------------------ paints
func _paints() -> void:
	var ar := Tr.is_ar()
	for r in Save.PAINTS.size():
		var kind: String = Save.PAINTS[r]
		var y := 14.0 + r * 199.0
		var sel: int = Save.paint(kind)
		body.add_child(W.Painter.new(func(ci: Control) -> void:
			Icons.rr(ci, Rect2(16, y, 1168, 188), Color(0.62, 0.42, 0.24, 0.13), 16)
			var px: float = 926.0 if ar else 34.0
			Icons.rr(ci, Rect2(px, y + 40, 240, 134), Color(0.36, 0.52, 0.3), 12)
			_preview(ci, kind, Vector2(px + 120.0, y + 107.0), sel)))
		body.add_child(_text(Rect2(926 if ar else 34, y + 4, 240, 34), Tr.t("paint." + kind), 20, INK))
		for n in Ach.PAINT[kind].size():
			var open: bool = Save.paint_open(kind, n)
			var x: float = 300.0 + n * 146.0
			if ar:
				x = 760.0 - n * 146.0 + 6.0
			var col: Color = Ach.PAINT[kind][n]
			body.add_child(_cell(Rect2(x, y + 12, 134, 112), func(ci: Control) -> void:
				var c := Vector2(67, 58)
				if n == sel:
					ci.draw_circle(c, 46.0, Color(0.25, 0.62, 0.3))
				ci.draw_circle(c + Vector2(2, 3), 39.0, Color(0, 0, 0, 0.2))
				ci.draw_circle(c, 39.0, Color.WHITE)
				ci.draw_circle(c, 34.0, Color(0.78, 0.76, 0.72) if col.a == 0.0 else col)
				if col.a == 0.0:
					ci.draw_line(c + Vector2(-22, 22), c + Vector2(22, -22), Color(0.75, 0.2, 0.2), 5.0, true)
				elif open:
					ci.draw_arc(c, 27.0, PI * 1.1, PI * 1.5, 12, Color(1, 1, 1, 0.55), 4.0, true)
				if not open:
					ci.draw_circle(c, 34.0, Color(0.2, 0.16, 0.13, 0.55))
					Icons.draw(ci, "lock", c, 14.0, Color(1, 0.93, 0.78))
				elif n == sel:
					ci.draw_circle(c + Vector2(28, 28), 13.0, Color(0.25, 0.62, 0.3))
					Icons.draw(ci, "check", c + Vector2(28, 28), 8.0, Color.WHITE)
				, func():
				if not open:
					Snd.sfx("error")
					return
				Snd.sfx("place")
				Save.set_paint(kind, n)
				_open("paints")))
			if not open:
				var id := Ach.source(kind, n)
				var hidden: bool = Save.reached() < int(Ach.LIST[id][6])
				body.add_child(_text(Rect2(x - 4, y + 122, 142, 60), "؟" if hidden and ar else ("?" if hidden else Tr.t("al.need", [Tr.t("st." + id)])), 13, FAINT, true))
			elif n == sel:
				body.add_child(_text(Rect2(x - 4, y + 124, 142, 30), Tr.t("al.chosen"), 15, Color(0.2, 0.5, 0.25)))


func _preview(ci: Control, kind: String, c: Vector2, n: int) -> void:
	match kind:
		"tram":
			for y in [-3.7, 3.7]:
				ci.draw_rect(Rect2(c.x - 116, c.y + y - 1.0, 232, 2), Color(0.8, 0.82, 0.86))
			S.paint_tram(n)
			TramArt.tram(ci, func(back: float) -> Vector2: return Vector2(c.x + 40.0 - back, c.y))
			S.paint_tram(Save.paint("tram"))
		"car":
			ci.draw_rect(Rect2(c.x - 118, c.y - 26, 236, 52), Color(0.24, 0.25, 0.29))
			for k in 6:
				ci.draw_rect(Rect2(c.x - 110 + k * 40, c.y - 1, 20, 2), Color(1, 1, 1, 0.6))
			for k in 4:
				var p := c + Vector2(-78 + k * 52, 13 if k % 2 == 0 else -13)
				S.car(ci, p, 0.0 if k % 2 == 0 else PI, false, 0.0, false, k)
				Town.stripe(ci, p, 0.0 if k % 2 == 0 else PI, n)
		_:
			for k in 2:
				var o := c + Vector2(-84 + k * 92, 38)
				Pics.garage(ci, o, k)
				Town.bunting(ci, o.x, o.y - 76.0 + 37.0, 76.0, n, 0.0)
