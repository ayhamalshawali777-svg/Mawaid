extends RefCounted
## Everything of the tram and the speed camera that is drawn.
##   Finished pictures (sprites.gd): the tram's slices, masts, crossing lights, people, the camera. slice() ... camera() are the
##   vector art behind them, used by tools/art/make_pics.gd and nowhere in the game.
##   Drawn into the static map: track(), joint(), switch_rails(), station_ground(), shelter().
##   Drawn live out of the sprite bank: tram(), blueprint(), works(), fitting(), bubble().

const D = preload("res://scripts/core/data.gd")
const Tram = preload("res://scripts/core/tram.gd")
const Art = preload("res://scripts/game/art.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const S = preload("res://scripts/game/sprites.gd")
const C := float(D.CELL)
const H := C * 0.5
const OFF := Tram.OFF              # distance of each track from the middle of the cell
const GAUGE := 3.7                 # half distance between the two rails of a track
const WIDE := 13.4                 # width of a tram
const DV := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]      # sides in here: up, right, down, left
const SIDE := [1, 3, 2, 0]         # direction in the sim -> side in here
const STONE := Color(0.7, 0.68, 0.64)
const RED := Color(0.86, 0.17, 0.16)
const CREAM := Color(0.97, 0.96, 0.93)
const LAWN := {"meadow": Color(0.47, 0.66, 0.33), "autumn": Color(0.55, 0.62, 0.3), "oldtown": Color(0.46, 0.6, 0.35), "desert": Color(0.6, 0.6, 0.34), "snow": Color(0.86, 0.91, 0.96)}


static var body := RED                # the paint while the pictures are made (tools/art); the game takes the finished ones


static func ctr(p: Vector2i) -> Vector2:
	return Vector2(p) * C + Vector2(H, H)


static func _cell(sim, p: Vector2i, side: int) -> int:
	var q := p + Vector2i(DV[side])
	return q.y * D.COLS + q.x if q.x >= 0 and q.y >= 0 and q.x < D.COLS and q.y < D.ROWS else -1


## The two sides a track joins. `look`: also count what is planned.
static func sides(sim, p: Vector2i, look = null) -> Array:
	var i := p.y * D.COLS + p.x
	var o: Array = []
	for d in sim._arms(i, true, look):
		o.append(SIDE[d])
	if o.is_empty():
		return [0, 2] if sim.rail_axis(i, look) == 1 else [1, 3]
	if o.size() == 1:
		o.append((o[0] + 2) % 4)
	return o


# ------------------------------------------------------------------ the static map
static func rect4(ci: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	ci.draw_rect(Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs()), col)


## A strip along side d of a cell, from `o` px inside to `o + w`.
static func strip(ci: CanvasItem, p: Vector2i, d: int, o: float, w: float, col: Color, a0 := 0.0, a1 := 38.0) -> void:
	var c := ctr(p)
	var n: Vector2 = DV[d]
	var t := Vector2(absf(n.y), absf(n.x))
	rect4(ci, c + n * (H - o) + t * (a0 - H), c + n * (H - o - w) + t * (a1 - H), col)


## One band that follows the track through the cell.
static func band(ci: CanvasItem, p: Vector2i, d1: int, d2: int, off: float, w: float, col: Color) -> void:
	var c := ctr(p)
	if d1 == (d2 + 2) % 4:
		var n: Vector2 = DV[d1]
		var s := Vector2(n.y, n.x).abs() * off
		var hw := Vector2(n.y, n.x).abs() * w * 0.5
		rect4(ci, c + n * H + s - hw, c - n * H + s + hw, col)
	else:
		var k: Vector2 = c + (DV[d1] + DV[d2]) * H
		var a: float = (-(DV[d1] as Vector2)).angle()
		var b: float = (-(DV[d2] as Vector2)).angle()
		ci.draw_arc(k, H + off, a, a + wrapf(b - a, -PI, PI), 26, col, w, true)


## Track bed and rails on one cell.
static func track(ci: CanvasItem, sim, p: Vector2i, theme: String) -> void:
	var i := p.y * D.COLS + p.x
	var cn := sides(sim, p)
	var c := ctr(p)
	var o := c - Vector2(H, H)
	var straight: bool = cn[0] == (cn[1] + 2) % 4
	if sim.road[i] > 0:                  # a level crossing: plates between the rails
		for off in [-OFF, OFF]:
			band(ci, p, cn[0], cn[1], off, 14.6, Color(0.42, 0.43, 0.46))
			for e in [-7.3, 7.3]:
				band(ci, p, cn[0], cn[1], off + e, 0.9, Color(0.62, 0.63, 0.66))
		var n: Vector2 = DV[cn[0]]
		var t := Vector2(absf(n.y), absf(n.x))
		for k in 6:
			ci.draw_line(c + n * (-H + 3.2 + k * 6.3) - t * 15.6, c + n * (-H + 3.2 + k * 6.3) + t * 15.6, Color(0, 0, 0, 0.2), 0.7)
	else:
		for d in 4:                      # soft shadow around the raised bed
			var q := _cell(sim, p, d)
			if q >= 0 and sim.rail[q] == 0 and sim.road[q] == 0 and sim.stop[q] == 0:
				strip(ci, p, d, -4.5, 4.5, Color(0, 0, 0, 0.17))
		ci.draw_rect(Rect2(o, Vector2(C, C)), STONE.darkened(0.06))
		for j in 4:
			var a := Vector2(floorf(Art.hash2(p.x, p.y, 400 + j) * 4.0) * 9.5, floorf(Art.hash2(p.x, p.y, 420 + j) * 5.0) * 7.6)
			ci.draw_rect(Rect2(o + a, Vector2(9.5, 7.6)), Color(1, 1, 1, 0.07) if j % 2 == 0 else Color(0, 0, 0, 0.07))
		var lawn: Color = LAWN.get(theme, LAWN["meadow"])
		for e in [[0.0, 7.0], [-OFF, 5.4], [OFF, 5.4], [-15.4, 3.6], [15.4, 3.6]]:
			band(ci, p, cn[0], cn[1], e[0], e[1] + 1.2, lawn.darkened(0.3))
			band(ci, p, cn[0], cn[1], e[0], e[1], lawn)
			band(ci, p, cn[0], cn[1], e[0] - e[1] * 0.22, e[1] * 0.3, Color(lawn.lightened(0.16), 0.7))
		if straight:
			for j in 18:                 # blades and tiny flowers
				var g := o + Vector2(Art.hash2(p.x, p.y, 500 + j), Art.hash2(p.x, p.y, 540 + j)) * C
				var v: float = g.y - c.y if cn[0] % 2 == 1 else g.x - c.x
				if absf(absf(v) - OFF) < 2.2 or absf(v) < 2.8:
					if j % 7 == 0 and theme != "snow":
						ci.draw_circle(g, 0.55, Color(1, 1, 1, 0.9) if j % 2 == 0 else Color(1, 0.88, 0.35, 0.95))
					else:
						ci.draw_line(g, g + Vector2(0.3, -1.5), lawn.darkened(0.22) if j % 2 == 0 else lawn.lightened(0.2), 0.5)
	for off in [-OFF, OFF]:              # steel rails: groove, side, polished head
		for s in [-GAUGE, GAUGE]:
			band(ci, p, cn[0], cn[1], off + s, 2.3, Color(0.17, 0.16, 0.17))
			band(ci, p, cn[0], cn[1], off + s, 1.35, Color(0.52, 0.54, 0.58))
			band(ci, p, cn[0], cn[1], off + s - 0.3, 0.55, Color(0.93, 0.95, 0.98))
	if sim.road[i] > 0:
		return
	for d in 4:                          # kerb towards the grass; towards a road the road draws the joint
		var q := _cell(sim, p, d)
		if q >= 0 and sim.rail[q] > 0:
			continue
		if q >= 0 and sim.road[q] > 0:
			strip(ci, p, d, 0.0, 1.0, STONE.lightened(0.12))
		elif d in cn:                    # the end of the line
			for off in [-OFF, OFF]:
				var b: Vector2 = c + DV[d] * (H - 2.6) + Vector2(DV[d].y, DV[d].x).abs() * off
				var w: Vector2 = Vector2(absf(DV[d].y), absf(DV[d].x)) * 5.6 + DV[d].abs() * 1.5
				ci.draw_rect(Rect2(b - w + Vector2(1.2, 1.8), w * 2.0), Color(0, 0, 0, 0.3))
				ci.draw_rect(Rect2(b - w + Vector2(0, -1.6), w * 2.0 + Vector2(0, 1.6)), Color(0.55, 0.12, 0.12))
				ci.draw_rect(Rect2(b - w + Vector2(0, -2.4), w * 2.0), Color(0.93, 0.93, 0.95))
				for k in [-0.62, 0.0, 0.62]:
					var m: Vector2 = Vector2(absf(DV[d].y), absf(DV[d].x)) * 1.2 + DV[d].abs() * 1.5
					ci.draw_rect(Rect2(b + Vector2(absf(DV[d].y), absf(DV[d].x)) * 5.6 * k - m + Vector2(0, -2.4), m * 2.0), RED)
		elif q < 0 or sim.stop[q] == 0:
			strip(ci, p, d, 0.0, 2.4, STONE.lightened(0.1))
			strip(ci, p, d, 0.0, 0.8, STONE.lightened(0.3))
			strip(ci, p, d, 2.4, 0.8, Color(0, 0, 0, 0.3))
			for k in 3:
				strip(ci, p, d, 0.0, 2.4, Color(0, 0, 0, 0.18), 4.0 + k * 12.5, 4.7 + k * 12.5)


## The side of a road where a tram track runs along it: no kerb, asphalt up to a flush line of granite, one wide street.
static func joint(ci: CanvasItem, p: Vector2i, d: int) -> void:
	strip(ci, p, d, 5.4, 1.1, Color(0.95, 0.95, 0.97, 0.85))
	strip(ci, p, d, 0.0, 2.6, STONE.lightened(0.2))
	strip(ci, p, d, 2.6, 0.9, Color(0, 0, 0, 0.35))
	for k in 4:
		strip(ci, p, d, 0.0, 2.6, Color(0, 0, 0, 0.22), k * 9.5, k * 9.5 + 0.7)


## The line where cars wait; `p` is the road cell before the crossing on side d.
static func stopline(ci: CanvasItem, p: Vector2i, d: int) -> void:
	var c := ctr(p)
	var n: Vector2 = DV[d]
	var r := Vector2(-n.y, n.x)
	var a := c + n * 12.5
	rect4(ci, a + r * 1.2 - n * 1.2, a + r * 12.0 + n * 1.2, Color(1, 1, 1, 0.9))


## The rails of a crossover (`pl` is the middle of the track).
static func switch_rails(ci: CanvasItem, pl: PackedVector2Array) -> void:
	for look in [[2.3, Color(0.17, 0.16, 0.17), 0.0], [1.35, Color(0.52, 0.54, 0.58), 0.0], [0.55, Color(0.93, 0.95, 0.98), -0.3]]:
		for s in [-GAUGE, GAUGE]:
			var o := PackedVector2Array()
			for k in pl.size():
				var t := (pl[mini(k + 1, pl.size() - 1)] - pl[maxi(k - 1, 0)]).normalized()
				o.append(pl[k] + Vector2(-t.y, t.x) * (float(s) + float(look[2])))
			ci.draw_polyline(o, look[1], look[0], true)


## The platform of a station on cell p; the track lies on side d.
static func station_ground(ci: CanvasItem, sim, p: Vector2i, d: int) -> void:
	for e in 4:
		var q := _cell(sim, p, e)
		if e != d and (q < 0 or sim.stop[q] == 0 and sim.road[q] == 0):
			strip(ci, p, e, -4.5, 4.5, Color(0, 0, 0, 0.18))
	var o := ctr(p) - Vector2(H, H)
	var base := Color(0.8, 0.77, 0.72)
	ci.draw_rect(Rect2(o, Vector2(C, C)), base)
	for i in 5:
		for j in 5:
			var v: float = (Art.hash2(p.x * 5 + i, p.y * 5 + j, 77) - 0.5) * 0.07
			ci.draw_rect(Rect2(o + Vector2(i, j) * 7.6 + Vector2(0.35, 0.35), Vector2(6.9, 6.9)), Color(base.r + v, base.g + v, base.b + v).lightened(0.05))
	for e in 4:
		if e != d and (_cell(sim, p, e) < 0 or sim.stop[_cell(sim, p, e)] == 0):
			strip(ci, p, e, 0.0, 1.8, STONE.darkened(0.1))
			strip(ci, p, e, 0.0, 0.7, STONE.lightened(0.3))
	strip(ci, p, d, -1.6, 1.6, Color(0.25, 0.25, 0.27))      # platform face
	strip(ci, p, d, 0.0, 2.2, Color(0.95, 0.95, 0.94))
	strip(ci, p, d, 3.0, 3.0, Color(1.0, 0.8, 0.18))         # tactile line
	for k in 13:
		strip(ci, p, d, 4.1, 0.9, Color(0.75, 0.55, 0.08), 1.0 + k * 3.0, 2.3 + k * 3.0)


## The shelter with its sign.
## `walls`: how much of glass and posts stands (0..1, below 0 = none); `top`: draw the roof (below 0 = not), moved by `off`.
static func shelter(ci: CanvasItem, p: Vector2i, d: int, with_sign: bool, walls := 1.0, top := 1.0, off := Vector2.ZERO) -> void:
	var c := ctr(p)
	var n: Vector2 = DV[d]
	var back := c - n * 9.5
	var hz := d % 2 == 0
	var size := Vector2(29, 10.5) if hz else Vector2(10.5, 27)
	var h := 13.0
	var r := Rect2(back - size * 0.5, size)
	if walls > 0.0:
		_shelter_walls(ci, r, d, h * walls)
	if top > 0.0:
		r.position += off
		_shelter_roof(ci, r, hz, h)
	if with_sign:
		sign_t(ci, c + (Vector2(16.0, 8.0 * n.y + 2.0) if hz else Vector2(6.0 * n.x, 17.0)))


static func _shelter_walls(ci: CanvasItem, r: Rect2, d: int, h: float) -> void:
	var hz := d % 2 == 0
	ci.draw_rect(Rect2(r.position + Vector2(5, 3), r.size), Color(0, 0, 0, 0.2))
	# bench + glass walls
	Icons.rrp(ci, Rect2(r.position + r.size * 0.2 + Vector2(0, -2.0), r.size * 0.6), Color(0.62, 0.42, 0.24), 0.8)
	var gl := Color(0.62, 0.82, 0.92, 0.38)
	if hz:
		var by := r.end.y if d == 0 else r.position.y
		ci.draw_rect(Rect2(r.position.x, by - h, r.size.x, h), gl)
		for k in 4:
			ci.draw_line(Vector2(r.position.x + k * r.size.x / 3.0, by), Vector2(r.position.x + k * r.size.x / 3.0, by - h), Color(0.2, 0.23, 0.27), 1.2)
		if d == 0 and h > 12.0:
			ci.draw_rect(Rect2(r.position.x + 1.2, by - h + 2.0, 7.4, 9.0), Color(0.95, 0.55, 0.25))
			ci.draw_rect(Rect2(r.position.x + 2.2, by - h + 3.0, 5.4, 4.0), Color(1, 0.9, 0.6))
	else:
		ci.draw_rect(Rect2(r.position.x, r.end.y - h, r.size.x, h), gl)
		for q in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
			ci.draw_line(q, q + Vector2(0, -h), Color(0.2, 0.23, 0.27), 1.2)


static func _shelter_roof(ci: CanvasItem, r: Rect2, hz: bool, h: float) -> void:
	var rf := Rect2(r.position + Vector2(-1.8, -h - 1.8), r.size + Vector2(3.6, 3.2))
	Icons.rr(ci, Rect2(rf.position + Vector2(0, 2.0), rf.size), Color(0.13, 0.17, 0.22), 2.4)
	Icons.rr(ci, rf, Color(0.2, 0.42, 0.55), 2.4)
	Icons.rr(ci, rf.grow(-1.2), Color(0.42, 0.68, 0.8), 1.6)
	if hz:
		for k in 3:
			ci.draw_line(rf.position + Vector2(rf.size.x * (k + 1) / 4.0, 1), rf.position + Vector2(rf.size.x * (k + 1) / 4.0, rf.size.y - 1), Color(0.2, 0.42, 0.55), 0.9)
	else:
		for k in 3:
			ci.draw_line(rf.position + Vector2(1, rf.size.y * (k + 1) / 4.0), rf.position + Vector2(rf.size.x - 1, rf.size.y * (k + 1) / 4.0), Color(0.2, 0.42, 0.55), 0.9)
	ci.draw_line(rf.position + Vector2(2, 2.2), rf.position + Vector2(rf.size.x - 2, 2.2), Color(1, 1, 1, 0.55), 0.9)


static func sign_t(ci: CanvasItem, b: Vector2) -> void:
	_blob(ci, b + Vector2(1.6, 0.4), 2.0)
	ci.draw_line(b, b + Vector2(0, -21), Color(0.35, 0.38, 0.43), 1.5)
	var c := b + Vector2(0, -24.5)
	Icons.rr(ci, Rect2(c - Vector2(5.4, 5.4), Vector2(10.8, 10.8)), Color(1, 1, 1), 2.6)
	Icons.rr(ci, Rect2(c - Vector2(4.6, 4.6), Vector2(9.2, 9.2)), Color(0.1, 0.42, 0.8), 2.2)
	mini_tram(ci, c, 3.6, Color.WHITE)


static func mini_tram(ci: CanvasItem, c: Vector2, r: float, col: Color, win := Color(0.1, 0.42, 0.8)) -> void:
	ci.draw_line(c + Vector2(-r * 0.45, -r * 1.02), c + Vector2(r * 0.45, -r * 1.02), col, r * 0.16)
	ci.draw_line(c + Vector2(0, -r), c + Vector2(0, -r * 0.7), col, r * 0.16)
	Icons.rrp(ci, Rect2(c.x - r * 0.62, c.y - r * 0.76, r * 1.24, r * 1.4), col, r * 0.26)
	ci.draw_rect(Rect2(c.x - r * 0.42, c.y - r * 0.5, r * 0.84, r * 0.56), win)
	for s in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(s * r * 0.34, r * 0.34), r * 0.12, win)
		ci.draw_line(c + Vector2(s * r * 0.36, r * 0.62), c + Vector2(s * r * 0.66, r * 1.0), col, r * 0.17)


# ------------------------------------------------------------------ the art behind the finished pictures
static func _blob(ci: CanvasItem, c: Vector2, r: float, a := 0.28) -> void:
	ci.draw_set_transform(c, 0.0, Vector2(1.4, 0.45))
	ci.draw_circle(Vector2.ZERO, r, Color(0, 0, 0, a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func crossing_light(ci: CanvasItem, b: Vector2, on: int) -> void:
	_blob(ci, b + Vector2(2.5, 0.8), 3.4)
	ci.draw_line(b, b + Vector2(0, -13), Color(0.85, 0.86, 0.88), 1.7)
	ci.draw_line(b + Vector2(0, -4), b + Vector2(0, -7), Color(0.85, 0.2, 0.18), 1.7)
	Icons.rrp(ci, Rect2(b + Vector2(-4.2, -17.4), Vector2(8.4, 4.6)), Color(0.1, 0.11, 0.14), 1.4)
	ci.draw_circle(b + Vector2(-1.9, -15.1), 1.45, Color(1, 0.2, 0.15) if on == 1 else Color(0.35, 0.08, 0.08))
	ci.draw_circle(b + Vector2(1.9, -15.1), 1.45, Color(1, 0.2, 0.15) if on == 2 else Color(0.35, 0.08, 0.08))
	for s in [-1.0, 1.0]:
		ci.draw_line(b + Vector2(-3.8 * s, -21.6), b + Vector2(3.8 * s, -18.4), Color(0.95, 0.95, 0.97), 1.5)
		ci.draw_line(b + Vector2(-1.2 * s, -20.5), b + Vector2(1.2 * s, -19.5), Color(0.9, 0.2, 0.18), 1.5)


static func mast(ci: CanvasItem, c: Vector2, vertical: bool) -> void:
	_blob(ci, c + Vector2(2, 0.6), 2.6)
	var h := 25.0
	ci.draw_line(c, c + Vector2(0, -h), Color(0.2, 0.27, 0.27), 1.9)
	ci.draw_line(c + Vector2(-0.45, 0), c + Vector2(-0.45, -h), Color(0.5, 0.6, 0.6), 0.6)
	ci.draw_circle(c + Vector2(0, -h), 1.3, Color(0.3, 0.38, 0.38))
	if vertical:
		ci.draw_line(c + Vector2(-OFF, -h + 3), c + Vector2(OFF, -h + 3), Color(0.24, 0.31, 0.31), 1.1)
	else:
		ci.draw_line(c + Vector2(0, -h + 3) + Vector2(0, -OFF), c + Vector2(0, -h + 3) + Vector2(0, OFF), Color(0.24, 0.31, 0.31), 1.1)


static func person(ci: CanvasItem, b: Vector2, sd: int) -> void:
	var cols := [Color(0.85, 0.3, 0.28), Color(0.25, 0.5, 0.8), Color(0.95, 0.75, 0.25), Color(0.35, 0.62, 0.4), Color(0.6, 0.4, 0.72), Color(0.92, 0.92, 0.94)]
	var skin: Color = [Color(0.96, 0.8, 0.66), Color(0.75, 0.55, 0.4), Color(0.55, 0.38, 0.27)][sd % 3]
	var hair: Color = [Color(0.2, 0.14, 0.1), Color(0.5, 0.32, 0.15), Color(0.1, 0.1, 0.12), Color(0.8, 0.62, 0.3)][sd % 4]
	_blob(ci, b + Vector2(1.0, 0.4), 1.9, 0.3)
	ci.draw_line(b + Vector2(-0.8, 0), b + Vector2(-0.7, -2.6), Color(0.2, 0.22, 0.32), 1.1)
	ci.draw_line(b + Vector2(0.8, 0), b + Vector2(0.7, -2.6), Color(0.17, 0.19, 0.28), 1.1)
	Icons.rrp(ci, Rect2(b + Vector2(-1.9, -6.4), Vector2(3.8, 4.4)), cols[sd % 6], 1.0)
	ci.draw_circle(b + Vector2(0, -7.8), 1.7, skin)
	ci.draw_circle(b + Vector2(0, -8.4), 1.5, hair)


## A white box on a pole with an orange stripe; f = -1 looks left, 1 right.
static func camera(ci: CanvasItem, b: Vector2, f: float) -> void:
	_blob(ci, b + Vector2(3, 0.8), 3.6)
	ci.draw_rect(Rect2(b + Vector2(-2.6, -1.4), Vector2(5.2, 2.6)), Color(0.4, 0.41, 0.45))
	ci.draw_line(b, b + Vector2(0, -19), Color(0.28, 0.3, 0.35), 2.4)
	ci.draw_line(b + Vector2(-0.5, 0), b + Vector2(-0.5, -19), Color(0.62, 0.65, 0.7), 0.8)
	camera_box(ci, b + Vector2(f * 1.5, -21.5), f)


## Where the pole of a speed camera stands on its road cell: [offset from the middle, 0 = looks right, 1 = looks left].
static func camera_spot(sim, i: int) -> Array:
	var up: int = sim.step_cell(i, 3)
	var down: int = sim.step_cell(i, 2)
	if (up >= 0 and sim.road[up] > 0) or (down >= 0 and sim.road[down] > 0):
		return [Vector2(15, 13.5), 1]
	if down >= 0 and sim.rail[down] > 0:
		return [Vector2(12, -14.5), 1]
	return [Vector2(-15, 13.5), 0]


static func camera_box(ci: CanvasItem, q: Vector2, f: float) -> void:
	Icons.rr(ci, Rect2(q + Vector2(-7.2, -4.4), Vector2(14.4, 9.6)), Color(0.42, 0.44, 0.48), 2.4)
	Icons.rr(ci, Rect2(q + Vector2(-7.2, -5.0), Vector2(14.4, 8.8)), Color(0.97, 0.97, 0.98), 2.4)
	ci.draw_rect(Rect2(q + Vector2(-7.2, 0.8), Vector2(14.4, 1.7)), Color(1.0, 0.72, 0.1))
	Icons.rr(ci, Rect2(q + Vector2(-8.4, -6.4), Vector2(16.8, 2.4)), Color(0.3, 0.33, 0.4), 1.1)
	ci.draw_rect(Rect2(q + Vector2(-f * 4.6 - 1.6, -3.0), Vector2(3.2, 2.6)), Color(0.15, 0.18, 0.24))
	var lens := q + Vector2(f * 3.2, -1.2)
	ci.draw_circle(lens, 2.5, Color(0.06, 0.07, 0.1))
	ci.draw_circle(lens, 1.8, Color(0.16, 0.3, 0.5))
	ci.draw_circle(lens + Vector2(-0.6, -0.6), 0.65, Color(0.85, 0.95, 1.0))


## One of the twelve slices a tram section is built of, from the skirt (0) to the edge of the roof (11), seen from above.
static func slice(ci: CanvasItem, middle: bool, z: int) -> void:
	var l: float = Tram.CARS[1 if middle else 0]
	var cut := 1.0 if middle else 3.4
	var col := CREAM.darkened(0.16)
	var glass := z >= 5 and z <= 9
	if z < 1:
		col = Color(0.13, 0.13, 0.15)
	elif z < 5:
		col = body.darkened(0.3 - z * 0.035)
	elif glass:
		col = Color(0.12, 0.19, 0.27).lightened((z - 5) * 0.03)
	Icons.rrp(ci, Rect2(-l * 0.5, -WIDE * 0.5, l, WIDE), col, cut)
	if glass:                            # window posts
		var n := 3 if middle else 4
		for q in n + 1:
			ci.draw_rect(Rect2(-l * 0.5 + 3.0 + q * (l - 6.0) / n - 0.6, -WIDE * 0.5, 1.2, WIDE), CREAM.darkened(0.2))
	elif z >= 1 and z < 5:               # doors
		for u in ([0.0] if middle else [-4.0, 4.0]):
			ci.draw_rect(Rect2(u - 2.6, -WIDE * 0.5, 5.2, WIDE), Color(0.16, 0.22, 0.3))
			ci.draw_rect(Rect2(u - 0.3, -WIDE * 0.5, 0.6, WIDE), CREAM.darkened(0.1))


## k: 0 front section, 1 middle, 2 rear
static func roof(ci: CanvasItem, k: int) -> void:
	var l: float = Tram.CARS[k]
	var cut := 1.0 if k == 1 else 3.4
	Icons.rrp(ci, Rect2(-l * 0.5, -WIDE * 0.5, l, WIDE), CREAM.darkened(0.12), cut)
	Icons.rrp(ci, Rect2(-l * 0.5 + 0.6, -WIDE * 0.5 + 0.7, l - 1.2, WIDE - 1.4), CREAM, cut)
	ci.draw_rect(Rect2(-l * 0.5 + 2.6, -WIDE * 0.5 + 0.7, l - 5.2, 1.5), body)
	ci.draw_rect(Rect2(-l * 0.5 + 2.6, WIDE * 0.5 - 2.2, l - 5.2, 1.5), body)
	if k == 1:
		ci.draw_rect(Rect2(-5.5, -3.0, 11.0, 6.0), Color(0.55, 0.57, 0.6))
		ci.draw_rect(Rect2(-5.5, -3.0, 11.0, 1.2), Color(0.72, 0.74, 0.77))
		return
	var f := 1.0 if k == 0 else -1.0     # windscreen, colour cap, lights, air conditioner
	ci.draw_colored_polygon(PackedVector2Array([Vector2(f * (l * 0.5 - 0.4), -3.4), Vector2(f * (l * 0.5 - 0.4), 3.4), Vector2(f * (l * 0.5 - 3.2), 5.6), Vector2(f * (l * 0.5 - 4.4), 5.0), Vector2(f * (l * 0.5 - 4.4), -5.0), Vector2(f * (l * 0.5 - 3.2), -5.6)]), Color(0.1, 0.16, 0.23))
	ci.draw_line(Vector2(f * (l * 0.5 - 1.6), -3.6), Vector2(f * (l * 0.5 - 1.6), 0.6), Color(0.7, 0.86, 0.96, 0.8), 0.8)
	ci.draw_rect(Rect2(f * (l * 0.5 - 7.4) - 1.4, -WIDE * 0.5 + 0.7, 2.8, WIDE - 1.4), body)
	for sy in [-4.4, 4.4]:
		ci.draw_circle(Vector2(f * (l * 0.5 + 0.1), sy), 1.1, Color(1, 0.96, 0.75) if k == 0 else Color(1, 0.2, 0.15))
	ci.draw_rect(Rect2(-5.0 - f * 2.0, -3.2, 10.0, 6.4), Color(0.62, 0.64, 0.66))
	ci.draw_rect(Rect2(-5.0 - f * 2.0, -3.2, 10.0, 2.6), Color(0.76, 0.78, 0.8))
	for q in 4:
		ci.draw_line(Vector2(-3.8 - f * 2.0 + q * 2.4, -2.6), Vector2(-3.8 - f * 2.0 + q * 2.4, 2.6), Color(0, 0, 0, 0.28), 0.6)


# ------------------------------------------------------------------ live, out of the sprite bank
## `at` tells where a point so many px behind the nose is.
static func tram(ci: CanvasItem, at: Callable) -> void:
	var secs: Array = []
	var back := 0.0
	for k in 3:
		var a: Vector2 = at.call(back)
		var b: Vector2 = at.call(back + Tram.CARS[k])
		secs.append([(a + b) * 0.5, (a - b).angle(), k])
		back += Tram.CARS[k] + Tram.JOINT
	for g in secs:
		S.tram_part(ci, S.TRAM_SHADOW, g[0] + Vector2(5.5, 6.5), g[1], Color(1, 1, 1, 0.13))
		S.tram_part(ci, S.TRAM_SHADOW, g[0] + Vector2(3.6, 4.4), g[1], Color(1, 1, 1, 0.2))
	for q in [[0, 28.0], [1, 51.0]]:     # bellows
		var m: Vector2 = at.call(q[1])
		var an: float = (secs[q[0]][0] - secs[q[0] + 1][0]).angle()
		for z in 9:
			S.tram_part(ci, S.TRAM_BELLOWS, m + Vector2(0, 3.0 - z), an, Color(0.13, 0.13, 0.15).lightened(0.012 * z))
	secs.sort_custom(func(x, y): return x[0].y < y[0].y)
	for g in secs:
		var c: Vector2 = g[0]
		var k: int = g[2]
		for z in 12:
			S.tram_part(ci, (12 if k == 1 else 0) + z, c + Vector2(0, 4.0 - z), g[1])
		var r := c + Vector2(0, -8.0)
		S.tram_part(ci, S.TRAM_ROOF + k, r, g[1])
		if k == 1:                       # pantograph
			var ax := Vector2.from_angle(g[1])
			var pr := ax.orthogonal()
			var top := r + Vector2(0, -6.0) + ax * 1.5
			for q in [-2.0, 2.0]:
				var knee: Vector2 = r + Vector2(0, -3.0) - ax * 3.0 + pr * q * 0.8
				S.seg(ci, r + ax * 3.5 + pr * q, knee, Color(0.2, 0.21, 0.24), 0.9)
				S.seg(ci, knee, top + pr * q, Color(0.28, 0.29, 0.33), 0.9)
			S.seg(ci, top - pr * 4.4, top + pr * 4.4, Color(0.12, 0.12, 0.14), 1.3)
		elif k == 0:
			for sy in [-4.4, 4.4]:
				S.glow(ci, c + Vector2(Tram.CARS[0] * 0.5 + 1.5, sy).rotated(g[1]) + Vector2(0, 1), 6.5, Color(1, 0.94, 0.7, 0.4))


## One section of a tram on its own (0 front, 1 middle, 2 rear), `lift` px above the ground: on the lorry or on the hook.
static func section(ci: CanvasItem, k: int, pos: Vector2, angle: float, lift := 0.0) -> void:
	S.tram_part(ci, S.TRAM_SHADOW, pos + Vector2(4.0, 5.0) + Vector2(0.5, 0.45) * lift, angle, Color(1, 1, 1, 0.24))
	var c := pos - Vector2(0, lift)
	for z in 12:
		S.tram_part(ci, (12 if k == 1 else 0) + z, c + Vector2(0, 4.0 - z), angle)
	S.tram_part(ci, S.TRAM_ROOF + k, c + Vector2(0, -8.0), angle)


## A planned piece of track.
static func blueprint(ci: CanvasItem, sim, build, x: int, y: int, alpha: float, short: bool) -> void:
	var base := Color(1.0, 0.3, 0.25) if short else Color(0.1, 0.62, 0.45)
	_plan_track(ci, sim, build, x, y, Color(base.r, base.g, base.b, alpha), Color(1, 1, 1, minf(1.0, alpha + 0.2)), 15.0)


## Ballast, sleepers and the first rails: the crew is at it.
static func works(ci: CanvasItem, sim, build, x: int, y: int, rails := true) -> void:
	var c := ctr(Vector2i(x, y))
	S.fill(ci, Rect2(c - Vector2(H, H), Vector2(C, C)), Color(0.5, 0.48, 0.46))
	for k in 12:
		S.dot(ci, c + Vector2(Art.hash2(x, y, 700 + k) - 0.5, Art.hash2(x, y, 720 + k) - 0.5) * 34.0, 1.3, Color(0.66, 0.64, 0.6) if k % 2 == 0 else Color(0.36, 0.35, 0.34))
	for s in sides(sim, Vector2i(x, y), build):
		var n: Vector2 = DV[s]
		var t := Vector2(absf(n.y), absf(n.x))
		for k in 3:
			for off in [-OFF, OFF]:
				var m: Vector2 = c + n * (3.5 + k * 6.3) + t * off
				S.fill(ci, Rect2(m - t * 6.4 - n.abs() * 1.4, t * 12.8 + n.abs() * 2.8), Color(0.42, 0.3, 0.2))
	if rails:
		_plan_track(ci, sim, build, x, y, Color(0, 0, 0, 0), Color(0.75, 0.77, 0.8), 15.0)


static func _plan_track(ci: CanvasItem, sim, build, x: int, y: int, fill: Color, steel: Color, half: float) -> void:
	var c := ctr(Vector2i(x, y))
	var cn := sides(sim, Vector2i(x, y), build)
	if fill.a > 0.0:
		S.fill(ci, Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), fill)
	for s in cn:
		var n: Vector2 = DV[s]
		var t := Vector2(absf(n.y), absf(n.x))
		var a := c + n * half
		var b := c + n * H
		if fill.a > 0.0:
			S.fill(ci, Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)) - t * half, n.abs() * (H - half) + t * half * 2.0), fill)
	if cn[0] == (cn[1] + 2) % 4:
		var n: Vector2 = DV[cn[0]]
		var t := Vector2(absf(n.y), absf(n.x))
		for off in [-OFF - GAUGE, -OFF + GAUGE, OFF - GAUGE, OFF + GAUGE]:
			S.line(ci, c - n * H + t * off, c + n * H + t * off, steel, 1.5)
	else:
		var k0: Vector2 = c + (DV[cn[0]] + DV[cn[1]]) * H
		var va: Vector2 = -(DV[cn[1]] as Vector2)
		var an: float = va.angle_to(-(DV[cn[0]] as Vector2))
		for off in [-OFF - GAUGE, -OFF + GAUGE, OFF - GAUGE, OFF + GAUGE]:
			for k in 5:
				S.seg(ci, k0 + va.rotated(an * k / 5.0) * (H + off), k0 + va.rotated(an * (k + 1) / 5.0) * (H + off), steel, 1.5)


## A house asks for a station: `v` = time left (0..1), the ring turns red when `late`; `done` = a tram stops nearby now.
static func bubble(ci: CanvasItem, c: Vector2, v: float, late: bool, done: bool) -> void:
	S.dot(ci, c + Vector2(1, 1.6), 10.4, Color(0, 0, 0, 0.3))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-4.6, 8.0), c + Vector2(4.6, 8.0), c + Vector2(0, 15.0)]), Color.WHITE)
	S.dot(ci, c, 10.2, Color.WHITE)
	S.ring(ci, c, 8.9, 1.9, Color(0.84, 0.87, 0.9))
	S.arc(ci, c, 10.2, 1.0 if done else v, Color(0.97, 0.3, 0.22) if late and not done else Color(0.25, 0.8, 0.42))
	S.dot(ci, c, 7.5, Color.WHITE)
	S.icon(ci, "tram_blue", c + Vector2(0, 0.3), 5.4)
	if done:
		S.dot(ci, c + Vector2(8, -7), 5.2, Color.WHITE)
		S.dot(ci, c + Vector2(8, -7), 4.4, Color(0.2, 0.72, 0.38))
		S.icon(ci, "check", c + Vector2(8, -7), 3.0)
