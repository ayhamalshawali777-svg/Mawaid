extends RefCounted
## Sprite bank for everything that is drawn anew every frame.
## Circles, rings and polygons cost one draw call (and one GPU buffer) each; textured rectangles from ONE shared texture are
## batched into a single call however many there are. So the moving parts of the game use this bank:
##   dot / ring / arc / box / rr / glow   simple shapes
##   car / icon                           pictures of the vector art in art.gd / icons.gd
## The texture is a finished file. Nothing is rendered into pictures on the player's device: 1.8.0 did that at start and
## never got past its first screen on a phone. After changing the art run tools/art/make_pics.gd.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const Icons = preload("res://scripts/ui/icons.gd")

const SIZE := Vector2i(1024, 1280)
const T := 64                      # one shape tile, pixels
const R_IN := 28.0                 # radius of the shapes inside a tile (the rest is a transparent border)
const ARC_STEPS := 24
const RING_W := [0.1, 0.16, 0.24, 0.34]      # line width / radius of the four ring tiles
const CAR_PX := 4.0                # pixels per map unit of the baked cars
const CAR_TILE := Vector2i(128, 88)
const CAR_Y := 256
const ICON_Y := 620
const ICON_PX := 80
## The parts of a tram: 12 slices of an end section, 12 of the middle one, three roofs, a shadow and a slice of the bellows.
const TRAM_Y := 784
const TRAM_TILE := Vector2i(124, 62)      # 31 x 15.5 map units
const TRAM_ROOF := 24
const TRAM_SHADOW := 27
const TRAM_BELLOWS := 28
## Things on a pole, standing at the point (12, 33) of their 24 x 36 units: masts (tracks across / down), camera looking right
## / left, crossing light off / left lamp / right lamp.
const POLE_Y := 1036
const POLE_TILE := Vector2i(96, 144)
const MAST := 0
const CAMERA := 2
const LIGHT := 4
const PEOPLE_Y := 1184
const PEOPLE_TILE := Vector2i(32, 56)      # feet at (4, 12) of 8 x 14 units
const PEOPLE := 12
## Icons used on the map: [name, id, colour]
const ICON_LIST := [
	["t0", "t0", Color.WHITE], ["t1", "t1", Color.WHITE], ["t2", "t2", Color.WHITE], ["t3", "t3", Color.WHITE],
	["t4", "t4", Color(0.1, 0.12, 0.18)], ["t5", "t5", Color(0.9, 0.12, 0.12)], ["vip", "vip", Color.WHITE], ["warn", "warn", Color.WHITE],
	["turbo", "turbo", Color.WHITE], ["lock", "lock", Color.WHITE], ["car", "car", Color.WHITE], ["road", "road", Color.WHITE],
	["avenue", "avenue", Color.WHITE], ["signal", "signal", Color.WHITE], ["bolt", "bolt", Color.WHITE], ["round", "round", Color.WHITE],
	["erase", "erase", Color.WHITE], ["bay", "bay", Color.WHITE], ["bridge", "bridge", Color.WHITE], ["check", "check", Color.WHITE],
	["radar", "radar", Color.WHITE], ["stop", "stop", Color.WHITE], ["tram", "tram", Color.WHITE], ["tram_blue", "tram", Color(0.1, 0.42, 0.8)],
]

const PICTURE := "res://assets/pics/sprites.res"

static var tex: Texture2D = null
static var _icons := {}            # name -> place in the texture


## Must be called once before anything is drawn from the bank.
static func ensure() -> void:
	if tex == null:
		tex = load(PICTURE)
		for k in ICON_LIST.size():
			_icons[ICON_LIST[k][0]] = Rect2(Vector2(k % 12, k / 12) * ICON_PX + Vector2(0, ICON_Y), Vector2(ICON_PX, ICON_PX))


# ------------------------------------------------------------------ shapes
static func dot(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var h := r * (T * 0.5 / R_IN)
	ci.draw_texture_rect_region(tex, Rect2(c.x - h, c.y - h, h * 2.0, h * 2.0), Rect2(0, 0, T, T), col, false, false)


## Like draw_rect: filled, or (with `filled` false) an outline of width `w` centred on the edge.
static func fill(ci: CanvasItem, r: Rect2, col: Color, filled: bool = true, w: float = 1.0) -> void:
	if filled:
		box(ci, r, col)
	else:
		frame(ci, r.grow(w * 0.5), w, col)


static func box(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_texture_rect_region(tex, r, Rect2(T * 2 + 24, 24, 16, 16), col, false, false)


## A full circle line of width `w`; `r` is its middle radius (like draw_arc).
static func ring(ci: CanvasItem, c: Vector2, r: float, w: float, col: Color) -> void:
	var ro := r + w * 0.5
	var want := w / ro
	var best := 0
	for k in RING_W.size():
		if absf(float(RING_W[k]) - want) < absf(float(RING_W[best]) - want):
			best = k
	var h := ro * (T * 0.5 / R_IN)
	ci.draw_texture_rect_region(tex, Rect2(c.x - h, c.y - h, h * 2.0, h * 2.0), Rect2(T * (3 + best), 0, T, T), col, false, false)


## A progress ring: `frac` of a circle, clockwise from the top, outer radius `ro`.
static func arc(ci: CanvasItem, c: Vector2, ro: float, frac: float, col: Color) -> void:
	var k := clampi(int(ceil(frac * ARC_STEPS)), 0, ARC_STEPS) - 1
	if k < 0:
		return
	var h := ro * (T * 0.5 / R_IN)
	ci.draw_texture_rect_region(tex, Rect2(c.x - h, c.y - h, h * 2.0, h * 2.0), Rect2(128 + (k % 12) * T, T + (k / 12) * T, T, T), col, false, false)


static func glow(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect_region(tex, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), Rect2(1, T + 1, 126, 126), col, false, false)


## Rounded rectangle out of disc quarters and boxes.
static func rr(ci: CanvasItem, r: Rect2, col: Color, rad: float) -> void:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	if rad < 1.0:
		box(ci, r, col)
		return
	var p := r.position
	var e := r.end
	var q := 32.0 - R_IN            # where the disc starts inside its tile
	var s := R_IN
	var rs := Vector2(rad, rad)
	ci.draw_texture_rect_region(tex, Rect2(p, rs), Rect2(q, q, s, s), col, false, false)
	ci.draw_texture_rect_region(tex, Rect2(Vector2(e.x - rad, p.y), rs), Rect2(32, q, s, s), col, false, false)
	ci.draw_texture_rect_region(tex, Rect2(Vector2(p.x, e.y - rad), rs), Rect2(q, 32, s, s), col, false, false)
	ci.draw_texture_rect_region(tex, Rect2(e - rs, rs), Rect2(32, 32, s, s), col, false, false)
	if r.size.x > rad * 2.0:
		box(ci, Rect2(p.x + rad, p.y, r.size.x - rad * 2.0, r.size.y), col)
	if r.size.y > rad * 2.0:
		box(ci, Rect2(p.x, p.y + rad, rad, r.size.y - rad * 2.0), col)
		box(ci, Rect2(e.x - rad, p.y + rad, rad, r.size.y - rad * 2.0), col)


## Like draw_line; straight ones (across or down) come from the bank.
static func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float = 1.0) -> void:
	if absf(a.y - b.y) < 0.01:
		box(ci, Rect2(minf(a.x, b.x), a.y - w * 0.5, absf(a.x - b.x), w), col)
	elif absf(a.x - b.x) < 0.01:
		box(ci, Rect2(a.x - w * 0.5, minf(a.y, b.y), w, absf(a.y - b.y)), col)
	else:
		ci.draw_line(a, b, col, w)


## A line at any angle (goes into the same batch as everything else here).
static func seg(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	ci.draw_set_transform(a, (b - a).angle(), Vector2.ONE)
	box(ci, Rect2(0, -w * 0.5, a.distance_to(b), w), col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Dashed line across or down.
static func dashes(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float, dash: float) -> void:
	var len := a.distance_to(b)
	var dv := (b - a) / maxf(len, 0.001)
	var n := maxi(1, int(roundf((len / dash + 1.0) * 0.5)))
	var step := len / (float(n) * 2.0 - 1.0)
	for k in n:
		line(ci, a + dv * step * float(k * 2), a + dv * step * float(k * 2 + 1), col, w)


## Outline of a rectangle, `w` wide, inside `r`.
static func frame(ci: CanvasItem, r: Rect2, w: float, col: Color) -> void:
	box(ci, Rect2(r.position, Vector2(r.size.x, w)), col)
	box(ci, Rect2(r.position.x, r.end.y - w, r.size.x, w), col)
	box(ci, Rect2(r.position.x, r.position.y + w, w, r.size.y - w * 2.0), col)
	box(ci, Rect2(r.end.x - w, r.position.y + w, w, r.size.y - w * 2.0), col)


# ------------------------------------------------------------------ pictures
## A car seen from above; looks exactly like Art.car.
static func car(ci: CanvasItem, pos: Vector2, angle: float, em: bool, t: float, crashed: bool, kind: int, tint: Color = Color.WHITE) -> void:
	var sz := Vector2(CAR_TILE) / CAR_PX
	var dst := Rect2(-sz * 0.5, sz)
	ci.draw_set_transform(pos + Vector2(2.8, 4.0), angle, Vector2.ONE)
	ci.draw_texture_rect_region(tex, dst, Rect2(Vector2(6 * CAR_TILE.x, CAR_Y), CAR_TILE), Color.WHITE, false, false)
	ci.draw_set_transform(pos + Vector2(0, 2.8), angle, Vector2.ONE)
	ci.draw_texture_rect_region(tex, dst, Rect2(Vector2((6 if crashed else kind) * CAR_TILE.x, CAR_Y + (3 if not crashed else 1) * CAR_TILE.y), CAR_TILE), tint, false, false)
	ci.draw_set_transform(pos, angle, Vector2.ONE)
	ci.draw_texture_rect_region(tex, dst, Rect2(Vector2(kind * CAR_TILE.x, CAR_Y + (2 if crashed else 0) * CAR_TILE.y), CAR_TILE), tint, false, false)
	if em and not crashed:
		var fl := int(t * 8.0) % 2 == 0
		box(ci, Rect2(-3.5, -4.4, 3.0, 4.2), Color(1, 0.1, 0.1) if fl else Color(0.2, 0.3, 1.0))
		box(ci, Rect2(-3.5, 0.2, 3.0, 4.2), Color(0.2, 0.3, 1.0) if fl else Color(1, 0.1, 0.1))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The trams in another paint (chosen in the album): every paint but the first has a small picture of its own.
static func paint_tram(n: int) -> void:
	_tram_tex = load(tram_picture(n)) if n > 0 else null


static func tram_picture(n: int) -> String:
	return "res://assets/pics/tram_paint%d.res" % n


static var _tram_tex: Texture2D


## One part of a tram (see TRAM_Y), centred at `pos`.
static func tram_part(ci: CanvasItem, n: int, pos: Vector2, angle: float, tint: Color = Color.WHITE) -> void:
	var sz := Vector2(TRAM_TILE) / CAR_PX
	ci.draw_set_transform(pos, angle, Vector2.ONE)
	var from: Texture2D = tex if _tram_tex == null else _tram_tex
	ci.draw_texture_rect_region(from, Rect2(-sz * 0.5, sz), Rect2(Vector2(n % 8 * TRAM_TILE.x, (TRAM_Y if _tram_tex == null else 0) + n / 8 * TRAM_TILE.y), TRAM_TILE), tint, false, false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A mast, camera or crossing light whose foot is at `foot`.
static func pole(ci: CanvasItem, n: int, foot: Vector2, tint: Color = Color.WHITE) -> void:
	ci.draw_texture_rect_region(tex, Rect2(foot - Vector2(12, 33), Vector2(POLE_TILE) / CAR_PX), Rect2(Vector2(n * POLE_TILE.x, POLE_Y), POLE_TILE), tint, false, false)


static func person(ci: CanvasItem, n: int, foot: Vector2) -> void:
	ci.draw_texture_rect_region(tex, Rect2(foot - Vector2(4, 12), Vector2(PEOPLE_TILE) / CAR_PX), Rect2(Vector2(n % PEOPLE * PEOPLE_TILE.x, PEOPLE_Y), PEOPLE_TILE), Color.WHITE, false, false)


## One of ICON_LIST, centred at `c`, half size `r`. Other icons are drawn as vectors.
static func icon(ci: CanvasItem, id: String, c: Vector2, r: float, a: float = 1.0) -> void:
	if not _icons.has(id):
		var col := Color.WHITE
		for e in ICON_LIST:
			if e[0] == id:
				col = e[2]
		Icons.draw(ci, id, c, r, Color(col.r, col.g, col.b, a))
		return
	var h := r * 1.25
	ci.draw_texture_rect_region(tex, Rect2(c.x - h, c.y - h, h * 2.0, h * 2.0), _icons[id], Color(1, 1, 1, a), false, false)
