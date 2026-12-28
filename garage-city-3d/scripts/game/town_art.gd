extends RefCounted
## Things of everyday life in the town: the ambulance and its patient, private cars in the rush hour, the traffic view and the
## paints from the album. Drawn every frame, so only with the sprite bank.

const D = preload("res://scripts/core/data.gd")
const S = preload("res://scripts/game/sprites.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Ach = preload("res://scripts/core/achievements.gd")
const CELL := D.CELL
const COLS := D.COLS

const PRIVATE := [Color(0.86, 0.82, 0.74), Color(0.62, 0.66, 0.72), Color(0.42, 0.46, 0.54), Color(0.66, 0.62, 0.5), Color(0.72, 0.6, 0.54)]
const RED := Color(0.9, 0.16, 0.16)
const FREE := Color(0.25, 0.85, 0.35)
const BUSY := Color(1.0, 0.82, 0.15)
const JAM := Color(1.0, 0.2, 0.15)


## The ambulance: larger than the cars, white with a red stripe and a cross, blue and red lights that light up the road.
static func ambulance(ci: CanvasItem, pos: Vector2, ang: float, t: float, siren: bool) -> void:
	var fl: bool = int(t * 5.0) % 2 == 0
	if siren:
		var side := Vector2(0, 11).rotated(ang)
		S.glow(ci, pos + side, 30.0, Color(1.0, 0.2, 0.2, 0.55 if fl else 0.12))
		S.glow(ci, pos - side, 30.0, Color(0.25, 0.45, 1.0, 0.12 if fl else 0.6))
	ci.draw_set_transform(pos + Vector2(3.0, 5.0), ang, Vector2.ONE)
	S.rr(ci, Rect2(-15, -7.5, 30, 15), Color(0, 0, 0, 0.3), 3.5)
	ci.draw_set_transform(pos + Vector2(0, 3.0), ang, Vector2.ONE)
	S.rr(ci, Rect2(-15, -7.4, 30, 14.8), Color(0.36, 0.38, 0.44), 3.2)
	ci.draw_set_transform(pos, ang, Vector2.ONE)
	for wx in [-10.5, 6.0]:
		for wy in [-8.6, 6.4]:
			S.box(ci, Rect2(wx, wy, 5.4, 2.2), Color(0.06, 0.06, 0.08))
	S.rr(ci, Rect2(-15, -7.4, 30, 14.8), Color(0.78, 0.8, 0.85), 3.2)
	S.rr(ci, Rect2(-14.4, -6.8, 28.8, 13.6), Color(0.98, 0.98, 1.0), 3.0)
	S.box(ci, Rect2(-14.4, -5.9, 27.0, 1.7), RED)
	S.box(ci, Rect2(-14.4, 4.2, 27.0, 1.7), RED)
	S.box(ci, Rect2(4.6, -4.2, 0.8, 8.4), Color(0.7, 0.72, 0.78))
	S.rr(ci, Rect2(6.2, -5.0, 4.6, 10.0), Color(0.16, 0.26, 0.38), 1.6)
	S.box(ci, Rect2(6.9, -4.2, 1.2, 8.4), Color(0.55, 0.76, 0.92))
	S.box(ci, Rect2(-9.2, -1.1, 8.0, 2.2), RED)
	S.box(ci, Rect2(-6.3, -4.0, 2.2, 8.0), RED)
	S.box(ci, Rect2(1.2, -4.6, 2.6, 4.2), RED if fl or not siren else Color(1.0, 0.75, 0.7))
	S.box(ci, Rect2(1.2, 0.4, 2.6, 4.2), Color(0.2, 0.42, 1.0) if not fl or not siren else Color(0.75, 0.85, 1.0))
	S.box(ci, Rect2(14.0, -5.8, 1.4, 2.4), Color(1.0, 0.97, 0.75))
	S.box(ci, Rect2(14.0, 3.4, 1.4, 2.4), Color(1.0, 0.97, 0.75))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if siren:                                     # rings of sound
		for k in 2:
			var q: float = fposmod(t * 0.9 + k * 0.5, 1.0)
			S.ring(ci, pos, 14.0 + q * 34.0, 2.0, Color(1.0, 0.45, 0.4, 0.45 * (1.0 - q)))


## The fire engine from above, for the pictures of the help.
static func fire_engine(ci: CanvasItem, pos: Vector2, ang: float, t: float, siren: bool) -> void:
	var fl: bool = int(t * 5.0) % 2 == 0
	if siren:
		var side := Vector2(0, 12).rotated(ang)
		S.glow(ci, pos + side, 32.0, Color(0.25, 0.45, 1.0, 0.6 if fl else 0.12))
		S.glow(ci, pos - side, 32.0, Color(0.25, 0.45, 1.0, 0.12 if fl else 0.6))
	ci.draw_set_transform(pos + Vector2(3.0, 5.0), ang, Vector2.ONE)
	S.rr(ci, Rect2(-20, -8.4, 40, 16.8), Color(0, 0, 0, 0.3), 3.0)
	ci.draw_set_transform(pos, ang, Vector2.ONE)
	S.rr(ci, Rect2(-20, -8.4, 40, 16.8), Color(0.55, 0.06, 0.06), 2.6)
	S.rr(ci, Rect2(-19.4, -7.8, 38.8, 15.6), Color(0.88, 0.14, 0.12), 2.4)
	S.box(ci, Rect2(9.0, -8.0, 0.9, 16.0), Color(0.4, 0.05, 0.05))
	S.rr(ci, Rect2(14.0, -6.6, 4.0, 13.2), Color(0.14, 0.22, 0.32), 1.2)
	for y in [-3.4, 2.4]:
		S.box(ci, Rect2(-18.0, y, 25.0, 1.1), Color(0.9, 0.92, 0.95))
	for k in 9:
		S.box(ci, Rect2(-17.4 + k * 2.9, -3.0, 0.9, 6.0), Color(0.9, 0.92, 0.95))
	S.box(ci, Rect2(10.6, -6.6, 2.4, 5.0), Color(0.2, 0.42, 1.0) if fl or not siren else Color(0.78, 0.88, 1.0))
	S.box(ci, Rect2(10.6, 1.6, 2.4, 5.0), Color(0.2, 0.42, 1.0) if not fl or not siren else Color(0.78, 0.88, 1.0))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Somebody ill at home: a red cross over the house, with the time that is left around it. Returns where the seconds go.
static func patient(ci: CanvasItem, at: Vector2, frac: float, t: float, fire: bool = false) -> Vector2:
	var beat: float = maxf(0.0, sin(t * (5.0 if frac > 0.35 else 9.0)))
	S.glow(ci, at, 40.0 + beat * 10.0, Color(1.0, 0.25, 0.2, 0.5))
	for k in 5:
		S.box(ci, Rect2(at.x - 5.0 + k, at.y + 12.0 + k * 1.3, 10.0 - k * 2.0, 1.4), Color.WHITE)
	S.dot(ci, at, 15.6 + beat, Color(0, 0, 0, 0.35))
	S.dot(ci, at, 14.6 + beat, Color.WHITE)
	S.arc(ci, at, 14.2 + beat, clampf(frac, 0.0, 1.0), Color(0.3, 0.85, 0.4).lerp(Color(1.0, 0.2, 0.15), 1.0 - frac))
	if fire:
		Icons.draw(ci, "flame", at, 9.6)
		return at + Vector2(0, -20)
	S.box(ci, Rect2(at.x - 6.5, at.y - 2.2, 13.0, 4.4), RED)
	S.box(ci, Rect2(at.x - 2.2, at.y - 6.5, 4.4, 13.0), RED)
	return at + Vector2(0, -20)


## A private car: plain, in quiet colours, no service needed.
static func private_car(ci: CanvasItem, pos: Vector2, ang: float, look: int) -> void:
	S.car(ci, pos, ang, false, 0.0, false, 7, PRIVATE[look % PRIVATE.size()])


## Two stripes over the roof of a customer's car (a paint from the album).
static func stripe(ci: CanvasItem, pos: Vector2, ang: float, n: int) -> void:
	if n <= 0:
		return
	var col: Color = Ach.PAINT["car"][n]
	ci.draw_set_transform(pos, ang, Vector2.ONE)
	for y in [-2.3, 0.9]:
		S.box(ci, Rect2(-10.6, y, 14.0, 1.4), col)
		S.box(ci, Rect2(7.4, y, 3.2, 1.4), col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Bunting along the front of a garage (a paint from the album).
static func bunting(ci: CanvasItem, x0: float, y0: float, w: float, n: int, t: float) -> void:
	if n <= 0:
		return
	var col: Color = Ach.PAINT["garage"][n]
	var count := 9
	var last := Vector2(x0 + 3.0, y0)
	for k in count:
		var u: float = float(k + 1) / float(count)
		var p := Vector2(x0 + 3.0 + (w - 8.0) * u, y0 + 4.0 * sin(PI * fposmod(u * 2.0, 1.0)))
		S.seg(ci, last, p, Color(0.95, 0.95, 0.95, 0.9), 0.8)
		var m := (last + p) * 0.5 + Vector2(0, 2.0)
		ci.draw_set_transform(m, PI * 0.25 + 0.12 * sin(t * 2.4 + k), Vector2.ONE)
		S.box(ci, Rect2(-2.4, -2.4, 4.8, 4.8), col if k % 2 == 0 else Color(0.98, 0.98, 0.98))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		last = p


static func heat_colour(h: float) -> Color:
	if h < 0.5:
		return FREE.lerp(BUSY, clampf((h - 0.12) / 0.38, 0.0, 1.0))
	return BUSY.lerp(JAM, clampf((h - 0.5) / 0.4, 0.0, 1.0))


## The traffic view: every road in green, yellow or red.
static func heat(ci: CanvasItem, sim, t: float) -> void:
	for i in sim.NCELLS:
		if sim.road[i] == 0:
			continue
		var h: float = sim.heat[i]
		var col := heat_colour(h)
		var a := 0.55
		if h > 0.85:
			a += 0.2 * sin(t * 5.0)
		S.fill(ci, Rect2(float(i % COLS) * CELL, float(i / COLS) * CELL, CELL, CELL), Color(col, a))
