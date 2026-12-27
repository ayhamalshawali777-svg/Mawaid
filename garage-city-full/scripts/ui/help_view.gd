extends PanelContainer
## Illustrated, animated "How to play" pager. Used from the main menu and from the pause screen.

const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Snd = preload("res://scripts/systems/snd.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Art = preload("res://scripts/game/art.gd")
const W = preload("res://scripts/ui/widgets.gd")
const Pics = preload("res://scripts/game/pics.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const S = preload("res://scripts/game/sprites.gd")

signal closed

const PAGES := 11
const ART_W := 540.0
const ART_H := 260.0
const SCALE := 1.18

var page := 0
var art
var lbl_title: Label
var lbl_body: Label
var btn_prev: Button
var btn_next: Button
var btn_close: Button
var dots: Control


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
	sc.custom_minimum_size = Vector2(740, 206)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(lbl_body)
	v.add_child(sc)
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 14)
	btn_prev = Ui.button(Tr.t("help.prev"), Vector2(150, 48))
	btn_prev.pressed.connect(func(): _go(-1))
	nav.add_child(btn_prev)
	dots = W.Painter.new(_paint_dots)
	dots.custom_minimum_size = Vector2(170, 48)
	dots.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	nav.add_child(dots)
	btn_next = Ui.button(Tr.t("help.next"), Vector2(150, 48), Ui.C_GOOD)
	btn_next.pressed.connect(func(): _go(1))
	nav.add_child(btn_next)
	v.add_child(nav)
	_show()


func _paint_dots(ci: Control) -> void:
	var w := float(PAGES) * 15.0
	var x0: float = ci.size.x * 0.5 - w * 0.5 + 7.5
	for i in PAGES:
		var c := Vector2(x0 + float(i) * 15.0, ci.size.y * 0.5)
		ci.draw_circle(c, 5.0 if i == page else 3.5, Ui.C_ACCENT if i == page else Color(0.4, 0.46, 0.6))


func _go(dir: int) -> void:
	Snd.sfx("click")
	var np := page + dir
	if np >= PAGES:
		closed.emit()
		return
	if np < 0:
		return
	page = np
	_show()


func _show() -> void:
	lbl_title.text = Tr.t("help.p%d.t" % (page + 1))
	lbl_body.text = Tr.t("help.p%d.b" % (page + 1))
	art.page = page
	art.t = 0.0
	btn_prev.disabled = page == 0
	btn_prev.modulate.a = 0.4 if page == 0 else 1.0
	btn_next.text = Tr.t("help.done") if page == PAGES - 1 else Tr.t("help.next")
	dots.queue_redraw()


## Animated illustration for each help page, drawn entirely in code.
class HelpArt extends Control:
	var page := 0
	var t := 0.0
	const ROAD := Color(0.235, 0.245, 0.275)
	const WALK := Color(0.66, 0.64, 0.6)

	func _init() -> void:
		custom_minimum_size = Vector2(540, 260)
		size = Vector2(540, 260)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	# ---- helpers
	func _bg() -> void:
		Icons.rr(self, Rect2(0, 0, 540, 260), Color(0.3, 0.48, 0.25), 16)
		for y in 7:
			for x in 14:
				if (x + y) % 2 == 0:
					draw_rect(Rect2(x * 40, y * 40, 40, 40).intersection(Rect2(0, 0, 540, 260)), Color(1, 1, 1, 0.025))

	func _road(pts: Array, w: float = 24.0) -> void:
		for k in pts.size() - 1:
			draw_line(pts[k], pts[k + 1], WALK, w + 7.0)
		for p in pts:
			draw_circle(p, (w + 7.0) * 0.5, WALK)
		for k in pts.size() - 1:
			draw_line(pts[k], pts[k + 1], ROAD, w)
		for p in pts:
			draw_circle(p, w * 0.5, ROAD)
		for k in pts.size() - 1:
			draw_dashed_line(pts[k], pts[k + 1], Color(1, 1, 1, 0.5), 1.8, 7.0)

	func _along(pts: Array, d: float) -> Array:
		var rem := d
		for k in pts.size() - 1:
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			var l := a.distance_to(b)
			if rem <= l:
				return [a.lerp(b, rem / maxf(l, 0.001)), (b - a).angle()]
			rem -= l
		var last: Vector2 = pts[pts.size() - 1]
		var prev: Vector2 = pts[pts.size() - 2]
		return [last, (last - prev).angle()]

	func _plen(pts: Array) -> float:
		var s := 0.0
		for k in pts.size() - 1:
			s += (pts[k] as Vector2).distance_to(pts[k + 1])
		return s

	func _bubble(c: Vector2, type: int, frac: float) -> void:
		var tc: Color = D.TYPES[type]["color"]
		draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 7), c + Vector2(3, 7), c + Vector2(0, 12)]), Color(1, 1, 1, 0.92))
		draw_circle(c, 9.0, Color(0, 0, 0, 0.35))
		draw_circle(c, 8.2, Color(1, 1, 1, 0.95))
		draw_circle(c, 6.2, tc)
		Icons.draw(self, "t%d" % type, c, 4.0, Color(0.9, 0.12, 0.12) if type == D.T_ER else (Color(0.1, 0.12, 0.18) if type == D.T_WASH else Color.WHITE))
		var rc := Color(0.4, 0.95, 0.5).lerp(Color(1.0, 0.25, 0.2), 1.0 - frac)
		draw_arc(c, 10.5, -PI / 2.0, -PI / 2.0 + TAU * frac, 20, rc, 3.0)

	func _bays(x0: float, y0: float, n: int, busy: int = -1) -> void:
		for i in n:
			var bx: float = x0 + 8 + i * 16.5
			Icons.rr(self, Rect2(bx - 1, y0 + 37, 16, 30), Color(0.55, 0.58, 0.65), 3)
			Icons.rr(self, Rect2(bx, y0 + 38, 14, 28), Color(0.07, 0.08, 0.12), 3)
			if i == busy:
				Icons.rr(self, Rect2(bx + 1, y0 + 46, 12, 18), Color(0.4, 0.65, 1.0), 2)

	func _arrow(c: Vector2, col: Color = Color(1, 1, 1, 0.85)) -> void:
		Icons.draw(self, "play", c, 14.0, col)

	func _tile(r: Rect2) -> void:
		Icons.rr(self, r, Color(0.27, 0.43, 0.23), 12)

	func _cross(c: Vector2, half: Vector2) -> void:
		_road([c + Vector2(-half.x, 0), c + Vector2(half.x, 0)], 22.0)
		_road([c + Vector2(0, -half.y), c + Vector2(0, half.y)], 22.0)
		draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), ROAD)

	# ---- pages
	func _draw() -> void:
		_bg()
		call("_p%d" % (page + 1))

	func _garage(x: float, y: float, type: int) -> void:
		Pics.garage(self, Vector2(x, y + 76.0), type)

	func _house(x: float, y: float, sd: int) -> void:
		Pics.house(self, Vector2(x, y + 38.0), sd, "meadow")

	func _p1() -> void:
		var r1 := [Vector2(80, 59), Vector2(400, 59)]
		var r2 := [Vector2(80, 190), Vector2(400, 190)]
		_road(r1)
		_road(r2)
		_house(40, 40, 0)
		_house(40, 171, 3)
		_garage(400, 21, 0)
		_garage(400, 152, 1)
		_bubble(Vector2(59, 28), 0, 0.75)
		_bubble(Vector2(59, 159), 1, 0.75)
		var L := 330.0
		for k in 2:
			var d := fposmod(t * 70.0 + float(k) * 165.0, L + 40.0)
			if d <= L:
				var a: Array = _along(r1, d)
				Art.car(self, a[0] + Vector2(0, 0), a[1], D.TYPES[0]["color"])
				var b: Array = _along(r2, d)
				Art.car(self, b[0], b[1], D.TYPES[1]["color"])

	## The plan finds its way around a house and over a stream; then the tick builds it.
	func _p2() -> void:
		draw_rect(Rect2(318, 0, 48, 260), Color(0.74, 0.68, 0.48))
		draw_rect(Rect2(323, 0, 38, 260), Color(0.22, 0.5, 0.68))
		var path := [Vector2(78, 80), Vector2(150, 80), Vector2(150, 160), Vector2(440, 160)]
		var cyc := fposmod(t, 8.0)
		var plen := _plen(path)
		var prog := clampf(cyc / 2.6, 0.0, 1.0)
		var done := cyc > 4.0
		var part: Array = [path[0]]
		var rem := prog * plen
		for k in path.size() - 1:
			var l: float = (path[k] as Vector2).distance_to(path[k + 1])
			part.append((path[k] as Vector2).lerp(path[k + 1], clampf(rem / l, 0.0, 1.0)))
			rem -= l
			if rem <= 0.0:
				break
		if done:
			_road(path)
			_deck(Vector2(342, 160), 34.0, true)
		else:
			for w in [[24.0, Color(0.16, 0.42, 0.9, 0.75)], [16.0, Color(0.42, 0.68, 1.0, 0.85)]]:
				draw_polyline(PackedVector2Array(part), w[1], w[0], true)
			if (part[part.size() - 1] as Vector2).x > 360.0:
				_deck(Vector2(342, 160), 34.0, false)
		_house(40, 60, 1)
		_house(200, 62, 12)
		_house(192, 176, 23)
		_garage(440, 106, 0)
		_bubble(Vector2(59, 46), 0, 0.8)
		if cyc < 2.8:
			var head: Array = _along(path, prog * plen)
			Icons.draw(self, "finger", head[0] + Vector2(0, 6), 22.0)
		elif done:
			var d := (cyc - 4.2) * 105.0
			if d > 0.0 and d < plen:
				var a: Array = _along(path, d)
				Art.car(self, a[0], a[1], D.TYPES[0]["color"], false, 0.0, false, 0)
		# undo, cancel, build
		var press := cyc > 3.2 and cyc < 4.0
		for k in 3:
			var c := Vector2(200 + k * 46, 232)
			draw_circle(c, 18.0 if k < 2 or not press else 21.0, [Color(0.3, 0.37, 0.47), Color(0.78, 0.28, 0.26), Color(0.2, 0.68, 0.38)][k])
			Icons.draw(self, ["undo", "cross", "check"][k], c, 9.0, Color.WHITE)
		if press:
			Icons.draw(self, "finger", Vector2(296, 246), 20.0)

	## A bridge deck across (half length `h`): finished or still a plan.
	func _deck(c: Vector2, h: float, built: bool) -> void:
		draw_rect(Rect2(c.x - h, c.y - 18, h * 2.0, 36), Color(0.76, 0.76, 0.73) if built else Color(0.62, 0.8, 1.0))
		draw_rect(Rect2(c.x - h, c.y - 13, h * 2.0, 26), Color(0.275, 0.285, 0.315) if built else Color(0.3, 0.55, 0.95))
		for k in int(h * 2.0 / 11.0):
			for side in [-18.0, 14.5]:
				draw_rect(Rect2(c.x - h + 3.0 + k * 11.0, c.y + side, 2.0, 3.5), Color(0.3, 0.36, 0.44))
		if built:
			draw_dashed_line(c - Vector2(h, 0), c + Vector2(h, 0), Color(1, 1, 1, 0.5), 1.8, 7.0)

	## Trees and rocks are cleared for a fee; demolition gives money back.
	func _p3() -> void:
		var font := get_theme_default_font()
		for x in [8, 184, 360]:
			_tile(Rect2(x, 8, 172, 244))
		var cyc := fposmod(t, 4.0)
		for k in 2:
			var c := Vector2(94 + k * 176, 92)
			if cyc < 2.0:
				if k == 0:
					Art.tree(self, c + Vector2(0, 22), 24.0, 0.3)
				else:
					Art.rock(self, c)
			elif k == 0:
				_road([c + Vector2(-66, 0), c + Vector2(66, 0)], 26.0)
			else:
				_garage(c.x - 38, c.y - 42, 2)
			_price(font, Vector2(c.x, 186), "$5" if k == 0 else "$10", Color(0.85, 0.5, 0.15))
		var g := Vector2(446, 88)
		if cyc < 2.6:
			_garage(g.x - 38, g.y - 40, 1)
			if cyc > 0.8:
				Icons.rr(self, Rect2(g.x - 26, g.y + 8, 52, 16), Color(0.95, 0.75, 0.15), 3)
				for k in 4:
					draw_line(g + Vector2(-20 + k * 13, 24), g + Vector2(-12 + k * 13, 8), Color(0.1, 0.1, 0.12), 4.0)
		else:
			for k in 14:
				var q := g + Vector2((Art.hash2(k, 1, 7) - 0.5) * 70.0, Art.hash2(k, 2, 7) * 34.0)
				Icons.rr(self, Rect2(q, Vector2(12, 8)), Color(0.55, 0.52, 0.5).darkened(Art.hash2(k, 3, 7) * 0.4), 2)
		_price(font, Vector2(g.x, 186), "+75%", Color(0.2, 0.62, 0.35))
		Icons.draw(self, "erase", Vector2(g.x, 226), 15.0)
		Icons.draw(self, "road", Vector2(94, 226), 15.0)
		Icons.draw(self, "garage", Vector2(270, 226), 15.0, D.TYPES[2]["color"])

	func _price(font: Font, c: Vector2, text: String, col: Color) -> void:
		var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		Icons.rr(self, Rect2(c.x - tw * 0.5 - 11, c.y - 15, tw + 22, 30), col, 15)
		draw_string(font, Vector2(c.x - tw * 0.5, c.y + 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)

	func _p4() -> void:
		var fr := [1.0, 0.5, 0.06]
		for k in 3:
			var c := Vector2(90 + k * 180, 135)
			var f: float = fr[k]
			if k == 0:
				f = 1.0 - fposmod(t * 0.25, 1.0) * 0.1
			Icons.rr(self, Rect2(c.x - 54, c.y - 42, 108, 84), Color(0, 0, 0, 0.2), 14)
			Art.car(self, c + Vector2(0, 8), 0.0, D.TYPES[k]["color"] if k < 2 else D.TYPES[3]["color"])
			var rc := Color(0.4, 0.95, 0.5).lerp(Color(1.0, 0.25, 0.2), 1.0 - f)
			draw_arc(c + Vector2(0, 8), 22.0, -PI / 2.0, -PI / 2.0 + TAU * f, 28, Color(0, 0, 0, 0.4), 6.0)
			draw_arc(c + Vector2(0, 8), 22.0, -PI / 2.0, -PI / 2.0 + TAU * f, 28, rc, 4.0)
			if k == 2:
				var sh := sin(t * 20.0) * 2.0
				Icons.draw(self, "angry", c + Vector2(sh, -34), 14.0)
			elif k == 1:
				draw_arc(c + Vector2(0, -36), 7.0, 0, TAU, 12, Color(1.0, 0.8, 0.2), 2.0)
			if k < 2:
				_arrow(c + Vector2(90, 8), Color(1, 1, 1, 0.5))

	func _p5() -> void:
		var tiles := [Rect2(8, 6, 258, 122), Rect2(274, 6, 258, 122), Rect2(8, 134, 258, 120), Rect2(274, 134, 258, 120)]
		for r in tiles:
			_tile(r)
		# A: crash at an open junction
		var ca := Vector2(137, 67)
		_cross(ca, Vector2(110, 50))
		var ph := fposmod(t, 3.0)
		var f := minf(ph / 1.2, 1.0)
		Art.car(self, ca + Vector2(-80 + 80 * f, 0), 0.0, D.TYPES[0]["color"], false, t, ph > 1.3)
		Art.car(self, ca + Vector2(0, -42 + 42 * f), PI / 2.0, D.TYPES[1]["color"], false, t, ph > 1.3)
		if ph > 1.3 and int(t * 5.0) % 2 == 0:
			Icons.draw(self, "crash", ca, 17.0)
		Icons.draw(self, "cross", Vector2(244, 24), 9.0, Color(1, 0.4, 0.35))
		# B: signal
		var cb := Vector2(403, 67)
		_cross(cb, Vector2(110, 50))
		var cyc := fposmod(t, 4.0)
		var hgreen := cyc < 2.0
		draw_circle(cb + Vector2(-17, -17), 5.0, Color(0.08, 0.09, 0.12))
		draw_circle(cb + Vector2(-17, -17), 3.5, Color(0.4, 0.95, 0.5) if hgreen else Color(0.95, 0.25, 0.2))
		draw_circle(cb + Vector2(17, -17), 5.0, Color(0.08, 0.09, 0.12))
		draw_circle(cb + Vector2(17, -17), 3.5, Color(0.95, 0.25, 0.2) if hgreen else Color(0.4, 0.95, 0.5))
		var hx := -90.0 + (cyc / 2.0) * 110.0 if hgreen else -30.0
		Art.car(self, cb + Vector2(hx, 0), 0.0, D.TYPES[0]["color"])
		var vy := -45.0 + ((cyc - 2.0) / 2.0) * 90.0 if not hgreen else -28.0
		Art.car(self, cb + Vector2(0, vy), PI / 2.0, D.TYPES[1]["color"])
		Icons.draw(self, "signal", Vector2(510, 26), 11.0)
		# C: roundabout
		var cc := Vector2(137, 194)
		_road([cc + Vector2(-112, 0), cc + Vector2(112, 0)], 22.0)
		_road([cc + Vector2(0, -50), cc + Vector2(0, 50)], 22.0)
		draw_circle(cc, 30.0, WALK)
		draw_circle(cc, 28.0, ROAD)
		draw_circle(cc, 14.0, Color(0.3, 0.52, 0.28))
		draw_arc(cc, 21.0, 0, TAU, 28, Color(1, 1, 1, 0.3), 1.2)
		for k in 2:
			var a := t * 1.6 + float(k) * PI
			Art.car(self, cc + Vector2(cos(a), sin(a)) * 21.0, a + PI / 2.0, D.TYPES[k]["color"])
		Icons.draw(self, "round", Vector2(244, 152), 11.0)
		# D: bridge over a road
		var cd := Vector2(403, 194)
		_road([cd + Vector2(-115, 0), cd + Vector2(115, 0)], 24.0)
		Art.car(self, cd + Vector2(-100 + 200 * fposmod(t * 0.5, 1.0), 6), 0.0, D.TYPES[0]["color"])
		draw_rect(Rect2(cd.x - 14, cd.y - 52, 34, 104), Color(0, 0, 0, 0.28))
		draw_rect(Rect2(cd.x - 17, cd.y - 52, 34, 104), Color(0.76, 0.76, 0.73))
		draw_rect(Rect2(cd.x - 13, cd.y - 52, 26, 104), Color(0.275, 0.285, 0.315))
		for k in 10:
			for side in [-17.0, 13.5]:
				draw_rect(Rect2(cd.x + side, cd.y - 49 + k * 10.6, 3.5, 2), Color(0.3, 0.36, 0.44))
		draw_dashed_line(cd + Vector2(0, -52), cd + Vector2(0, 52), Color(1, 1, 1, 0.5), 1.8, 7.0)
		var bp := fposmod(t * 0.5, 1.0)
		Art.car(self, cd + Vector2(0, -50 + 100 * bp), PI / 2.0, D.TYPES[1]["color"])
		Icons.draw(self, "bridge", Vector2(510, 152), 11.0)

	func _p6() -> void:
		# row 1: bays
		Icons.rr(self, Rect2(8, 8, 524, 120), Color(0.27, 0.43, 0.23), 14)
		Icons.draw(self, "bay", Vector2(46, 68), 28.0)
		_arrow(Vector2(100, 68))
		_garage(125, 26, 0)
		_bays(125, 26, 2, int(t) % 2)
		_arrow(Vector2(240, 68))
		_garage(270, 26, 0)
		_bays(270, 26, 4, int(t) % 3)
		for k in 4:
			Icons.draw(self, "car", Vector2(400 + (k % 2) * 56, 44 + (k / 2) * 38), 11.0, D.TYPES[0]["color"])
		# row 2: turbo and more garages
		Icons.rr(self, Rect2(8, 134, 524, 118), Color(0.27, 0.43, 0.23), 14)
		Icons.draw(self, "turbo", Vector2(46, 192), 28.0)
		_arrow(Vector2(100, 192))
		var slow := fposmod(t * 0.35, 1.0)
		var fast := fposmod(t * 0.7, 1.0)
		Icons.rr(self, Rect2(125, 168, 130, 12), Color(0, 0, 0, 0.35), 5)
		Icons.rr(self, Rect2(125, 168, maxf(130.0 * slow, 4.0), 12), Color(0.75, 0.8, 0.9), 5)
		Icons.rr(self, Rect2(125, 202, 130, 12), Color(0, 0, 0, 0.35), 5)
		Icons.rr(self, Rect2(125, 202, maxf(130.0 * fast, 4.0), 12), Color(1.0, 0.82, 0.2), 5)
		Icons.draw(self, "turbo", Vector2(272, 208), 9.0)
		for k in 3:
			var tc: Color = D.TYPES[[0, 1, 2][k]]["color"]
			Icons.draw(self, "garage", Vector2(340 + k * 62, 192), 24.0, tc)

	func _p7() -> void:
		# left: pinch with two fingers to zoom
		Icons.rr(self, Rect2(8, 8, 168, 160), Color(0.2, 0.3, 0.2), 14)
		var pr := Rect2(22, 26, 140, 100)
		draw_rect(pr, Color(0.26, 0.42, 0.22))
		for x in range(0, 4):
			draw_line(pr.position + Vector2(x * 38 + 10, 0), pr.position + Vector2(x * 38 + 10, pr.size.y), ROAD, 10.0)
		for y in range(0, 3):
			draw_line(pr.position + Vector2(0, y * 38 + 14), pr.position + Vector2(pr.size.x, y * 38 + 14), ROAD, 10.0)
		var s := 0.5 + 0.5 * sin(t * 2.0)
		var cen := Vector2(92, 76)
		var d := 10.0 + s * 28.0
		draw_line(cen + Vector2(-d, d) * 0.7, cen + Vector2(d, -d) * 0.7, Color(1, 1, 1, 0.5), 2.0)
		Icons.draw(self, "finger", cen + Vector2(-d, d) * 0.7, 17.0)
		Icons.draw(self, "finger", cen + Vector2(d, -d) * 0.7, 17.0)
		Icons.draw(self, "pinch", Vector2(92, 146), 12.0, Color(0.85, 0.95, 0.85))
		# middle: mouse wheel
		Icons.rr(self, Rect2(182, 8, 168, 160), Color(0.2, 0.3, 0.2), 14)
		var mc := Vector2(266, 88)
		Icons.rr(self, Rect2(mc.x - 24, mc.y - 40, 48, 78), Color(0.88, 0.9, 0.95), 22)
		draw_line(mc + Vector2(-24, -8), mc + Vector2(24, -8), Color(0.5, 0.55, 0.65), 2.0)
		draw_line(mc + Vector2(0, -40), mc + Vector2(0, -8), Color(0.5, 0.55, 0.65), 2.0)
		var wy := sin(t * 3.0) * 4.0
		Icons.rr(self, Rect2(mc.x - 4, mc.y - 32 + wy, 8, 16), Color(1.0, 0.75, 0.2), 4)
		Icons.draw(self, "zoom_in", mc + Vector2(-48, -18), 11.0)
		Icons.draw(self, "zoom_out", mc + Vector2(-48, 22), 11.0)
		# right: drag the empty map to move the camera in every direction
		Icons.rr(self, Rect2(356, 8, 168, 160), Color(0.2, 0.3, 0.2), 14)
		var gc := Vector2(440, 88)
		var a_ := t * 1.6
		var off := Vector2(cos(a_), sin(a_ * 1.3)) * 14.0
		draw_rect(Rect2(gc.x - 44 + off.x, gc.y - 36 + off.y, 88, 72), Color(0.26, 0.42, 0.22))
		draw_rect(Rect2(gc.x - 44 + off.x, gc.y - 36 + off.y, 88, 72), Color(1, 1, 1, 0.5), false, 2.0)
		draw_line(Vector2(gc.x - 44 + off.x, gc.y + off.y), Vector2(gc.x + 44 + off.x, gc.y + off.y), ROAD, 9.0)
		draw_line(Vector2(gc.x + off.x, gc.y - 36 + off.y), Vector2(gc.x + off.x, gc.y + 36 + off.y), ROAD, 9.0)
		for dd in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var tip: Vector2 = gc + dd * 62.0
			var perp := Vector2(-dd.y, dd.x)
			draw_colored_polygon(PackedVector2Array([tip + dd * 8.0, tip - dd * 4.0 + perp * 7.0, tip - dd * 4.0 - perp * 7.0]), Color(1.0, 0.8, 0.3))
		Icons.draw(self, "finger", gc + off + Vector2(10, 16), 17.0)
		# bottom: stars
		Icons.rr(self, Rect2(8, 174, 524, 80), Color(0.2, 0.3, 0.2), 14)
		for k in 3:
			var x0 := 30.0 + k * 172.0
			for j in 3:
				Icons.draw(self, "star", Vector2(x0 + 12 + j * 22, 200), 10.0, Color(1.0, 0.82, 0.25) if j <= k else Color(0.3, 0.36, 0.3))
			match k:
				0:
					Icons.draw(self, "flag", Vector2(x0 + 22, 232), 12.0, Color(0.4, 0.9, 0.55))
				1:
					Icons.draw(self, "crash", Vector2(x0 + 12, 232), 11.0)
					Icons.draw(self, "cross", Vector2(x0 + 12, 232), 8.0, Color(1, 0.3, 0.3))
					Icons.draw(self, "angry", Vector2(x0 + 44, 232), 10.0)
				2:
					Icons.draw(self, "clock", Vector2(x0 + 22, 232), 12.0, Color(0.8, 0.9, 1.0))

	# ---- page 7: one-way streets, VIP and combo cars
	func _panel(x: float, w: float) -> void:
		Icons.rr(self, Rect2(x, 8, w, 244), Color(0.2, 0.3, 0.2), 14)

	func _p8() -> void:
		# one-way street
		_panel(8, 168)
		var y := 70.0
		_road([Vector2(22, y), Vector2(162, y)], 26.0)
		for k in 4:
			var ax: float = 36.0 + k * 34.0
			draw_colored_polygon(PackedVector2Array([Vector2(ax + 9, y), Vector2(ax - 3, y - 7), Vector2(ax - 3, y + 7)]), Color(1, 1, 1, 0.92))
		var cx: float = 22.0 + fmod(t * 60.0, 140.0)
		Art.car(self, Vector2(cx, y + 4), 0.0, D.TYPES[1]["color"], false, t)
		Icons.draw(self, "cross", Vector2(150, y + 46), 10.0, Color(1, 0.3, 0.3))
		Art.car(self, Vector2(150, y + 46), PI, Color(0.6, 0.6, 0.65), false, t)
		Icons.draw(self, "oneway", Vector2(92, 190), 22.0)
		# VIP
		_panel(184, 168)
		var vc := Vector2(268, 90)
		Art.glow(self, vc, 40.0, Color(1.0, 0.85, 0.25, 0.4 + 0.15 * sin(t * 6.0)))
		Art.car(self, vc, 0.0, D.TYPES[3]["color"], false, t)
		Icons.draw(self, "vip", vc + Vector2(0, -22), 11.0)
		Icons.draw(self, "coin", Vector2(268, 170), 18.0)
		for k in 3:
			Icons.draw(self, "coin", Vector2(228 + k * 20, 206), 8.0)
		Icons.draw(self, "clock", Vector2(318, 206), 11.0, Color(1.0, 0.5, 0.4))
		# combo
		_panel(360, 172)
		var gp := [Vector2(396, 60), Vector2(494, 60)]
		for k in 2:
			Icons.draw(self, "garage", gp[k], 26.0, D.TYPES[[0, 4][k]]["color"])
		var ph := fmod(t * 0.45, 1.0)
		var pos := (gp[0] as Vector2).lerp(gp[1], ph) + Vector2(0, 40)
		draw_line((gp[0] as Vector2) + Vector2(0, 40), (gp[1] as Vector2) + Vector2(0, 40), Color(1, 1, 1, 0.25), 2.0)
		Art.car(self, pos, 0.0, D.TYPES[0]["color"], false, t)
		draw_circle(pos + Vector2(8, -9), 5.0, Color(1, 1, 1, 0.95))
		draw_circle(pos + Vector2(8, -9), 3.6, D.TYPES[4]["color"])
		Icons.draw(self, "combo", Vector2(446, 190), 20.0)

	# ---- page 8: power cuts, festivals, perk cards
	func _p9() -> void:
		_panel(8, 168)
		var c := Vector2(92, 80)
		_cross(c, Vector2(66, 56))
		var on: bool = int(t * 2.0) % 2 == 0
		for off in [Vector2(-17, -17), Vector2(17, -17), Vector2(-17, 17), Vector2(17, 17)]:
			draw_circle(c + (off as Vector2), 5.0, Color(1.0, 0.7, 0.15) if on else Color(0.22, 0.2, 0.14))
		Icons.draw(self, "bolt", Vector2(92, 190), 24.0)
		_panel(184, 168)
		for k in 5:
			var fx: float = 200.0 + fmod(t * 50.0 + k * 28.0, 136.0)
			Art.car(self, Vector2(fx, 56.0 + (k % 2) * 26.0), 0.0, D.TYPES[k % 5]["color"], false, t)
		Icons.draw(self, "party", Vector2(268, 150), 26.0)
		Icons.draw(self, "car", Vector2(268, 206), 16.0, Color(1, 1, 1, 0.8))
		_panel(360, 172)
		for k in 3:
			var r := Rect2(370 + k * 52, 40 + (4.0 * sin(t * 2.0 + k)), 46, 120)
			var cols := [Color(1.0, 0.82, 0.25), Color(0.4, 0.9, 0.5), Color(0.5, 0.65, 1.0)]
			Icons.rr(self, r, Color(0.12, 0.16, 0.25), 8)
			draw_rect(r, (cols[k] as Color).darkened(0.1), false, 2.0)
			Icons.draw(self, ["coin", "signal", "garage"][k], r.position + Vector2(23, 34), 12.0, cols[k])
			for j in 3:
				draw_line(r.position + Vector2(8, 66 + j * 14), r.position + Vector2(38, 66 + j * 14), Color(1, 1, 1, 0.25), 3.0)
		Icons.draw(self, "star", Vector2(446, 206), 20.0, Color(1.0, 0.82, 0.25))


	## Speed camera: a slow car passes, a fast one is caught.
	func _p10() -> void:
		_panel(8, 524)
		draw_rect(Rect2(8, 112, 524, 60), Color(0.27, 0.29, 0.34))
		for e in [112.0, 169.0]:
			draw_rect(Rect2(8, e, 524, 3), Color(0.72, 0.72, 0.74))
		for k in 14:
			draw_rect(Rect2(18 + k * 38, 140.5, 20, 3), Color(0.95, 0.95, 0.95, 0.75))
		var slow: float = 26.0 + fmod(t * 60.0, 488.0)
		Art.car(self, Vector2(540.0 - slow, 126.0), PI, D.TYPES[2]["color"], false, t)
		var u: float = fmod(t, 4.0)
		var x: float = 24.0 + u * 190.0
		if x < 516.0:
			for k in 3:
				draw_line(Vector2(x - 18.0 - k * 5.0, 151.0 + k * 5.0), Vector2(maxf(10.0, x - 44.0 - k * 5.0), 151.0 + k * 5.0), Color(1, 1, 1, 0.45), 1.6)
			Art.car(self, Vector2(x, 156.0), 0.0, D.TYPES[3]["color"], false, t)
		draw_set_transform(Vector2(290, 110), 0.0, Vector2(2.0, 2.0))
		S.pole(self, S.CAMERA + 1, Vector2.ZERO)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var since: float = u - 1.3
		if since > 0.0 and since < 0.3:
			S.glow(self, Vector2(284, 62), 70.0, Color(1, 1, 1, 0.9))
		if since > 0.0 and since < 1.4:
			draw_string(Tr.font(), Vector2(330, 96.0 - since * 26.0), "+$10", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1.0, 0.85, 0.35, clampf(2.8 - since * 2.0, 0.0, 1.0)))
		Icons.draw(self, "radar", Vector2(56, 60), 24.0)


	## The tram: track beside a road, a station, a tram that stops there, and a house that asked for it.
	func _p11() -> void:
		_panel(8, 524)
		S.fill(self, Rect2(150, 12, 262, 236), Color(0.35, 0.78, 1.0, 0.2))
		S.fill(self, Rect2(150, 12, 262, 236), Color(0.75, 0.95, 1.0, 0.8), false, 2.0)
		draw_rect(Rect2(8, 84, 524, 38), Color(0.27, 0.29, 0.34))
		draw_rect(Rect2(8, 84, 524, 3), Color(0.72, 0.72, 0.74))
		for k in 14:
			draw_rect(Rect2(18 + k * 38, 102, 18, 2), Color(0.95, 0.95, 0.95, 0.75))
		draw_rect(Rect2(8, 122, 524, 38), TramArt.STONE)
		for g in [[125.0, 4.0], [129.7, 5.4], [138.0, 6.6], [147.0, 5.4], [154.0, 3.6]]:
			draw_rect(Rect2(8, g[0], 524, g[1]), TramArt.LAWN["meadow"])
		for o in [-8.6, 8.6]:
			for e in [-3.7, 3.7]:
				draw_rect(Rect2(8, 141.0 + o + e - 1.1, 524, 2.2), Color(0.17, 0.16, 0.17))
				draw_rect(Rect2(8, 141.0 + o + e - 0.6, 524, 1.0), Color(0.86, 0.88, 0.92))
		draw_rect(Rect2(262, 160, 38, 38), Color(0.8, 0.77, 0.72))
		draw_rect(Rect2(262, 160, 38, 3), Color(0.95, 0.95, 0.94))
		draw_rect(Rect2(262, 164, 38, 3), Color(1.0, 0.8, 0.18))
		var u: float = fmod(t, 9.0)                # comes in, stops for three seconds, leaves
		var nose: float
		if u < 3.0:
			nose = 320.0 - 340.0 * pow(1.0 - u / 3.0, 2.0)
		elif u < 6.0:
			nose = 320.0
		else:
			nose = 320.0 + 330.0 * pow((u - 6.0) / 3.0, 2.0)
		if u < 4.5:
			for k in 4:
				S.person(self, k, Vector2(266.0 + k * 7.0, 172.0))
		_shelter_at(Vector2(262, 160))
		if nose < 610.0:
			TramArt.tram(self, func(back: float) -> Vector2: return Vector2(nose - back, 149.6))
		Art.car(self, Vector2(26.0 + fmod(t * 55.0, 488.0), 111.0), 0.0, D.TYPES[1]["color"], false, t)
		Art.house(self, 190, 34, 38, 7, false, "meadow")
		Art.house(self, 340, 34, 38, 3, false, "meadow")
		TramArt.bubble(self, Vector2(209, 26), 0.7, false, u > 3.2)
		Icons.draw(self, "rail", Vector2(52, 206), 18.0)
		Icons.draw(self, "stop", Vector2(96, 206), 18.0)
		Icons.draw(self, "tram", Vector2(476, 206), 22.0)


	func _shelter_at(o: Vector2) -> void:
		draw_set_transform(o, 0.0, Vector2.ONE)
		TramArt.shelter(self, Vector2i.ZERO, 0, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		TramArt.sign_t(self, o + Vector2(35, 13))
