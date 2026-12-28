extends Control
## The moving pictures of the help pages and lessons (see lessons.gd), drawn entirely in code: 540 x 260.

const D = preload("res://scripts/core/data.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Art = preload("res://scripts/game/art.gd")
const Pics = preload("res://scripts/game/pics.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Town = preload("res://scripts/game/town_art.gd")
const Sticker = preload("res://scripts/ui/sticker.gd")
const S = preload("res://scripts/game/sprites.gd")

var page := "p1"
var t := 0.0
const ROAD := Color(0.235, 0.245, 0.275)
const WALK := Color(0.66, 0.64, 0.6)


func _init() -> void:
	custom_minimum_size = Vector2(540, 260)
	size = Vector2(540, 260)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	S.ensure()                    # (the help may be opened before any stage)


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
	call("_" + page)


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
	for k in 3:
		var o := Vector2(14.0 + k * 172.0, 26.0)
		Icons.rr(self, Rect2(o, Vector2(164, 208)), Color(0.2, 0.3, 0.2), 14)
		var up := fposmod(t * 0.8, 4.0) > float(k) + 0.4
		for j in 3:
			Icons.draw(self, "star", o + Vector2(40 + j * 42, 52), 19.0 if up and j <= k else 16.0, Color(1.0, 0.82, 0.25) if j <= k else Color(0.3, 0.36, 0.3))
		match k:
			0:
				Icons.draw(self, "flag", o + Vector2(82, 140), 34.0, Color(0.4, 0.9, 0.55))
			1:
				Icons.draw(self, "crash", o + Vector2(50, 140), 26.0)
				Icons.draw(self, "cross", o + Vector2(50, 140), 20.0, Color(1, 0.3, 0.3))
				Icons.draw(self, "angry", o + Vector2(116, 140), 24.0)
			2:
				Icons.draw(self, "clock", o + Vector2(82, 140), 34.0, Color(0.8, 0.9, 1.0))


## A mouse; `held` 1 = left button, 2 = right button, 3 = wheel.
func _mouse(c: Vector2, held: int) -> void:
	Icons.rr(self, Rect2(c.x - 21, c.y - 33, 42, 66), Color(0.88, 0.9, 0.95), 20)
	if held == 1 or held == 2:
		Icons.rr(self, Rect2(c.x - 19 if held == 1 else c.x + 1, c.y - 31, 18, 25), Color(1.0, 0.72, 0.2), 9)
	draw_line(c + Vector2(-21, -5), c + Vector2(21, -5), Color(0.5, 0.55, 0.65), 2.0)
	draw_line(c + Vector2(0, -33), c + Vector2(0, -5), Color(0.5, 0.55, 0.65), 2.0)
	Icons.rr(self, Rect2(c.x - 4, c.y - 27 + (sin(t * 3.0) * 4.0 if held == 3 else 0.0), 8, 15), Color(1.0, 0.72, 0.2) if held == 3 else Color(0.45, 0.5, 0.6), 4)


## A little town on a square plate, seen from the side: turned by `yaw`, `k` = size.
func _plate(c: Vector2, yaw: float, k: float) -> void:
	var at := func(x: float, z: float, h: float) -> Vector2:
		var q := Vector2(x, z).rotated(yaw)
		return c + Vector2(q.x, q.y * 0.55 - h) * k
	draw_colored_polygon(PackedVector2Array([at.call(-46, -46, 0), at.call(46, -46, 0), at.call(46, 46, 0), at.call(-46, 46, 0)]), Color(0.45, 0.66, 0.35))
	for r in [[-46, -6, 46, 6], [-6, -46, 6, 46]]:
		draw_colored_polygon(PackedVector2Array([at.call(r[0], r[1], 0), at.call(r[2], r[1], 0), at.call(r[2], r[3], 0), at.call(r[0], r[3], 0)]), ROAD)
	var blocks: Array = [[-26, -26, 11, 26, Color(0.85, 0.45, 0.35)], [26, -26, 11, 16, Color(0.95, 0.85, 0.65)], [26, 26, 11, 22, Color(0.45, 0.65, 0.95)], [-26, 26, 11, 12, Color(0.95, 0.75, 0.3)]]
	blocks.sort_custom(func(p, q): return Vector2(p[0], p[1]).rotated(yaw).y < Vector2(q[0], q[1]).rotated(yaw).y)
	for b in blocks:
		var foot: Array = []
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			foot.append(Vector2(b[0], b[1]) + q * float(b[2]))
		for i in 4:                                # the walls that look at us
			var n: Vector2 = (foot[i] + foot[(i + 1) % 4]) * 0.5 - Vector2(b[0], b[1])
			if n.rotated(yaw).y > 0.0:
				var p0: Vector2 = foot[i]
				var p1: Vector2 = foot[(i + 1) % 4]
				draw_colored_polygon(PackedVector2Array([at.call(p0.x, p0.y, 0), at.call(p1.x, p1.y, 0), at.call(p1.x, p1.y, b[3]), at.call(p0.x, p0.y, b[3])]), (b[4] as Color).darkened(0.38 - 0.012 * n.rotated(yaw).x))
		draw_colored_polygon(PackedVector2Array([at.call(foot[0].x, foot[0].y, b[3]), at.call(foot[1].x, foot[1].y, b[3]), at.call(foot[2].x, foot[2].y, b[3]), at.call(foot[3].x, foot[3].y, b[3])]), b[4])


## Turning, zooming and moving the view with the mouse.
func _look() -> void:
	for k in 3:
		var o := Vector2(8.0 + k * 176.0, 10.0)
		Icons.rr(self, Rect2(o, Vector2(172, 240)), Color(0.17, 0.25, 0.2), 14)
		var c := o + Vector2(86, 78)
		var w := sin(t * 1.5)
		match 2 - k if Tr.is_ar() else k:      # in the order of the text
			0:
				_plate(c, w * 0.8, 1.0)
				_mouse(o + Vector2(86 + w * 26.0, 188), 2)
			1:
				_plate(c, 0.5, 0.95 + 0.3 * w)
				_mouse(o + Vector2(86, 188), 3)
			2:
				_plate(c + Vector2(w, cos(t * 1.1)) * 16.0, 0.5, 0.9)
				_mouse(o + Vector2(86 + w * 26.0, 188 + cos(t * 1.1) * 10.0), 1)


## Speed camera: a slow car passes, a fast one is caught.
func _radar() -> void:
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
func _tram() -> void:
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


func _panel(x: float, w: float) -> void:
	Icons.rr(self, Rect2(x, 8, w, 244), Color(0.2, 0.3, 0.2), 14)


func _words(c: Vector2, text: String, size: int, col: Color) -> void:
	var f := Tr.font()
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(f, Vector2(c.x - w * 0.5, c.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.6))
	draw_string(f, Vector2(c.x - w * 0.5, c.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _car(c: Vector2, ang: float, type: int) -> void:
	Art.car(self, c, ang, D.TYPES[type]["color"], false, t, false, type)


func _locked() -> void:
	Icons.rr(self, Rect2(0, 0, 540, 260), Color(0.12, 0.16, 0.22, 0.75), 16)
	Icons.draw(self, "lock", Vector2(270, 122), 46.0 + sin(t * 2.0) * 2.0, Color(1.0, 0.82, 0.3))


## Junctions: without anything cars crash, a signal keeps them apart.
func _junction() -> void:
	_tile(Rect2(8, 8, 258, 244))
	_tile(Rect2(274, 8, 258, 244))
	var ca := Vector2(137, 124)
	_cross(ca, Vector2(112, 100))
	var ph := fposmod(t, 3.4)
	var f := minf(ph / 1.3, 1.0)
	Art.car(self, ca + Vector2(-96 + 88 * f, 0), 0.0, D.TYPES[0]["color"], false, t, ph > 1.4)
	Art.car(self, ca + Vector2(4, -96 + 86 * f), PI / 2.0, D.TYPES[1]["color"], false, t, ph > 1.4)
	if ph > 1.4 and int(t * 5.0) % 2 == 0:
		Icons.draw(self, "crash", ca, 24.0)
	Icons.draw(self, "warn", ca + Vector2(36, -36), 14.0)
	Icons.draw(self, "cross", Vector2(240, 30), 12.0, Color(1, 0.4, 0.35))
	var cb := Vector2(403, 124)
	_cross(cb, Vector2(112, 100))
	var cyc := fposmod(t, 4.0)
	var hgreen := cyc < 2.0
	for k in 2:
		var q: Vector2 = cb + Vector2(-19 + k * 38, -19)
		draw_circle(q, 7.0, Color(0.08, 0.09, 0.12))
		draw_circle(q, 5.0, Color(0.4, 0.95, 0.5) if hgreen == (k == 0) else Color(0.95, 0.25, 0.2))
	_car(cb + Vector2(-100.0 + cyc * 100.0 if hgreen else -34.0, 0), 0.0, 0)
	_car(cb + Vector2(0, -90.0 + (cyc - 2.0) * 90.0 if not hgreen else -34.0), PI / 2.0, 1)
	Icons.draw(self, "check", Vector2(506, 30), 12.0, Color(0.45, 0.95, 0.55))
	Icons.draw(self, "signal", Vector2(506, 226), 15.0)


## A roundabout keeps everybody rolling; roadworks close a street.
func _round() -> void:
	_tile(Rect2(8, 8, 330, 244))
	_tile(Rect2(346, 8, 186, 244))
	var c := Vector2(173, 130)
	_road([c + Vector2(-150, 0), c + Vector2(150, 0)], 24.0)
	_road([c + Vector2(0, -106), c + Vector2(0, 106)], 24.0)
	draw_circle(c, 48.0, WALK)
	draw_circle(c, 45.0, ROAD)
	draw_circle(c, 21.0, WALK)
	draw_circle(c, 19.0, Color(0.3, 0.52, 0.28))
	draw_arc(c, 33.0, 0, TAU, 32, Color(1, 1, 1, 0.3), 1.4)
	for k in 3:
		var a := t * 1.3 + float(k) * TAU / 3.0
		_car(c + Vector2(cos(a), sin(a)) * 33.0, a + PI / 2.0, k)
	Icons.draw(self, "round", Vector2(36, 34), 15.0)
	var r := Vector2(439, 120)
	_road([r + Vector2(0, -98), r + Vector2(0, 98)], 26.0)
	draw_rect(Rect2(r.x - 13, r.y - 20, 26, 40), Color(1.0, 0.6, 0.1, 0.45))
	for k in 3:
		draw_line(r + Vector2(-12, -8 + k * 12), r + Vector2(12, -20 + k * 12), Color(1, 1, 1, 0.85), 4.0)
	for q in [Vector2(-9, 26), Vector2(9, 26), Vector2(0, -26)]:
		draw_colored_polygon(PackedVector2Array([r + q + Vector2(0, -8), r + q + Vector2(-6, 6), r + q + Vector2(6, 6)]), Color(1.0, 0.45, 0.05))
	_car(r + Vector2(0, -60 + 3.0 * sin(t * 2.0)), PI / 2.0, 1)
	Icons.draw(self, "warn", Vector2(500, 34), 14.0)


## Bridges: over water, and over another road.
func _bridge() -> void:
	_tile(Rect2(8, 8, 258, 244))
	_tile(Rect2(274, 8, 258, 244))
	draw_rect(Rect2(98, 8, 78, 244), Color(0.74, 0.68, 0.48))
	draw_rect(Rect2(104, 8, 66, 244), Color(0.22, 0.5, 0.68))
	for k in 5:
		draw_line(Vector2(112 + (k % 2) * 22, 28 + k * 48 + 5.0 * sin(t + k)), Vector2(132 + (k % 2) * 22, 28 + k * 48 + 5.0 * sin(t + k)), Color(1, 1, 1, 0.3), 2.0)
	_road([Vector2(22, 130), Vector2(252, 130)])
	_deck(Vector2(137, 130), 48.0, true)
	_car(Vector2(22.0 + 230.0 * fposmod(t * 0.35, 1.0), 130), 0.0, 0)
	var c := Vector2(403, 130)
	_road([c + Vector2(-114, 0), c + Vector2(114, 0)], 24.0)
	_car(c + Vector2(-108.0 + 216.0 * fposmod(t * 0.4, 1.0), 5), 0.0, 1)
	draw_rect(Rect2(c.x - 13, c.y - 108, 34, 216), Color(0, 0, 0, 0.28))
	draw_rect(Rect2(c.x - 17, c.y - 108, 34, 216), Color(0.76, 0.76, 0.73))
	draw_rect(Rect2(c.x - 13, c.y - 108, 26, 216), Color(0.275, 0.285, 0.315))
	for k in 20:
		for side in [-17.0, 13.5]:
			draw_rect(Rect2(c.x + side, c.y - 104 + k * 10.8, 3.5, 2), Color(0.3, 0.36, 0.44))
	draw_dashed_line(c + Vector2(0, -106), c + Vector2(0, 106), Color(1, 1, 1, 0.5), 1.8, 7.0)
	_car(c + Vector2(0, -100.0 + 200.0 * fposmod(t * 0.4 + 0.3, 1.0)), PI / 2.0, 2)
	Icons.draw(self, "check", Vector2(506, 30), 12.0, Color(0.45, 0.95, 0.55))


## Challenges on the left, stickers on the right.
func _chal() -> void:
	_panel(8, 256)
	_panel(276, 256)
	var list := [["crash", true], ["clock", true], ["coin", false]]
	for k in 3:
		var y := 48.0 + k * 62.0
		var ok: bool = list[k][1] or fposmod(t, 4.0) > 2.0
		Icons.rr(self, Rect2(24, y - 24, 224, 50), Color(0.13, 0.18, 0.25), 10)
		Icons.draw(self, list[k][0], Vector2(52, y), 15.0)
		Icons.rr(self, Rect2(80, y - 5, 100, 10), Color(1, 1, 1, 0.25), 5)
		draw_circle(Vector2(222, y), 14.0, Color(0.2, 0.68, 0.38) if ok else Color(0.3, 0.37, 0.47))
		if ok:
			Icons.draw(self, "check", Vector2(222, y), 8.0, Color.WHITE)
	Icons.draw(self, "coin", Vector2(136, 230), 12.0)
	var ids := ["cars100", "rescue", "tram100", "stars30", "chal10", "bridges"]
	for k in 6:
		var on: bool = k < 1 + int(fposmod(t * 1.2, 7.0))
		Sticker.draw(self, Vector2(328 + (k % 3) * 76, 76 + (k / 3) * 100), 31.0, ids[k], on)


## The traffic view.
func _heat() -> void:
	_panel(8, 524)
	var pts := [[Vector2(40, 70), Vector2(500, 70), 0.1], [Vector2(40, 190), Vector2(500, 190), 0.95], [Vector2(150, 70), Vector2(150, 190), 0.5], [Vector2(390, 70), Vector2(390, 190), 0.9]]
	for p in pts:
		_road([p[0], p[1]], 28.0)
	var on: bool = fposmod(t, 5.0) > 1.4
	if on:
		for p in pts:
			draw_line(p[0], p[1], Color(Town.heat_colour(p[2]), 0.62), 26.0)
	_car(Vector2(40.0 + fposmod(t * 90.0, 450.0), 70), 0.0, 2)
	for k in 7:
		_car(Vector2(232 + k * 27 + 3.0 * sin(t * 2.0 + k), 190), 0.0, k % 5)
	_car(Vector2(150, 84.0 + fposmod(t * 30.0, 90.0)), PI / 2.0, 1)
	Icons.rr(self, Rect2(244, 104, 54, 50), Color(0.27, 0.34, 0.54) if on else Color(0.267, 0.325, 0.4), 11)
	Icons.draw(self, "heat", Vector2(271, 129), 17.0)
	if fposmod(t, 5.0) < 1.8:
		Icons.draw(self, "finger", Vector2(284, 152), 18.0)


## Rush hour: to work in the morning, home in the evening.
func _rush() -> void:
	for side in 2:
		var x := 8.0 + side * 266.0
		var eve := side == 1
		Icons.rr(self, Rect2(x, 8, 258, 244), Color(0.25, 0.42, 0.24) if not eve else Color(0.3, 0.27, 0.3), 14)
		_house(x + 14, 60, 2)
		_house(x + 14, 150, 9)
		_garage(x + 168, 84, 0 if not eve else 4)
		_road([Vector2(x + 34, 130), Vector2(x + 166, 130)], 30.0)
		for k in 4:
			var u: float = fposmod(t * 34.0 + k * 32.0, 126.0)
			Town.private_car(self, Vector2(x + 38 + u if not eve else x + 164 - u, 136 if not eve else 124), 0.0 if not eve else PI, k + side)
		if eve:
			Icons.draw(self, "moon", Vector2(x + 129, 38), 17.0, Color(0.85, 0.9, 1.0))
		else:
			draw_circle(Vector2(x + 129, 38), 14.0, Color(1.0, 0.85, 0.3))
			for k in 8:
				var d := Vector2.from_angle(k * PI / 4.0 + t * 0.3)
				draw_line(Vector2(x + 129, 38) + d * 18.0, Vector2(x + 129, 38) + d * 24.0, Color(1.0, 0.85, 0.3), 3.0)


func _perk() -> void:
	_panel(8, 524)
	var pick := int(fposmod(t * 0.7, 3.0))
	for k in 3:
		var up: float = 8.0 if k == pick else 0.0
		var r := Rect2(72 + k * 140, 36 - up, 116, 190)
		var col: Color = [Color(0.7, 0.75, 0.82), Color(0.35, 0.65, 1.0), Color(1.0, 0.75, 0.2)][k]
		Icons.rr(self, r.grow(4.0), col, 14)
		Icons.rr(self, r, Color(0.14, 0.19, 0.28), 12)
		Icons.draw(self, ["coin", "signal", "garage"][k], r.position + Vector2(58, 58), 26.0, Color.WHITE if k < 2 else Color(1.0, 0.75, 0.3))
		for j in 3:
			Icons.rr(self, Rect2(r.position + Vector2(20, 112 + j * 20), Vector2(76 if j < 2 else 48, 8)), Color(1, 1, 1, 0.28), 4)
	Icons.draw(self, "finger", Vector2(140 + pick * 140, 214), 22.0)


## The avenue is faster than the street.
func _avenue() -> void:
	_panel(8, 524)
	_road([Vector2(30, 80), Vector2(510, 80)], 26.0)
	draw_line(Vector2(30, 178), Vector2(510, 178), WALK, 46.0)
	draw_line(Vector2(30, 178), Vector2(510, 178), ROAD, 38.0)
	draw_line(Vector2(30, 176), Vector2(510, 176), Color(1.0, 0.8, 0.2), 1.6)
	draw_line(Vector2(30, 180), Vector2(510, 180), Color(1.0, 0.8, 0.2), 1.6)
	var u := fposmod(t * 0.22, 1.0)
	_car(Vector2(30.0 + 480.0 * u, 85), 0.0, 0)
	_car(Vector2(30.0 + 480.0 * fposmod(t * 0.4, 1.0), 187), 0.0, 1)
	Icons.draw(self, "road", Vector2(62, 40), 16.0)
	Icons.draw(self, "avenue", Vector2(62, 136), 16.0)
	Icons.draw(self, "ff2", Vector2(480, 136), 15.0, Color(0.5, 0.95, 0.6))


## The hospital: its ambulance drives out, stays at the house for a while and drives home again.
func _hosp() -> void:
	_rescue(false)


func _fire() -> void:
	_rescue(true)


func _rescue(fire: bool) -> void:
	_panel(8, 524)
	draw_rect(Rect2(8, 138, 524, 62), WALK)
	draw_rect(Rect2(8, 142, 524, 54), ROAD)
	for k in 14:
		draw_rect(Rect2(18 + k * 38, 167.5, 20, 3), Color(0.95, 0.95, 0.95, 0.6))
	draw_rect(Rect2(76, 112, 36, 34), ROAD)                       # the drive
	var u := fposmod(t, 9.0)
	var x := 94.0
	var y := 169.0
	var ang := 0.0
	if u < 0.8:                                                    # out of the bay, along the street, at the house, and home
		y = lerpf(92.0, 169.0, u / 0.8)
		ang = PI * 0.5
	elif u < 3.4:
		x = lerpf(94.0, 452.0, smoothstep(0.0, 1.0, (u - 0.8) / 2.6))
	elif u < 5.6:
		x = 452.0
		y = 155.0
	elif u < 8.2:
		x = lerpf(452.0, 94.0, smoothstep(0.0, 1.0, (u - 5.6) / 2.6))
		ang = PI
	else:
		y = lerpf(169.0, 92.0, (u - 8.2) / 0.8)
		ang = -PI * 0.5
	for k in 2:
		var cx := 210.0 + k * 100.0
		var near: float = clampf(1.0 - (absf(cx - x) - 60.0) / 60.0, 0.0, 1.0) if u > 0.6 and u < 8.4 else 0.0
		_car(Vector2(cx, 180.0 + 10.0 * near if k == 0 else 156.0 - 10.0 * near), 0.0 if k == 0 else PI, k)
	if fire:
		Town.fire_engine(self, Vector2(x, y), ang, t, u < 3.4)
	else:
		Town.ambulance(self, Vector2(x, y), ang, t, u < 3.4)
	var wall := Color(0.72, 0.3, 0.24) if fire else Color(0.93, 0.95, 0.98)
	Icons.rr(self, Rect2(38, 26, 112, 88), Color(0, 0, 0, 0.3), 8)
	Icons.rr(self, Rect2(34, 20, 112, 88), wall.darkened(0.3), 8)
	Icons.rr(self, Rect2(34, 20, 112, 54), wall, 8)
	if fire:
		draw_circle(Vector2(90, 47), 20.0, Color.WHITE)
	Icons.draw(self, "flame" if fire else "t5", Vector2(90, 47), 15.0 if fire else 19.0, Color(0.9, 0.12, 0.12))
	draw_rect(Rect2(76, 82, 36, 28), Color(0.1, 0.12, 0.16))
	_house(433, 76, 3)
	var c := Vector2(452, 50)
	if u < 3.4:
		if fire:
			Icons.draw(self, "flame", Vector2(446, 78.0 + sin(t * 9.0)), 15.0 + 2.0 * sin(t * 12.0))
		var top := Town.patient(self, c, 1.0 - u / 4.6, t, fire)
		_words(top + Vector2(0, -2), str(ceili(18.0 - u * 3.5)), 18, Color.WHITE)
	elif u < 5.6:
		var k := (u - 3.4) / 2.2
		if fire:
			Icons.draw(self, "flame", Vector2(446, 80), 15.0 * (1.0 - k) + 1.0)
			for q in 9:
				var w := fposmod(t * 1.8 + q / 9.0, 1.0)
				draw_circle(Vector2(478.0 - 32.0 * w, 146.0 - 62.0 * w - 60.0 * w * (1.0 - w)), 3.0, Color(0.6, 0.85, 1.0, 0.85))
		_words(Vector2(452, 50.0 - k * 8.0), "+$60" if fire else "+$45", 22, Color(0.55, 1.0, 0.6))
	else:
		Icons.draw(self, "check", c, 17.0, Color(0.45, 0.95, 0.55))
	for k in 3:
		Icons.draw(self, "star", Vector2(222 + k * 48, 232), 16.0, Color(1.0, 0.82, 0.25))
	Icons.draw(self, "clock", Vector2(170, 232), 13.0, Color(1.0, 0.6, 0.5))


func _big_house(c: Vector2, col: Color, icon: String) -> void:
	Icons.rr(self, Rect2(c.x - 50, c.y - 44, 108, 98), Color(0, 0, 0, 0.25), 8)
	Icons.rr(self, Rect2(c.x - 54, c.y - 50, 108, 98), col.darkened(0.45), 8)
	Icons.rr(self, Rect2(c.x - 54, c.y - 50, 108, 62), col, 8)
	Icons.draw(self, icon, c + Vector2(0, -20), 22.0)
	for k in 3:
		draw_rect(Rect2(c.x - 42 + k * 30, c.y + 20, 22, 28), Color(0.12, 0.15, 0.2))


func _depot() -> void:
	_panel(8, 524)
	draw_line(Vector2(30, 150), Vector2(380, 150), WALK, 46.0)
	draw_line(Vector2(30, 150), Vector2(380, 150), ROAD, 38.0)
	draw_line(Vector2(30, 148), Vector2(380, 148), Color(1.0, 0.8, 0.2), 1.6)
	draw_line(Vector2(30, 152), Vector2(380, 152), Color(1.0, 0.8, 0.2), 1.6)
	_big_house(Vector2(432, 118), Color(0.62, 0.5, 0.36), "garage")
	_car(Vector2(370.0 - fposmod(t * 90.0, 330.0), 141), PI, 0)
	Icons.draw(self, "avenue", Vector2(120, 70), 24.0)
	Icons.draw(self, "check", Vector2(166, 70), 14.0, Color(0.45, 0.95, 0.55))
	Icons.draw(self, "road", Vector2(120, 218), 18.0)
	Icons.draw(self, "cross", Vector2(166, 218), 10.0, Color(1, 0.4, 0.35))
	_words(Vector2(432, 212), "x2.5", 26, Color(1.0, 0.85, 0.35))


func _clinic() -> void:
	_panel(8, 524)
	var c := Vector2(270, 126)
	var on: bool = fposmod(t, 5.0) > 2.2
	for k in 24:
		var u := k * 20.0
		if u < 300.0:
			draw_line(Vector2(120 + u, 22), Vector2(130 + u, 22), Color(1, 1, 1, 0.8), 2.5)
			draw_line(Vector2(120 + u, 238), Vector2(130 + u, 238), Color(1, 1, 1, 0.8), 2.5)
		if u < 216.0:
			draw_line(Vector2(120, 22 + u), Vector2(120, 32 + u), Color(1, 1, 1, 0.8), 2.5)
			draw_line(Vector2(420, 22 + u), Vector2(420, 32 + u), Color(1, 1, 1, 0.8), 2.5)
	_big_house(c, Color(0.9, 0.93, 0.96) if on else Color(0.5, 0.53, 0.57), "t5" if on else "lock")
	if on:
		_garage(336, 150, 2)
		_words(Vector2(270, 212), "x2.5", 26, Color(1.0, 0.85, 0.35))
	else:
		Icons.draw(self, "finger", Vector2(380, 200), 22.0)


## One-way street: two lanes in one direction, nobody comes the other way.
func _oneway() -> void:
	_panel(8, 524)
	_road([Vector2(40, 118), Vector2(500, 118)], 44.0)
	for k in 7:
		var ax: float = 76.0 + k * 66.0
		draw_colored_polygon(PackedVector2Array([Vector2(ax + 14, 118), Vector2(ax - 5, 107), Vector2(ax - 5, 129)]), Color(1, 1, 1, 0.85))
	for k in 3:
		_car(Vector2(40.0 + fposmod(t * 110.0 + k * 150.0, 460.0), 106.0 + (k % 2) * 24.0), 0.0, k)
	Art.car(self, Vector2(500, 190), PI, Color(0.6, 0.6, 0.65), false, t)
	Icons.draw(self, "cross", Vector2(462, 190), 11.0, Color(1, 0.35, 0.3))
	Icons.draw(self, "oneway", Vector2(72, 206), 22.0)
	Icons.draw(self, "finger", Vector2(120.0 + fposmod(t * 80.0, 220.0), 206), 20.0)


func _vip() -> void:
	_panel(8, 524)
	_road([Vector2(30, 110), Vector2(510, 110)], 34.0)
	var c := Vector2(30.0 + fposmod(t * 80.0, 480.0), 110)
	Art.glow(self, c, 44.0, Color(1.0, 0.85, 0.25, 0.4 + 0.15 * sin(t * 6.0)))
	_car(c, 0.0, 3)
	Icons.draw(self, "vip", c + Vector2(0, -28), 13.0)
	for k in 3:
		Icons.draw(self, "coin", Vector2(110 + k * 36, 204), 15.0)
	Icons.draw(self, "clock", Vector2(330, 204), 16.0, Color(1.0, 0.55, 0.45))
	for k in 2:
		Icons.draw(self, "angry", Vector2(388 + k * 40, 204), 15.0)


func _power() -> void:
	_tile(Rect2(8, 8, 258, 244))
	_tile(Rect2(274, 8, 258, 244))
	var c := Vector2(137, 124)
	_cross(c, Vector2(112, 100))
	for off in [Vector2(-19, -19), Vector2(19, -19), Vector2(-19, 19), Vector2(19, 19)]:
		draw_circle(c + (off as Vector2), 7.0, Color(0.08, 0.09, 0.12))
		draw_circle(c + (off as Vector2), 5.0, Color(0.2, 0.2, 0.22))
	Icons.rr(self, Rect2(8, 8, 258, 244), Color(0.0, 0.02, 0.1, 0.45), 12)
	Icons.draw(self, "bolt", Vector2(137, 60), 22.0 + 2.0 * sin(t * 6.0))
	var d := Vector2(403, 130)
	_road([d + Vector2(-112, 0), d + Vector2(112, 0)], 22.0)
	_road([d + Vector2(0, -100), d + Vector2(0, 100)], 22.0)
	draw_circle(d, 40.0, WALK)
	draw_circle(d, 37.0, ROAD)
	draw_circle(d, 16.0, Color(0.3, 0.52, 0.28))
	for k in 2:
		var a := t * 1.5 + float(k) * PI
		_car(d + Vector2(cos(a), sin(a)) * 27.0, a + PI / 2.0, k)
	Icons.draw(self, "check", Vector2(506, 30), 12.0, Color(0.45, 0.95, 0.55))


func _combo() -> void:
	_panel(8, 524)
	_road([Vector2(120, 164), Vector2(430, 164)], 28.0)
	_garage(66, 66, 0)
	_garage(400, 66, 4)
	var ph := fposmod(t * 0.3, 1.0)
	var pos := Vector2(120.0 + 310.0 * ph, 164)
	_car(pos, 0.0, 0)
	draw_circle(pos + Vector2(12, -14), 8.0, Color(1, 1, 1, 0.95))
	draw_circle(pos + Vector2(12, -14), 6.0, D.TYPES[4]["color"])
	Icons.draw(self, "combo", Vector2(270, 76), 26.0)
	_words(Vector2(270, 226), "+$", 24, Color(1.0, 0.85, 0.35))


func _festival() -> void:
	_panel(8, 524)
	for y in [96.0, 168.0]:
		_road([Vector2(30, y), Vector2(510, y)], 26.0)
	for k in 14:
		var fx: float = 40.0 + fposmod(t * 44.0 + k * 68.0, 460.0)
		_car(Vector2(fx, 101.0 if k % 2 == 0 else 173.0), 0.0, k % 5)
	for k in 13:
		var p := Vector2(24 + k * 41, 28.0 + 9.0 * sin(PI * fposmod(k * 0.25, 1.0)))
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(18, 0), p + Vector2(9, 18.0 + sin(t * 3.0 + k) * 2.0)]), [Color(1.0, 0.45, 0.4), Color(1.0, 0.8, 0.25), Color(0.45, 0.8, 1.0)][k % 3])
	Icons.draw(self, "party", Vector2(270, 220), 22.0)
	_words(Vector2(330, 229), "x2", 26, Color(1.0, 0.6, 0.9))


## Emergency cars get the green light.
func _er() -> void:
	_panel(8, 524)
	var c := Vector2(270, 130)
	_cross(c, Vector2(230, 108))
	for k in 2:
		var q: Vector2 = c + Vector2(-19 + k * 38, -19)
		draw_circle(q, 7.0, Color(0.08, 0.09, 0.12))
		draw_circle(q, 5.0, Color(0.4, 0.95, 0.5) if k == 0 else Color(0.95, 0.25, 0.2))
	Art.car(self, Vector2(50.0 + fposmod(t * 130.0, 440.0), 130), 0.0, D.TYPES[5]["color"], true, t, false, 5)
	_car(c + Vector2(0, -40), PI / 2.0, 1)
	_car(c + Vector2(0, -72), PI / 2.0, 2)
	Icons.draw(self, "t5", Vector2(60, 54), 22.0, Color(0.95, 0.2, 0.2))
	Icons.draw(self, "clock", Vector2(480, 54), 16.0, Color(1.0, 0.55, 0.45))
