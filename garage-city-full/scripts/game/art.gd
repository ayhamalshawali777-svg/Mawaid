extends RefCounted
## Shared top-down art helpers (cars, houses, garages, trees, rocks) so the game, menu and help screens look alike.

const D = preload("res://scripts/core/data.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Tr = preload("res://scripts/systems/i18n.gd")

const HOUSE_ROOFS := [Color(0.82, 0.32, 0.2), Color(0.28, 0.42, 0.72), Color(0.6, 0.36, 0.2), Color(0.32, 0.6, 0.38), Color(0.62, 0.32, 0.58)]
const HOUSE_WALLS := [Color(0.93, 0.86, 0.74), Color(0.88, 0.9, 0.92), Color(0.95, 0.9, 0.8), Color(0.9, 0.88, 0.8), Color(0.92, 0.86, 0.9)]


## Deterministic pseudo random value in [0,1) from integer coordinates.
static func hash2(x: int, y: int, salt: int = 0) -> float:
	var h: int = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65536.0


static var _glow_tex: GradientTexture2D = null


## Soft radial light (white centre fading to transparent) drawn tinted with `col`; much nicer than a flat disc.
static func glow(ci: CanvasItem, c: Vector2, radius: float, col: Color) -> void:
	if _glow_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0)])
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 128
		_glow_tex.height = 128
	ci.draw_texture_rect(_glow_tex, Rect2(c - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, col)


static func shadow_rect(ci: CanvasItem, r: Rect2, off: Vector2 = Vector2(4, 5), alpha: float = 0.28, radius: float = 6.0) -> void:
	Icons.rr(ci, Rect2(r.position + off, r.size), Color(0, 0, 0, alpha), radius)


## Top-down car. `kind` = service type (-1 = plain): 0 pickup, 3 van, 5 ambulance, others sedans / hatchbacks.
static func car(ci: CanvasItem, pos: Vector2, angle: float, col: Color, em: bool = false, t: float = 0.0, crashed: bool = false, kind: int = -1) -> void:
	# soft contact shadow (world space offset, rotated body)
	ci.draw_set_transform(pos + Vector2(2.8, 4.0), angle, Vector2.ONE)
	Icons.rrp(ci, Rect2(-11.5, -6.5, 23, 13), Color(0, 0, 0, 0.16), 4.0)
	Icons.rrp(ci, Rect2(-10.5, -5.6, 21, 11.2), Color(0, 0, 0, 0.2), 3.5)
	# side walls: a darker copy of the body just below it, so the car has volume in the tilted view
	ci.draw_set_transform(pos + Vector2(0, 2.8), angle, Vector2.ONE)
	Icons.rrp(ci, Rect2(-11.0, -6.0, 22, 12), (col.darkened(0.7) if not crashed else Color(0.1, 0.08, 0.08)), 3.2)
	ci.draw_set_transform(pos, angle, Vector2.ONE)
	var body := col.darkened(0.45) if crashed else col
	var dark := body.darkened(0.3)
	var lite := body.lightened(0.3)
	# wheels with a rim
	var tyre := Color(0.06, 0.06, 0.08)
	for wx in [-7.4, 5.2]:
		for wy in [-7.4, 5.2]:
			ci.draw_rect(Rect2(wx, wy, 4.8, 2.3), tyre)
			ci.draw_rect(Rect2(wx + 1.2, wy + 0.5, 2.4, 1.3), Color(0.55, 0.57, 0.62))
	# main body: rounded block, darker flanks, light top
	var x0 := -11.0
	var len := 22.0
	if kind == 3 or kind == 5:
		x0 = -11.4
		len = 22.8
	Icons.rrp(ci, Rect2(x0, -6.0, len, 12.0), dark, 3.2)
	Icons.rrp(ci, Rect2(x0 + 0.6, -5.4, len - 1.2, 10.8), body, 3.0)
	Icons.rrp(ci, Rect2(x0 + 1.2, -5.0, len - 2.4, 4.2), lite.lerp(body, 0.55), 2.6)
	ci.draw_line(Vector2(x0 + 2.0, -4.6), Vector2(x0 + len - 3.0, -4.6), Color(1, 1, 1, 0.28), 0.9)
	# bumpers
	ci.draw_rect(Rect2(x0 + len - 0.8, -4.6, 1.2, 9.2), Color(0.18, 0.19, 0.22))
	ci.draw_rect(Rect2(x0 - 0.4, -4.4, 1.2, 8.8), Color(0.18, 0.19, 0.22))
	var glass := Color(0.12, 0.2, 0.3) if not crashed else Color(0.12, 0.15, 0.2)
	var glass_hi := Color(0.55, 0.75, 0.9) if not crashed else Color(0.25, 0.32, 0.4)
	match kind:
		0:   # pickup: cabin forward, open bed at the back
			ci.draw_rect(Rect2(-10.2, -4.4, 8.4, 8.8), Color(0.1, 0.11, 0.14))
			ci.draw_rect(Rect2(-9.6, -3.9, 7.2, 7.8), body.darkened(0.45))
			for bx in [-8.4, -6.4, -4.4]:
				ci.draw_line(Vector2(bx, -3.7), Vector2(bx, 3.7), Color(1, 1, 1, 0.1), 0.8)
			Icons.rrp(ci, Rect2(-1.2, -4.8, 6.2, 9.6), body.lightened(0.08), 1.6)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(5.0, -4.4), Vector2(7.6, -3.2), Vector2(7.6, 3.2), Vector2(5.0, 4.4)]), glass_hi)
		3:   # van: long box roof
			Icons.rrp(ci, Rect2(-10.0, -5.0, 15.5, 10.0), body.lightened(0.12), 1.8)
			ci.draw_line(Vector2(-9.0, -4.0), Vector2(4.0, -4.0), Color(1, 1, 1, 0.3), 0.9)
			ci.draw_line(Vector2(-2.0, -4.8), Vector2(-2.0, 4.8), dark, 0.8)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(5.5, -4.6), Vector2(8.2, -3.4), Vector2(8.2, 3.4), Vector2(5.5, 4.6)]), glass_hi)
		5:   # ambulance
			Icons.rrp(ci, Rect2(-10.0, -5.0, 15.5, 10.0), Color(0.96, 0.96, 0.98), 1.8)
			ci.draw_rect(Rect2(-6.5, -1.0, 6.0, 2.0), Color(0.88, 0.12, 0.12))
			ci.draw_rect(Rect2(-4.5, -3.0, 2.0, 6.0), Color(0.88, 0.12, 0.12))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(5.5, -4.6), Vector2(8.2, -3.4), Vector2(8.2, 3.4), Vector2(5.5, 4.6)]), glass_hi)
		2:   # sleek EV: long glass roof
			ci.draw_rect(Rect2(-7.4, -3.9, 1.6, 7.8), glass)
			Icons.rrp(ci, Rect2(-6.0, -4.3, 9.0, 8.6), glass.lerp(body, 0.35), 2.4)
			ci.draw_line(Vector2(-5.0, -3.2), Vector2(2.0, -3.2), Color(1, 1, 1, 0.32), 0.9)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(3.0, -4.2), Vector2(7.2, -3.0), Vector2(7.2, 3.0), Vector2(3.0, 4.2)]), glass_hi)
			ci.draw_circle(Vector2(-9.2, 0), 1.1, Color(0.4, 1.0, 0.6, 0.9))
		_:   # sedan / hatchback
			ci.draw_rect(Rect2(-7.4, -3.9, 1.8, 7.8), glass)
			Icons.rrp(ci, Rect2(-5.6, -4.3, 8.6, 8.6), body.lightened(0.1), 1.8)
			ci.draw_line(Vector2(-4.6, -3.4), Vector2(1.8, -3.4), Color(1, 1, 1, 0.3), 0.9)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(3.0, -4.2), Vector2(6.9, -3.0), Vector2(6.9, 3.0), Vector2(3.0, 4.2)]), glass_hi)
	# windshield glint, pillars and mirrors
	ci.draw_line(Vector2(3.6, -3.4), Vector2(6.4, -2.4), Color(1, 1, 1, 0.6), 1.0)
	ci.draw_rect(Rect2(5.2, -6.6, 1.8, 1.4), dark)
	ci.draw_rect(Rect2(5.2, 5.2, 1.8, 1.4), dark)
	if not crashed:
		# lights with a little glow
		ci.draw_rect(Rect2(x0 + len - 1.4, -5.0, 1.8, 2.4), Color(1.0, 0.97, 0.75))
		ci.draw_rect(Rect2(x0 + len - 1.4, 2.6, 1.8, 2.4), Color(1.0, 0.97, 0.75))
		ci.draw_rect(Rect2(x0 - 0.5, -5.0, 1.5, 2.0), Color(0.95, 0.12, 0.1))
		ci.draw_rect(Rect2(x0 - 0.5, 3.0, 1.5, 2.0), Color(0.95, 0.12, 0.1))
	else:
		ci.draw_line(Vector2(-3, -4), Vector2(2, 1), Color(0.1, 0.1, 0.12, 0.8), 1.2)
		ci.draw_line(Vector2(2, 1), Vector2(0, 4.6), Color(0.1, 0.1, 0.12, 0.8), 1.0)
	if em and not crashed:
		var fl := int(t * 8.0) % 2 == 0
		ci.draw_rect(Rect2(-3.5, -4.4, 3.0, 4.2), Color(1, 0.1, 0.1) if fl else Color(0.2, 0.3, 1.0))
		ci.draw_rect(Rect2(-3.5, 0.2, 3.0, 4.2), Color(0.2, 0.3, 1.0) if fl else Color(1, 0.1, 0.1))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ------------------------------------------------------------------ houses
const WALL_COLS := [Color(0.93, 0.86, 0.74), Color(0.88, 0.9, 0.92), Color(0.95, 0.9, 0.8), Color(0.86, 0.8, 0.7), Color(0.92, 0.86, 0.9)]
const TILE_ROOFS := [Color(0.76, 0.32, 0.2), Color(0.72, 0.4, 0.22), Color(0.66, 0.28, 0.2), Color(0.8, 0.45, 0.25), Color(0.6, 0.3, 0.22)]
const CABIN_ROOFS := [Color(0.5, 0.33, 0.2), Color(0.62, 0.4, 0.2), Color(0.42, 0.3, 0.2), Color(0.55, 0.3, 0.18), Color(0.7, 0.46, 0.24)]
const ADOBE := [Color(0.9, 0.78, 0.58), Color(0.86, 0.68, 0.5), Color(0.94, 0.84, 0.66), Color(0.82, 0.62, 0.46), Color(0.92, 0.8, 0.62)]


static func sd_of(v: int) -> int:
	return v * 3 + 17


static func _shingles(ci: CanvasItem, r: Rect2, col: Color, rows: int, vertical: bool = false) -> void:
	# rows of shingle ticks give the roof its texture
	for k in rows:
		var f: float = (float(k) + 0.5) / float(rows)
		if vertical:
			var xx: float = r.position.x + r.size.x * f
			ci.draw_line(Vector2(xx, r.position.y), Vector2(xx, r.end.y), col.darkened(0.2), 0.9)
		else:
			var yy: float = r.position.y + r.size.y * f
			ci.draw_line(Vector2(r.position.x, yy), Vector2(r.end.x, yy), col.darkened(0.2), 0.9)
			var off: float = 0.0 if k % 2 == 0 else 2.0
			var xx2: float = r.position.x + 2.0 + off
			while xx2 < r.end.x - 1.0:
				ci.draw_line(Vector2(xx2, yy), Vector2(xx2, yy - r.size.y / float(rows)), col.darkened(0.12), 0.7)
				xx2 += 4.0


static func _chimney(ci: CanvasItem, p: Vector2, snow: bool) -> void:
	ci.draw_rect(Rect2(p + Vector2(1.5, 2.0), Vector2(5, 5)), Color(0, 0, 0, 0.3))
	ci.draw_rect(Rect2(p, Vector2(5, 5)), Color(0.5, 0.28, 0.24))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(3, 3)), Color(0.12, 0.1, 0.1))
	ci.draw_line(p + Vector2(0, 0.5), p + Vector2(5, 0.5), Color(1, 1, 1, 0.25), 1.0)
	if snow:
		ci.draw_rect(Rect2(p + Vector2(-0.5, -0.8), Vector2(6, 2.2)), Color(0.96, 0.98, 1.0))


static func _window(ci: CanvasItem, r: Rect2, shutters: bool = false, wall: Color = Color.WHITE, curtain: Color = Color(0, 0, 0, 0)) -> void:
	ci.draw_rect(Rect2(r.position - Vector2(1, 1), r.size + Vector2(2, 2)), wall.darkened(0.28))         # reveal
	# glass: sky at the top fading to the dark room below, with a diagonal glare
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([Color(0.66, 0.84, 0.95), Color(0.6, 0.8, 0.93), Color(0.16, 0.24, 0.34), Color(0.16, 0.24, 0.34)]))
	ci.draw_colored_polygon(PackedVector2Array([r.position + Vector2(r.size.x * 0.12, 0), r.position + Vector2(r.size.x * 0.55, 0), r.position + Vector2(r.size.x * 0.2, r.size.y), r.position + Vector2(0, r.size.y), r.position + Vector2(0, r.size.y * 0.4)]), Color(1, 1, 1, 0.26))
	# frame: cross mullions
	ci.draw_line(Vector2(r.position.x + r.size.x * 0.5, r.position.y), Vector2(r.position.x + r.size.x * 0.5, r.end.y), wall.lightened(0.3), 0.9)
	ci.draw_line(Vector2(r.position.x, r.position.y + r.size.y * 0.5), Vector2(r.end.x, r.position.y + r.size.y * 0.5), wall.lightened(0.3), 0.9)
	ci.draw_rect(r, wall.lightened(0.25), false, 0.8)
	ci.draw_rect(Rect2(r.position.x - 1.5, r.end.y, r.size.x + 3, 1.5), wall.lightened(0.35))               # sill
	ci.draw_rect(Rect2(r.position.x - 1.0, r.end.y + 1.5, r.size.x + 2, 1.0), Color(0, 0, 0, 0.22))          # its shadow
	if curtain.a > 0.0:
		ci.draw_colored_polygon(PackedVector2Array([r.position, r.position + Vector2(2.2, 0), r.position + Vector2(1.2, r.size.y), r.position + Vector2(0, r.size.y)]), curtain)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(r.end.x, r.position.y), Vector2(r.end.x - 2.2, r.position.y), Vector2(r.end.x - 1.2, r.end.y), Vector2(r.end.x, r.end.y)]), curtain)
	if shutters:
		for sx in [r.position.x - 2.8, r.end.x + 0.8]:
			ci.draw_rect(Rect2(sx, r.position.y - 0.4, 2.0, r.size.y + 0.8), Color(0.25, 0.4, 0.3))
			for q in 3:
				ci.draw_line(Vector2(sx, r.position.y + 0.8 + float(q) * r.size.y * 0.3), Vector2(sx + 2.0, r.position.y + 0.8 + float(q) * r.size.y * 0.3), Color(0, 0, 0, 0.3), 0.6)


static func _door(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_rect(Rect2(r.position - Vector2(1, 1), r.size + Vector2(2, 1)), col.darkened(0.45))
	ci.draw_rect(r, col)
	ci.draw_rect(Rect2(r.position.x + 0.8, r.position.y + 0.8, r.size.x - 1.6, 2.6), col.lightened(0.25))
	ci.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 4.0, r.size.x - 2.0, 2.2), col.darkened(0.22))
	ci.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 7.0, r.size.x - 2.0, maxf(r.size.y - 8.0, 1.0)), col.darkened(0.14))
	ci.draw_rect(Rect2(r.position.x + 1.3, r.position.y + 1.2, r.size.x - 2.6, 2.4), Color(0.7, 0.85, 0.95, 0.9))     # glazed top light
	ci.draw_circle(Vector2(r.end.x - 1.3, r.position.y + r.size.y * 0.55), 0.7, Color(0.95, 0.85, 0.4))
	ci.draw_rect(Rect2(r.position.x - 1.5, r.end.y, r.size.x + 3.0, 1.2), Color(0.72, 0.72, 0.7))                      # doorstep


## House seen from a tilted camera: lawn on the ground, a front wall with door and windows, a pitched roof above.
static func house(ci: CanvasItem, x0: float, y0: float, cell: float, seed_i: int, lit: bool = false, theme: String = "meadow") -> void:
	var si: int = seed_i % 5
	var sj: int = (seed_i / 5) % 8
	var sk: int = (seed_i / 40) % 6
	var plot := Rect2(x0 + 1.5, y0 + 1.5, cell - 3.0, cell - 3.0)
	match theme:
		"desert":
			Icons.rr(ci, plot, Color(0.86, 0.74, 0.5, 0.75), 6)
		"snow":
			Icons.rr(ci, plot, Color(0.93, 0.96, 1.0, 0.85), 6)
		"oldtown":
			Icons.rr(ci, plot, Color(0.62, 0.6, 0.56, 0.85), 4)
			for k in 4:
				var gx: float = plot.position.x + 3.0 + float(k) * 8.0
				ci.draw_line(Vector2(gx, plot.position.y + 1), Vector2(gx, plot.end.y - 1), Color(0, 0, 0, 0.07), 1.0)
		"autumn":
			Icons.rr(ci, plot, Color(0.55, 0.46, 0.2, 0.7), 6)
		_:
			Icons.rr(ci, plot, Color(0.3, 0.55, 0.24, 0.55), 6)
	# footprint: wall base x0+5..x0+33, front edge at y0+32
	var wx: float = x0 + 3.5
	var ww: float = cell - 7.0
	var fy: float = y0 + cell - 5.0
	var wh: float = 16.0
	var snow: bool = theme == "snow"
	# cast shadow on the ground (to the lower right)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(wx + 2, fy), Vector2(wx + ww + 1, fy), Vector2(wx + ww + 8, fy + 4), Vector2(wx + 9, fy + 4)]), Color(0, 0, 0, 0.3))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(wx + ww, fy - wh), Vector2(wx + ww + 7, fy - wh + 6), Vector2(wx + ww + 8, fy + 4), Vector2(wx + ww, fy)]), Color(0, 0, 0, 0.22))
	var wall: Color = WALL_COLS[si]
	match theme:
		"desert":
			wall = ADOBE[si]
			wh = 17.0
		"oldtown":
			wall = Color(0.7, 0.55, 0.45) if si % 2 == 0 else Color(0.82, 0.77, 0.68)
			wh = 18.0
		"autumn":
			wall = Color(0.62, 0.42, 0.26).lerp(CABIN_ROOFS[si], 0.3)
	var wy: float = fy - wh
	# front wall
	ci.draw_rect(Rect2(wx, wy, ww, wh), wall)
	ci.draw_rect(Rect2(wx, wy, ww, wh * 0.4), wall.lightened(0.05))
	ci.draw_rect(Rect2(wx, fy - 2.5, ww, 2.5), wall.darkened(0.3))      # plinth
	ci.draw_line(Vector2(wx, fy), Vector2(wx + ww, fy), Color(0, 0, 0, 0.45), 1.0)
	if theme == "meadow":
		for k in 5:
			ci.draw_line(Vector2(wx, wy + 3.0 + float(k) * 2.8), Vector2(wx + ww, wy + 3.0 + float(k) * 2.8), wall.darkened(0.08), 0.7)
	ci.draw_rect(Rect2(wx, wy, 1.4, wh), wall.darkened(0.14))
	ci.draw_rect(Rect2(wx + ww - 1.4, wy, 1.4, wh), wall.darkened(0.14))
	if theme == "autumn":
		for k in 5:
			ci.draw_line(Vector2(wx, wy + 2.5 + float(k) * 2.6), Vector2(wx + ww, wy + 2.5 + float(k) * 2.6), wall.darkened(0.25), 0.9)
	elif theme == "oldtown":
		for k in 9:
			var by: float = wy + 1.0 + float(k) * 2.0
			ci.draw_line(Vector2(wx, by), Vector2(wx + ww, by), wall.lightened(0.16), 0.6)
			var bxx: float = wx + (0.0 if k % 2 == 0 else 2.0)
			while bxx < wx + ww:
				ci.draw_line(Vector2(bxx, by), Vector2(bxx, by + 2.0), wall.lightened(0.12), 0.5)
				bxx += 4.0
	elif theme == "desert":
		for k in 22:
			ci.draw_rect(Rect2(wx + hash2(sd_of(seed_i), k, 331) * ww, wy + hash2(sd_of(seed_i), k, 332) * wh, 1.2, 1.2), Color(0, 0, 0, 0.07))
	# door + windows (the windows are at the same spots the night glow uses)
	var shut: bool = theme == "oldtown" or (theme == "meadow" and si % 2 == 0)
	var dcol: Color = [Color(0.55, 0.3, 0.2), Color(0.25, 0.4, 0.55), Color(0.35, 0.5, 0.3), Color(0.6, 0.45, 0.2), Color(0.5, 0.25, 0.4)][si]
	var curt: Color = [Color(0.95, 0.92, 0.85, 0.9), Color(0.85, 0.45, 0.45, 0.85), Color(0.5, 0.65, 0.85, 0.85), Color(0, 0, 0, 0), Color(0.9, 0.8, 0.4, 0.85), Color(0, 0, 0, 0)][sk]
	_window(ci, Rect2(x0 + 8, fy - 12.0, 7, 6), shut, wall, curt)
	_window(ci, Rect2(x0 + 23, fy - 12.0, 7, 6), shut, wall, curt)
	_door(ci, Rect2(x0 + 16.0, fy - 9.5, 6, 9.5), dcol)
	# stone path from the door to the pavement + porch light
	for k in 3:
		ci.draw_rect(Rect2(x0 + 16.4 + float(k % 2) * 0.5, fy + 0.4 + float(k) * 1.3, 5.2, 1.1), Color(0.78, 0.75, 0.68))
	ci.draw_circle(Vector2(x0 + 23.2, fy - 7.0), 0.9, Color(1.0, 0.92, 0.6))
	# wall props, chosen per house so the street does not look copy-pasted
	if theme != "desert":
		if sj % 2 == 0:
			# small porch roof over the door
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 14.0, fy - 10.5), Vector2(x0 + 19.0, fy - 14.5), Vector2(x0 + 24.0, fy - 10.5)]), HOUSE_ROOFS[(si + 2) % 5].darkened(0.1) if theme != "snow" else Color(0.93, 0.96, 1.0))
			ci.draw_rect(Rect2(x0 + 14.2, fy - 10.5, 9.6, 1.0), Color(0, 0, 0, 0.3))
		if sj % 3 == 1:
			# flower boxes under the windows
			for fx in [x0 + 8.0, x0 + 23.0]:
				ci.draw_rect(Rect2(fx - 0.5, fy - 5.6, 8, 1.8), Color(0.45, 0.3, 0.2))
				for q in 4:
					ci.draw_circle(Vector2(fx + 0.8 + float(q) * 1.9, fy - 6.1), 0.9, [Color(1, 0.4, 0.5), Color(1, 0.85, 0.3), Color(0.9, 0.5, 1.0), Color(1, 1, 1)][(q + si) % 4] if theme != "snow" else Color(0.85, 0.9, 0.95))
	match sk:
		0:   # bicycle leaning on the wall
			if theme != "desert":
				ci.draw_arc(Vector2(x0 + 5.5, fy - 2.4), 2.3, 0, TAU, 10, Color(0.1, 0.1, 0.12), 0.9)
				ci.draw_arc(Vector2(x0 + 11.5, fy - 2.4), 2.3, 0, TAU, 10, Color(0.1, 0.1, 0.12), 0.9)
				ci.draw_polyline(PackedVector2Array([Vector2(x0 + 5.5, fy - 2.4), Vector2(x0 + 8.0, fy - 5.0), Vector2(x0 + 11.5, fy - 2.4)]), Color(0.85, 0.2, 0.2), 0.9)
		1:   # wheelie bins
			ci.draw_rect(Rect2(x0 + 4.5, fy - 5.5, 3.2, 5.5), Color(0.25, 0.5, 0.3))
			ci.draw_rect(Rect2(x0 + 4.2, fy - 6.0, 3.8, 1.2), Color(0.2, 0.4, 0.25))
			ci.draw_rect(Rect2(x0 + 8.6, fy - 5.5, 3.2, 5.5), Color(0.25, 0.35, 0.6))
			ci.draw_rect(Rect2(x0 + 8.3, fy - 6.0, 3.8, 1.2), Color(0.2, 0.28, 0.5))
		2:   # potted plants flanking the door
			for px in [x0 + 14.2, x0 + 23.4]:
				ci.draw_rect(Rect2(px - 1.2, fy - 3.0, 2.4, 3.0), Color(0.75, 0.4, 0.25))
				ci.draw_circle(Vector2(px, fy - 4.2), 2.0, Color(0.22, 0.5, 0.22) if theme != "snow" else Color(0.85, 0.9, 0.95))
		3:   # air-conditioning unit
			ci.draw_rect(Rect2(x0 + cell - 10.0, fy - 5.0, 6.5, 5.0), Color(0.78, 0.8, 0.84))
			ci.draw_circle(Vector2(x0 + cell - 6.75, fy - 2.5), 1.9, Color(0.35, 0.37, 0.42))
			ci.draw_line(Vector2(x0 + cell - 8.6, fy - 2.5), Vector2(x0 + cell - 4.9, fy - 2.5), Color(0.6, 0.62, 0.66), 0.7)
		4:   # garden gnome and a flower pot
			ci.draw_rect(Rect2(x0 + 6.0, fy - 2.6, 1.8, 2.6), Color(0.3, 0.4, 0.8))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 5.8, fy - 2.6), Vector2(x0 + 6.9, fy - 6.2), Vector2(x0 + 8.0, fy - 2.6)]), Color(0.85, 0.15, 0.15))
		_:
			pass
	# drainpipe + gutter
	ci.draw_line(Vector2(wx + 1.0, wy + 1.0), Vector2(wx + 1.0, fy - 1.0), Color(0.55, 0.57, 0.6), 1.0)
	# roof
	var rc: Color = HOUSE_ROOFS[si]
	match theme:
		"autumn":
			rc = CABIN_ROOFS[si]
		"oldtown":
			rc = TILE_ROOFS[si]
	if theme == "desert":
		# flat roof with a parapet, a water tank and a striped awning over the door
		var top := Rect2(wx - 1.5, wy - 8.0, ww + 3.0, 8.0)
		ci.draw_rect(Rect2(top.position + Vector2(0, 8.0), Vector2(top.size.x, 1.8)), wall.darkened(0.4))
		ci.draw_rect(top, wall.lightened(0.12))
		ci.draw_rect(top.grow(-1.8), wall.darkened(0.04))
		ci.draw_rect(Rect2(top.position, Vector2(top.size.x, 1.5)), wall.lightened(0.3))
		if si % 2 == 0:
			ci.draw_rect(Rect2(top.end.x - 11, top.position.y - 3, 7, 7), Color(0.72, 0.76, 0.8))
			ci.draw_rect(Rect2(top.end.x - 11, top.position.y - 3, 7, 2), Color(0.9, 0.93, 0.96))
		else:
			Icons.rr(ci, Rect2(top.position.x + 5, top.position.y + 1.5, 9, 5), Color(0.2, 0.3, 0.55), 1)
			ci.draw_line(Vector2(top.position.x + 5, top.position.y + 4), Vector2(top.position.x + 14, top.position.y + 4), Color(0.5, 0.6, 0.85), 0.8)
		for k in 4:
			ci.draw_rect(Rect2(x0 + 15 + k * 2.0, fy - 10.0, 2.0, 2.2), Color(0.2, 0.55, 0.7) if k % 2 == 0 else Color(0.96, 0.95, 0.9))
	else:
		var ov := 2.5
		var ey: float = wy + 1.5                      # front eave line
		var ridge: float = ey - 12.0
		var back: float = ridge - 7.0
		var rx0: float = wx - ov
		var rx1: float = wx + ww + ov
		# back slope (tilted away, seen from above): lighter
		ci.draw_colored_polygon(PackedVector2Array([Vector2(rx0 + 2, back), Vector2(rx1 - 2, back), Vector2(rx1, ridge), Vector2(rx0, ridge)]), rc.lightened(0.14))
		# front slope: facing us, the main colour
		ci.draw_polygon(PackedVector2Array([Vector2(rx0, ridge), Vector2(rx1, ridge), Vector2(rx1 + 1.0, ey + 1.5), Vector2(rx0 - 1.0, ey + 1.5)]), PackedColorArray([rc.lightened(0.1), rc.lightened(0.1), rc.darkened(0.14), rc.darkened(0.14)]))
		# roofing texture
		if theme == "oldtown":
			for k in 3:
				var ty: float = ridge + 2.5 + float(k) * 3.6
				var xx: float = rx0 + (0.0 if k % 2 == 0 else 2.0)
				while xx < rx1 - 2:
					ci.draw_arc(Vector2(xx + 2.0, ty), 2.0, 0.0, PI, 5, rc.darkened(0.3), 0.8)
					xx += 4.0
		else:
			for k in 4:
				var ty2: float = ridge + 2.2 + float(k) * 2.7
				ci.draw_line(Vector2(rx0 + 1, ty2), Vector2(rx1 - 1, ty2), rc.darkened(0.2), 0.9)
			var tx: float = rx0 + 3.0
			var kk := 0
			while tx < rx1 - 1.0:
				ci.draw_line(Vector2(tx, ridge + 1), Vector2(tx, ey + 1), rc.darkened(0.1), 0.6)
				tx += 5.0 + float(kk % 2)
				kk += 1
		# individual shingles / tiles: each a slightly different tone, plus a streak of moss and the odd missing-looking dark one
		if theme != "oldtown":
			for kr in 4:
				var sy2: float = ridge + 1.2 + float(kr) * 2.7
				var sx2: float = rx0 + 1.0 + (0.0 if kr % 2 == 0 else 2.5)
				var kq := 0
				while sx2 < rx1 - 3.0:
					var tn: float = hash2(si * 31 + kr, kq, 340 + sj)
					ci.draw_rect(Rect2(sx2, sy2, 4.6, 2.5), Color(1, 1, 1, 0.07) if tn > 0.6 else (Color(0, 0, 0, 0.1) if tn < 0.28 else Color(0, 0, 0, 0)))
					sx2 += 5.0
					kq += 1
		ci.draw_line(Vector2(rx0 + 1, ridge), Vector2(rx1 - 1, ridge), rc.lightened(0.5), 1.6)         # ridge cap
		ci.draw_line(Vector2(rx0 + 1, ridge + 1.3), Vector2(rx1 - 1, ridge + 1.3), Color(0, 0, 0, 0.18), 0.9)
		ci.draw_line(Vector2(rx0 - 1.0, ey + 1.5), Vector2(rx1 + 1.0, ey + 1.5), rc.darkened(0.45), 1.6)  # eave edge
		ci.draw_rect(Rect2(rx0, ey + 2.2, rx1 - rx0, 2.0), Color(0, 0, 0, 0.25))                         # shadow of the eave on the wall
		# chimney on the back slope
		ci.draw_rect(Rect2(rx1 - 12, back - 3.0, 5, 10), Color(0.5, 0.28, 0.24))
		ci.draw_rect(Rect2(rx1 - 12, back - 3.0, 5, 2.4), Color(0.7, 0.45, 0.4))
		ci.draw_rect(Rect2(rx1 - 12 + 4.0, back - 1.0, 1.0, 8.0), Color(0, 0, 0, 0.2))
		# dormer window on the front slope
		if si % 2 == 1 and theme != "oldtown":
			ci.draw_rect(Rect2(x0 + 14.5, ridge + 3.0, 9, 6.5), Color(0.95, 0.92, 0.84))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 13.5, ridge + 3.2), Vector2(x0 + 19.0, ridge - 1.8), Vector2(x0 + 24.5, ridge + 3.2)]), rc.darkened(0.15))
			ci.draw_rect(Rect2(x0 + 16.5, ridge + 4.8, 5, 3.4), Color(0.32, 0.48, 0.62))
		if not snow:
			match sj:
				1:   # solar panels on the front slope
					for q in 2:
						var sx: float = rx0 + 4.0 + float(q) * 9.5
						if si % 2 == 1 and q == 1:
							continue
						ci.draw_rect(Rect2(sx, ridge + 2.6, 8.5, 6.0), Color(0.12, 0.2, 0.42))
						ci.draw_rect(Rect2(sx, ridge + 2.6, 8.5, 6.0), Color(0.7, 0.75, 0.8), false, 0.7)
						ci.draw_line(Vector2(sx + 4.25, ridge + 2.6), Vector2(sx + 4.25, ridge + 8.6), Color(0.5, 0.6, 0.85, 0.7), 0.6)
						ci.draw_line(Vector2(sx, ridge + 5.6), Vector2(sx + 8.5, ridge + 5.6), Color(0.5, 0.6, 0.85, 0.7), 0.6)
				2:   # satellite dish
					ci.draw_circle(Vector2(rx0 + 9.0, back + 3.0), 3.4, Color(0.55, 0.58, 0.62))
					ci.draw_circle(Vector2(rx0 + 8.5, back + 2.6), 2.8, Color(0.9, 0.92, 0.95))
					ci.draw_line(Vector2(rx0 + 9.0, back + 3.0), Vector2(rx0 + 11.2, back + 0.6), Color(0.3, 0.32, 0.36), 0.8)
				3:   # TV aerial
					ci.draw_line(Vector2(rx0 + 9.0, back + 4.0), Vector2(rx0 + 9.0, back - 6.0), Color(0.3, 0.32, 0.36), 1.0)
					for q in 3:
						ci.draw_line(Vector2(rx0 + 6.0, back - 1.0 - float(q) * 2.4), Vector2(rx0 + 12.0, back - 1.0 - float(q) * 2.4), Color(0.3, 0.32, 0.36), 0.8)
				4:   # skylight
					if si % 2 == 0:
						ci.draw_rect(Rect2(x0 + 8.0, ridge + 3.0, 6, 4.5), Color(0.25, 0.3, 0.38))
						ci.draw_rect(Rect2(x0 + 8.7, ridge + 3.7, 4.6, 3.1), Color(0.6, 0.8, 0.92))
		if snow:
			ci.draw_colored_polygon(PackedVector2Array([Vector2(rx0 + 2, back), Vector2(rx1 - 2, back), Vector2(rx1, ridge), Vector2(rx0, ridge)]), Color(0.97, 0.98, 1.0, 0.96))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(rx0 + 0.5, ridge), Vector2(rx1 - 0.5, ridge), Vector2(rx1 + 0.5, ey - 1.0), Vector2(rx0 - 0.5, ey - 1.0)]), Color(0.93, 0.96, 1.0, 0.95))
			ci.draw_line(Vector2(rx0, ey - 1.0), Vector2(rx1, ey - 1.0), Color(0.72, 0.82, 0.94), 1.2)
			ci.draw_rect(Rect2(rx1 - 12.5, back - 4.0, 6, 2.4), Color(0.97, 0.98, 1.0))
	# white picket fence along the front of the plot (with a gap for the garden path)
	if theme != "desert" and sj % 3 != 0:
		var fcol := Color(0.94, 0.94, 0.9) if theme != "oldtown" else Color(0.3, 0.32, 0.36)
		var fyy: float = y0 + cell - 5.2
		ci.draw_line(Vector2(x0 + 3.0, fyy + 1.2), Vector2(x0 + 15.0, fyy + 1.2), fcol.darkened(0.2), 0.8)
		ci.draw_line(Vector2(x0 + 23.0, fyy + 1.2), Vector2(x0 + cell - 3.0, fyy + 1.2), fcol.darkened(0.2), 0.8)
		var fxx: float = x0 + 3.0
		while fxx < x0 + cell - 3.0:
			if fxx < x0 + 15.0 or fxx > x0 + 22.5:
				ci.draw_rect(Rect2(fxx + 0.6, fyy + 0.2, 1.1, 3.8), Color(0, 0, 0, 0.2))
				ci.draw_rect(Rect2(fxx, fyy, 1.1, 3.8), fcol)
			fxx += 2.4
	# garden bits in front: bushes and flowers
	var bush := Color(0.2, 0.45, 0.2)
	if theme == "snow":
		bush = Color(0.85, 0.9, 0.95)
	elif theme == "desert":
		bush = Color(0.4, 0.5, 0.22)
	elif theme == "autumn":
		bush = Color(0.7, 0.4, 0.12)
	for bp in [Vector2(x0 + 6.5, fy + 0.5), Vector2(x0 + cell - 6.5, fy + 0.5)]:
		ci.draw_circle(bp + Vector2(0, 0.8), 3.2, bush.darkened(0.3))
		ci.draw_circle(bp, 2.8, bush)
		ci.draw_circle(bp + Vector2(-0.8, -0.9), 1.2, bush.lightened(0.25))
	if theme == "meadow":
		var fc: Color = [Color(1, 0.4, 0.5), Color(1, 0.85, 0.3), Color(0.8, 0.5, 1.0), Color(1, 1, 1), Color(1, 0.55, 0.2)][si]
		for k in 4:
			ci.draw_circle(Vector2(x0 + 12.0 + float(k) * 4.5, fy + 2.6), 1.0, fc)
	if lit:
		ci.draw_rect(Rect2(x0 + 8, y0 + 21, 7, 6), Color(1.0, 0.85, 0.4))
		ci.draw_rect(Rect2(x0 + 23, y0 + 21, 7, 6), Color(1.0, 0.85, 0.4))


## Garage seen from a tilted camera: a roofed building whose front fascia carries the sign, and an asphalt forecourt in front of it.
static func garage(ci: CanvasItem, x0: float, y0: float, w: float, tcol: Color, type: int, font: Font, theme: String = "meadow") -> void:
	var slab := Rect2(x0 + 1, y0 + 1, w - 4, w - 4)
	shadow_rect(ci, slab, Vector2(5, 6), 0.34, 8.0)
	Icons.rr(ci, slab, Color(0.64, 0.65, 0.68), 8)                 # kerb
	Icons.rr(ci, slab.grow(-2.0), Color(0.19, 0.2, 0.25), 7)       # asphalt
	for k in 16:
		var gx: float = slab.position.x + 5.0 + hash2(int(x0), int(y0), 200 + k) * (slab.size.x - 10.0)
		var gy: float = slab.position.y + 40.0 + hash2(int(x0), int(y0), 230 + k) * (slab.size.y - 46.0)
		ci.draw_rect(Rect2(gx, gy, 2, 2), Color(1, 1, 1, 0.05))
	ci.draw_line(Vector2(slab.position.x + 5, slab.end.y - 5), Vector2(slab.end.x - 5, slab.end.y - 5), Color(1.0, 0.86, 0.3, 0.55), 1.2)
	# building: roof top face (seen from above) + front fascia with the sign
	var bx: float = x0 + 4.0
	var bw: float = w - 10.0
	var roof := Rect2(bx - 1.0, y0 + 2.0, bw + 2.0, 13.0)
	var fas := Rect2(bx, y0 + 15.0, bw, 21.0)
	# shadow of the building falling on the forecourt
	ci.draw_rect(Rect2(bx + 2, fas.end.y, bw, 5.0), Color(0, 0, 0, 0.42))
	ci.draw_rect(Rect2(bx + 2, fas.end.y + 5.0, bw, 3.0), Color(0, 0, 0, 0.2))
	# pillars
	for px in [bx + 1.5, bx + bw - 5.5]:
		ci.draw_rect(Rect2(px, fas.end.y - 1.0, 4, 8), Color(0.62, 0.64, 0.68))
		ci.draw_rect(Rect2(px + 2.8, fas.end.y - 1.0, 1.2, 8), Color(0.4, 0.42, 0.46))
	# roof top face: corrugated metal
	Icons.rr(ci, roof, tcol.lightened(0.18), 3)
	Icons.rr(ci, Rect2(roof.position.x + 1.5, roof.position.y + 1.5, roof.size.x - 3, roof.size.y - 3), tcol.lightened(0.05), 2)
	var nrib: int = int(roof.size.x / 5.0)
	for k in nrib:
		var rx: float = roof.position.x + 3.0 + float(k) * (roof.size.x - 6.0) / float(nrib - 1)
		ci.draw_line(Vector2(rx, roof.position.y + 2.5), Vector2(rx, roof.end.y - 1.5), Color(0, 0, 0, 0.14), 1.0)
		ci.draw_line(Vector2(rx + 1.0, roof.position.y + 2.5), Vector2(rx + 1.0, roof.end.y - 1.5), Color(1, 1, 1, 0.16), 1.0)
	match type:
		D.T_CHARGE:
			for k in 4:
				ci.draw_rect(Rect2(roof.end.x - 34 + k * 8, roof.position.y + 3, 7, 7), Color(0.12, 0.22, 0.45))
				ci.draw_line(Vector2(roof.end.x - 30.5 + k * 8, roof.position.y + 3), Vector2(roof.end.x - 30.5 + k * 8, roof.position.y + 10), Color(0.45, 0.65, 0.95, 0.8), 0.8)
		D.T_WASH:
			for k in 4:
				ci.draw_circle(Vector2(roof.end.x - 30 + k * 8, roof.position.y + 6 + (k % 2) * 2.5), 2.4, Color(1, 1, 1, 0.6))
		D.T_FUEL:
			ci.draw_rect(Rect2(roof.end.x - 26, roof.position.y + 3.5, 18, 6), Color(0.78, 0.8, 0.84))
			ci.draw_rect(Rect2(roof.end.x - 26, roof.position.y + 3.5, 18, 1.8), Color(1, 1, 1, 0.5))
		_:
			ci.draw_circle(Vector2(roof.end.x - 14, roof.position.y + 6.5), 3.4, Color(0.72, 0.74, 0.78))
			ci.draw_circle(Vector2(roof.end.x - 14, roof.position.y + 6.5), 1.8, Color(0.35, 0.37, 0.42))
	if theme == "snow":
		Icons.rr(ci, Rect2(roof.position.x, roof.position.y, roof.size.x, roof.size.y - 2), Color(0.97, 0.98, 1.0, 0.93), 3)
		ci.draw_line(Vector2(roof.position.x + 2, roof.end.y - 1), Vector2(roof.end.x - 2, roof.end.y - 1), Color(0.75, 0.84, 0.95), 1.4)
	# roof furniture: air-con boxes, vents, flag pole
	for q in 2:
		var ax: float = roof.position.x + 6.0 + float(q) * 9.0
		ci.draw_rect(Rect2(ax, roof.position.y + 3.0, 7, 6), Color(0.78, 0.8, 0.84))
		ci.draw_rect(Rect2(ax, roof.position.y + 3.0, 7, 1.6), Color(1, 1, 1, 0.5))
		ci.draw_circle(Vector2(ax + 3.5, roof.position.y + 6.4), 1.8, Color(0.3, 0.32, 0.36))
	var fpx: float = roof.end.x - 5.0
	ci.draw_line(Vector2(fpx, roof.position.y + 9.0), Vector2(fpx, roof.position.y - 9.0), Color(0.6, 0.62, 0.66), 1.2)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(fpx, roof.position.y - 9.0), Vector2(fpx + 9.0, roof.position.y - 7.0), Vector2(fpx, roof.position.y - 3.0)]), tcol.lightened(0.35))
	ci.draw_circle(Vector2(fpx, roof.position.y - 9.5), 1.1, Color(1.0, 0.85, 0.3))
	# front fascia: sign
	ci.draw_rect(Rect2(fas.position.x, fas.position.y + 2, fas.size.x, fas.size.y), tcol.darkened(0.45))
	Icons.rr(ci, fas, tcol, 2)
	ci.draw_rect(Rect2(fas.position.x, fas.position.y, fas.size.x, 2.4), tcol.lightened(0.45))          # roof edge
	ci.draw_rect(Rect2(fas.position.x, fas.position.y + 2.4, fas.size.x, 4.0), tcol.lightened(0.15))
	ci.draw_rect(Rect2(fas.position.x, fas.end.y - 2.2, fas.size.x, 2.2), tcol.darkened(0.35))           # lower trim
	var nl: int = int(fas.size.x / 11.0)
	for k in nl:
		var lx: float = fas.position.x + 6.0 + float(k) * (fas.size.x - 12.0) / float(maxi(nl - 1, 1))
		ci.draw_circle(Vector2(lx, fas.end.y - 1.1), 1.0, Color(1.0, 0.97, 0.8))
	var dark := Color(0.1, 0.12, 0.18)
	var ink := dark if (type == D.T_ER or type == D.T_WASH) else Color.WHITE
	Icons.draw(ci, "t%d" % type, Vector2(fas.position.x + 14, fas.position.y + 11.5), 9.0, Color(0.9, 0.12, 0.12) if type == D.T_ER else ink)
	ci.draw_string(font, Vector2(fas.position.x + 26, fas.position.y + 18.5), Tr.t("short.%d" % type), HORIZONTAL_ALIGNMENT_CENTER, fas.size.x - 30, 18, ink)
	for cp in [Vector2(slab.position.x + 5, slab.end.y - 7), Vector2(slab.end.x - 5, slab.end.y - 7)]:
		ci.draw_circle(cp + Vector2(0, 1), 2.6, Color(0, 0, 0, 0.3))
		ci.draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -4.5), cp + Vector2(-2.6, 1.5), cp + Vector2(2.6, 1.5)]), Color(1.0, 0.5, 0.1))
		ci.draw_line(cp + Vector2(-1.4, -1), cp + Vector2(1.4, -1), Color(1, 1, 1, 0.9), 1.0)


# ------------------------------------------------------------------ trees
const AUTUMN_LEAVES := [Color(0.85, 0.4, 0.1), Color(0.78, 0.2, 0.12), Color(0.92, 0.68, 0.15), Color(0.7, 0.45, 0.1), Color(0.55, 0.5, 0.15)]


## A realistic leafy crown: many overlapping lobes sorted back-to-front, lit from the upper left,
## with a dark underside, tiny leaf clusters and a few bright sun-catching leaves.
static func _broad_crown(ci: CanvasItem, c: Vector2, r: float, col: Color, seed_f: float, sd: int, spread: float) -> void:
	# deep shadow core + the soft shade the crown throws on its own trunk
	ci.draw_circle(c + Vector2(0, r * 0.06), r * 0.98, col.darkened(0.5))
	var lobes: Array = []
	for k in 26:
		var a: float = hash2(sd, k, 201) * TAU
		var d: float = sqrt(hash2(sd, k, 202)) * r * 0.62 * spread
		lobes.append(Vector3(c.x + cos(a) * d * 1.08, c.y + sin(a) * d * 0.84, 0.36 + hash2(sd, k, 203) * 0.2))
	lobes.sort_custom(func(p: Vector3, q: Vector3) -> bool: return p.y < q.y)
	for k in lobes.size():
		var l: Vector3 = lobes[k]
		var p := Vector2(l.x, l.y)
		var lr: float = l.z * r
		var lit: float = clampf(0.6 + (c.y - p.y) / (r * 1.5) - (p.x - c.x) / (r * 3.0), 0.0, 1.0)
		var cc: Color = Color.from_hsv(fposmod(col.h - 0.012 + lit * 0.03, 1.0), clampf(col.s * (1.12 - 0.22 * lit), 0.0, 1.0), clampf(col.v * (0.58 + 0.72 * lit), 0.0, 1.0))
		ci.draw_circle(p + Vector2(r * 0.05, r * 0.09), lr, cc.darkened(0.38))
		ci.draw_circle(p, lr, cc)
		for q in 9:
			var lp: Vector2 = p + Vector2((hash2(sd, k * 11 + q, 204) - 0.5) * lr * 1.5, (hash2(sd, k * 11 + q, 205) - 0.5) * lr * 1.3)
			var bright: bool = hash2(sd, k * 11 + q, 206) > 0.45
			ci.draw_circle(lp, r * (0.045 + hash2(sd, k, 207) * 0.03), Color.from_hsv(cc.h, cc.s * 0.9, minf(cc.v * 1.3, 1.0)) if bright else Color.from_hsv(cc.h, minf(cc.s * 1.1, 1.0), cc.v * 0.62))
	# a few leaves catching the sun on the upper left rim
	for k in 7:
		var ra: float = PI + 0.25 + hash2(sd, k, 208) * 1.5
		ci.draw_circle(c + Vector2(cos(ra), sin(ra)) * r * (0.62 + hash2(sd, k, 209) * 0.25), r * 0.06, col.lightened(0.5))


## Which kind of plant to draw for a theme / random value: "broad", "conifer", "palm", "cactus", "shrub", "bare", "bush".
static func tree_kind(theme: String, f: float) -> String:
	match theme:
		"autumn":
			return "broad" if f < 0.45 else ("birch" if f < 0.6 else ("conifer" if f < 0.72 else ("bare" if f < 0.84 else "bush")))
		"oldtown":
			return "broad" if f < 0.5 else ("blossom" if f < 0.66 else ("birch" if f < 0.78 else "bush"))
		"desert":
			return "palm" if f < 0.4 else ("cactus" if f < 0.68 else "shrub")
		"snow":
			return "conifer" if f < 0.6 else ("birch" if f < 0.7 else ("bare" if f < 0.85 else "bush"))
		_:
			return "broad" if f < 0.5 else ("blossom" if f < 0.6 else ("birch" if f < 0.72 else ("conifer" if f < 0.86 else "bush")))


static func _lobes(ci: CanvasItem, c: Vector2, ring: float, lr: float, n: int, col: Color, phase: float, vary: float, sd: int) -> void:
	for k in n:
		var a: float = phase + TAU * float(k) / float(n)
		var v: float = (hash2(sd, k, 7) - 0.5) * vary
		var cc := Color(clampf(col.r + v, 0, 1), clampf(col.g + v * 1.2, 0, 1), clampf(col.b + v * 0.6, 0, 1))
		ci.draw_circle(c + Vector2(cos(a), sin(a)) * ring, lr * (0.9 + hash2(sd, k, 9) * 0.25), cc)


## Star-shaped polygon drawn as a triangle fan (robust: never fails triangulation).
static func _star_fill(ci: CanvasItem, c: Vector2, r: float, n: int, inner: float, rot: float, col: Color) -> void:
	var m: int = n * 2
	for k in m:
		var a0: float = rot + PI * float(k) / float(n)
		var a1: float = rot + PI * float(k + 1) / float(n)
		var r0: float = r if k % 2 == 0 else r * inner
		var r1: float = r if (k + 1) % 2 == 0 else r * inner
		ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a0), sin(a0)) * r0, c + Vector2(cos(a1), sin(a1)) * r1]), col)


## Little details around the foot of a plant: grass tufts, fallen leaves / petals, mushrooms, snow drifts, pebbles.
static func _ground_cover(ci: CanvasItem, base: Vector2, r: float, theme: String, kind: String, sd: int) -> void:
	if kind == "cactus" or kind == "palm":
		for k in 3:
			var p := base + Vector2((hash2(sd, k, 31) - 0.5) * r * 1.6, (hash2(sd, k, 32) - 0.2) * 4.0)
			ci.draw_circle(p, 1.0, Color(0.5, 0.4, 0.3, 0.8))
		return
	if theme == "snow":
		ci.draw_set_transform(base + Vector2(0, 1.5), 0.0, Vector2(1.0, 0.4))
		ci.draw_circle(Vector2.ZERO, r * 0.7, Color(0.96, 0.98, 1.0, 0.9))
		ci.draw_circle(Vector2(-r * 0.2, -r * 0.1), r * 0.4, Color(1, 1, 1, 0.9))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var gcol := Color(0.2, 0.42, 0.18) if theme != "autumn" else Color(0.5, 0.45, 0.18)
	for k in 7:
		var gp := base + Vector2((hash2(sd, k, 41) - 0.5) * r * 1.5, (hash2(sd, k, 42) - 0.3) * 4.5)
		ci.draw_line(gp, gp + Vector2(-1.0, -3.2), gcol, 0.9)
		ci.draw_line(gp, gp + Vector2(0.9, -3.6), gcol.lightened(0.15), 0.9)
		ci.draw_line(gp, gp + Vector2(2.0, -2.6), gcol.darkened(0.1), 0.9)
	if theme == "autumn":
		for k in 6:
			var lp := base + Vector2((hash2(sd, k, 51) - 0.5) * r * 2.0, (hash2(sd, k, 52) - 0.2) * 6.0)
			ci.draw_circle(lp, 1.3, AUTUMN_LEAVES[(sd + k) % 5])
	elif kind == "blossom":
		for k in 8:
			var pp := base + Vector2((hash2(sd, k, 61) - 0.5) * r * 2.2, (hash2(sd, k, 62) - 0.2) * 7.0)
			ci.draw_circle(pp, 0.9, Color(1.0, 0.8, 0.88, 0.95))
	elif hash2(sd, 3, 71) > 0.88:
		var mp := base + Vector2(r * 0.5, 2.0)
		ci.draw_rect(Rect2(mp + Vector2(-0.5, -1.5), Vector2(1.0, 2.0)), Color(0.92, 0.88, 0.78))
		ci.draw_circle(mp + Vector2(0, -1.7), 1.6, Color(0.8, 0.25, 0.2))
		ci.draw_circle(mp + Vector2(-0.5, -2.1), 0.45, Color.WHITE)
	elif hash2(sd, 4, 72) > 0.5:
		ci.draw_circle(base + Vector2(-r * 0.6, 1.5), 1.7, Color(0.5, 0.52, 0.55))
		ci.draw_circle(base + Vector2(-r * 0.6 - 0.4, 1.1), 1.0, Color(0.7, 0.72, 0.75))


static func _trunk(ci: CanvasItem, base: Vector2, h: float, w: float, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.75, 0), base + Vector2(-w * 0.5, -h), base + Vector2(w * 0.5, -h), base + Vector2(w * 0.75, 0)]), col.darkened(0.15))
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.75, 0), base + Vector2(-w * 0.5, -h), base + Vector2(-w * 0.05, -h), base + Vector2(-w * 0.05, 0)]), col.lightened(0.1))
	ci.draw_line(base + Vector2(w * 0.2, -1), base + Vector2(w * 0.15, -h * 0.8), col.darkened(0.4), 0.8)
	ci.draw_line(base + Vector2(-w * 0.3, -2), base + Vector2(-w * 0.25, -h * 0.7), col.darkened(0.3), 0.7)
	for k in 3:
		var yy: float = -h * (0.25 + 0.25 * float(k))
		ci.draw_line(base + Vector2(-w * 0.45, yy), base + Vector2(-w * 0.1, yy + 0.6), col.darkened(0.35), 0.7)
	# root flare
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 1.3, 0.8), base + Vector2(-w * 0.55, -2.4), base + Vector2(w * 0.55, -2.4), base + Vector2(w * 1.3, 0.8)]), col.darkened(0.1))


## A plant seen from the tilted camera. `base` is where it touches the ground; trunk and crown rise above it.
static func tree(ci: CanvasItem, base: Vector2, r: float, seed_f: float, theme: String = "meadow", kind: String = "") -> void:
	if kind == "":
		kind = tree_kind(theme, seed_f)
	var sd: int = int(seed_f * 9973.0) + 11
	var bark := Color(0.38, 0.26, 0.16)
	var shw := 1.0
	if kind == "bush" or kind == "shrub":
		shw = 0.6
	# ground shadow: wide soft ellipse thrown to the lower right
	ci.draw_set_transform(base + Vector2(r * 0.5, r * 0.05), 0.0, Vector2(1.25, 0.5))
	ci.draw_circle(Vector2.ZERO, r * 1.05 * shw, Color(0, 0, 0, 0.14))
	ci.draw_circle(Vector2.ZERO, r * 0.8 * shw, Color(0, 0, 0, 0.2))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_ground_cover(ci, base, r, theme, kind, sd)
	match kind:
		"birch":
			var bw := Color(0.9, 0.9, 0.86)
			var th5: float = r * 1.0
			_trunk(ci, base, th5, r * 0.26, bw)
			for k in 5:
				var ky: float = base.y - 2.0 - float(k) * th5 * 0.18
				ci.draw_line(Vector2(base.x - r * 0.12, ky), Vector2(base.x + r * 0.06, ky), Color(0.15, 0.15, 0.15), 1.0)
			var bleaf := Color(0.45 + seed_f * 0.1, 0.62, 0.25)
			match theme:
				"autumn":
					bleaf = Color(0.95, 0.78, 0.2)
				"snow":
					bleaf = Color(0.0, 0.0, 0.0, 0.0)
			var cb3 := base + Vector2(0, -th5 - r * 0.6)
			if bleaf.a > 0.0:
				ci.draw_set_transform(cb3, 0.0, Vector2(0.78, 1.15))
				ci.draw_circle(Vector2(0, r * 0.1), r * 0.9, bleaf.darkened(0.4))
				ci.draw_circle(Vector2(-r * 0.05, 0), r * 0.8, bleaf.darkened(0.15))
				ci.draw_circle(Vector2(-r * 0.2, -r * 0.2), r * 0.5, bleaf.lightened(0.08))
				ci.draw_circle(Vector2(-r * 0.3, -r * 0.35), r * 0.22, bleaf.lightened(0.3))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				for k in 12:
					var a4: float = hash2(sd, k, 81) * TAU
					var d4: float = hash2(sd, k, 82) * r * 0.7
					ci.draw_circle(cb3 + Vector2(cos(a4) * 0.78, sin(a4) * 1.15) * d4, r * 0.08, bleaf.lightened(0.3) if k % 2 == 0 else bleaf.darkened(0.35))
			else:
				for k in 5:
					var a5: float = -PI / 2.0 + (float(k) - 2.0) * 0.5
					var d5 := Vector2(cos(a5), sin(a5))
					ci.draw_line(base + Vector2(0, -th5), base + Vector2(0, -th5) + d5 * r * 1.2, Color(0.85, 0.85, 0.82), 1.4)
					ci.draw_circle(base + Vector2(0, -th5) + d5 * r * 0.7, 1.3, Color(1, 1, 1))
		"blossom":
			var pink := Color(0.98, 0.72 + seed_f * 0.1, 0.82)
			var th6: float = r * 0.8
			_trunk(ci, base, th6, r * 0.3, Color(0.35, 0.24, 0.2))
			ci.draw_line(base + Vector2(-r * 0.2, -th6 * 0.6), base + Vector2(-r * 0.6, -th6 * 1.1), Color(0.35, 0.24, 0.2), 1.6)
			var cc2 := base + Vector2(0, -th6 - r * 0.45)
			_broad_crown(ci, cc2, r, pink, seed_f, sd, 0.9)
			for k in 16:
				var a6: float = hash2(sd, k, 83) * TAU
				var d6: float = hash2(sd, k, 84) * r * 0.85
				ci.draw_circle(cc2 + Vector2(cos(a6), sin(a6)) * d6, r * 0.09, Color(1, 0.9, 0.94) if k % 2 == 0 else Color(0.85, 0.45, 0.6))
		"conifer":
			var gc := Color(0.1 + seed_f * 0.04, 0.32 + seed_f * 0.1, 0.18 + seed_f * 0.05)
			var snowy: bool = theme == "snow"
			if theme == "autumn":
				gc = Color(0.15, 0.34, 0.16)
			var th: float = r * 0.45
			_trunk(ci, base, th + 2.0, r * 0.3, bark)
			var tiers := 4
			var tier_h: float = r * 0.95
			for layer in tiers:
				var f: float = float(layer) / float(tiers - 1)
				var ty: float = base.y - th - float(layer) * r * 0.62       # bottom of this tier
				var hw: float = r * (0.98 - 0.58 * f)                       # half width
				var apex := Vector2(base.x, ty - tier_h)
				var lc := gc.lightened(0.05 * float(layer))
				ci.draw_colored_polygon(PackedVector2Array([apex, Vector2(base.x - hw, ty), Vector2(base.x + hw, ty)]), lc.darkened(0.2))
				ci.draw_colored_polygon(PackedVector2Array([apex, Vector2(base.x - hw, ty), Vector2(base.x + hw * 0.05, ty)]), lc.lightened(0.08))
				# a skirt of drooping branches along the tier's lower edge
				for k in 5:
					var sx: float = base.x - hw + hw * 2.0 * (float(k) + 0.5) / 5.0
					ci.draw_circle(Vector2(sx, ty), hw * 0.2, lc.darkened(0.25 if k % 2 == 0 else 0.12))
				# needle sprays drooping from both slopes of the tier
				for q in 9:
					var f2: float = (float(q) + 0.6) / 9.5
					var pl: Vector2 = apex.lerp(Vector2(base.x - hw, ty), f2)
					var pr: Vector2 = apex.lerp(Vector2(base.x + hw, ty), f2)
					ci.draw_line(pl, pl + Vector2(-1.6, 3.2), lc.darkened(0.3), 0.9)
					ci.draw_line(pr, pr + Vector2(1.6, 3.4), lc.darkened(0.5), 0.9)
					ci.draw_line(pl + Vector2(1.5, 1.5), pl + Vector2(0.4, 4.2), lc.lightened(0.25), 0.8)
				if snowy:
					ci.draw_colored_polygon(PackedVector2Array([apex, Vector2(base.x - hw * 0.62, ty - tier_h * 0.38), Vector2(base.x - hw * 0.25, ty - tier_h * 0.22), Vector2(base.x, ty - tier_h * 0.4), Vector2(base.x + hw * 0.3, ty - tier_h * 0.22), Vector2(base.x + hw * 0.62, ty - tier_h * 0.38)]), Color(0.96, 0.98, 1.0, 0.92))
		"palm":
			var pc := Color(0.2 + seed_f * 0.08, 0.5 + seed_f * 0.1, 0.2)
			var th2: float = r * 1.7
			var lean: float = (seed_f - 0.5) * r * 0.9
			var top := base + Vector2(lean, -th2)
			# curved, ringed trunk
			var prev := base
			for k in 7:
				var t: float = float(k + 1) / 7.0
				var pt := base.lerp(top, t) + Vector2(sin(t * PI) * -lean * 0.3, 0)
				ci.draw_line(prev, pt, Color(0.5, 0.36, 0.22) if k % 2 == 0 else Color(0.42, 0.3, 0.18), r * (0.3 - 0.1 * t))
				prev = pt
			# fronds arching out and down
			for k in 9:
				var a: float = TAU * float(k) / 9.0 + seed_f * 2.0
				var dir := Vector2(cos(a), sin(a) * 0.55)
				var tip: Vector2 = top + dir * r * 1.25 + Vector2(0, r * 0.35 * (1.0 if sin(a) > -0.2 else 0.0))
				var mid: Vector2 = top + dir * r * 0.7 + Vector2(0, -r * 0.4)
				var fc: Color = pc.darkened(0.2) if sin(a) < 0 else pc.lightened(0.05 + 0.04 * float(k % 3))
				ci.draw_polyline(PackedVector2Array([top, mid, tip]), fc, r * 0.28)
				ci.draw_polyline(PackedVector2Array([top, mid, tip]), fc.lightened(0.18), r * 0.09)
			ci.draw_circle(top + Vector2(0, 1), r * 0.2, Color(0.4, 0.28, 0.14))
			ci.draw_circle(top + Vector2(-1.5, 2.5), r * 0.12, Color(0.5, 0.34, 0.16))
			ci.draw_circle(top + Vector2(1.6, 2.8), r * 0.12, Color(0.5, 0.34, 0.16))
		"cactus":
			var cc := Color(0.24, 0.5, 0.3)
			var h: float = r * 1.5
			var w: float = r * 0.42
			var armh: float = h * 0.55
			var side: float = 1.0 if seed_f > 0.5 else -1.0
			# arm (behind the trunk), then the main column
			Icons.rr(ci, Rect2(base.x + side * w * 1.0 - w * 0.3, base.y - armh - w, w * 0.6, w + 2), cc.darkened(0.15), 2.5)
			Icons.rr(ci, Rect2(base.x + (0.0 if side > 0 else -w * 1.9), base.y - armh - 2, w * 1.9, w * 0.62), cc.darkened(0.15), 2.5)
			Icons.rr(ci, Rect2(base.x - w * 0.5, base.y - h, w, h), cc.darkened(0.2), w * 0.45)
			Icons.rr(ci, Rect2(base.x - w * 0.5, base.y - h, w * 0.65, h), cc, w * 0.4)
			for k in 3:
				ci.draw_line(Vector2(base.x - w * 0.15 + float(k) * w * 0.28, base.y - h + 3), Vector2(base.x - w * 0.15 + float(k) * w * 0.28, base.y - 2), cc.darkened(0.3), 0.8)
			for k in 5:
				ci.draw_circle(Vector2(base.x - w * 0.4 + float(k % 2) * w * 0.8, base.y - h + 4.0 + float(k) * h * 0.17), 0.7, Color(0.95, 0.9, 0.7))
			ci.draw_circle(Vector2(base.x, base.y - h - 0.5), w * 0.28, Color(0.95, 0.4, 0.6))
			ci.draw_circle(Vector2(base.x, base.y - h - 0.5), w * 0.12, Color(1, 0.85, 0.3))
		"shrub":
			var sc := Color(0.5 + seed_f * 0.1, 0.5, 0.26)
			var cb := base + Vector2(0, -r * 0.32)
			_lobes(ci, cb, r * 0.35, r * 0.38, 5, sc.darkened(0.25), seed_f * 4.0, 0.08, sd)
			_lobes(ci, cb + Vector2(-1, -2), r * 0.22, r * 0.32, 4, sc, seed_f * 3.0, 0.1, sd + 3)
			ci.draw_circle(cb + Vector2(-r * 0.2, -r * 0.3), r * 0.16, sc.lightened(0.3))
			for k in 4:
				ci.draw_line(base + Vector2((hash2(sd, k, 1) - 0.5) * r * 0.6, 0), base + Vector2((hash2(sd, k, 2) - 0.5) * r * 0.9, -r * 0.35), Color(0.4, 0.3, 0.18), 0.9)
		"bare":
			var bc := Color(0.32, 0.24, 0.18)
			var th3: float = r * 0.9
			_trunk(ci, base, th3, r * 0.34, bc.lightened(0.1))
			var fork := base + Vector2(0, -th3)
			for k in 5:
				var a: float = -PI / 2.0 + (float(k) - 2.0) * 0.55 + (hash2(sd, k, 3) - 0.5) * 0.3
				var d := Vector2(cos(a), sin(a))
				var e: Vector2 = fork + d * r * (1.05 - absf(float(k) - 2.0) * 0.12)
				ci.draw_line(fork, e, bc, 2.2)
				for sgn in [-0.7, 0.7]:
					var d2 := d.rotated(sgn)
					ci.draw_line(fork + d * r * 0.55, fork + d * r * 0.55 + d2 * r * 0.55, bc, 1.3)
					ci.draw_line(e, e + d2 * r * 0.35, bc, 1.0)
					if theme == "snow":
						ci.draw_circle(fork + d * r * 0.55 + d2 * r * 0.3, 1.4, Color(1, 1, 1, 0.9))
				if theme == "snow":
					ci.draw_circle(e, 1.5, Color(1, 1, 1, 0.9))
		"bush":
			var bg := Color(0.2 + seed_f * 0.05, 0.42, 0.2)
			if theme == "autumn":
				bg = AUTUMN_LEAVES[sd % 5].darkened(0.1)
			elif theme == "snow":
				bg = Color(0.82, 0.88, 0.95)
			var cb2 := base + Vector2(0, -r * 0.42)
			_lobes(ci, cb2, r * 0.32, r * 0.46, 5, bg.darkened(0.25), seed_f * 5.0, 0.06, sd)
			_lobes(ci, cb2 + Vector2(-1, -2), r * 0.2, r * 0.38, 4, bg, seed_f * 4.0, 0.08, sd + 5)
			ci.draw_circle(cb2 + Vector2(-r * 0.2, -r * 0.3), r * 0.2, bg.lightened(0.25))
			if theme == "meadow" and seed_f > 0.5:
				for k in 3:
					ci.draw_circle(cb2 + Vector2((hash2(sd, k, 1) - 0.5) * r, (hash2(sd, k, 2) - 0.5) * r * 0.6), 1.2, Color(1, 0.5, 0.6))
		_:
			# broadleaf: ringed trunk with a root flare, a big layered crown held above it
			var base_c := Color(0.22 + seed_f * 0.08, 0.46 + seed_f * 0.1, 0.18 + seed_f * 0.05)
			match theme:
				"autumn":
					base_c = AUTUMN_LEAVES[sd % 5]
				"oldtown":
					base_c = Color(0.26, 0.46, 0.26)
			var th4: float = r * 0.85
			_trunk(ci, base, th4, r * 0.3, bark)
			ci.draw_line(base + Vector2(-r * 0.2, -th4 * 0.55), base + Vector2(-r * 0.55, -th4 * 1.05), bark, 1.6)       # side branch
			ci.draw_line(base + Vector2(r * 0.15, -th4 * 0.6), base + Vector2(r * 0.5, -th4 * 1.1), bark.darkened(0.15), 1.6)
			var c := base + Vector2(0, -th4 - r * 0.45)
			# shade under the crown on the trunk
			ci.draw_set_transform(c + Vector2(0, r * 0.55), 0.0, Vector2(1.0, 0.45))
			ci.draw_circle(Vector2.ZERO, r * 0.8, Color(0, 0, 0, 0.22))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_broad_crown(ci, c, r, base_c, seed_f, sd, 1.0)
			# individual leaves along the rim, so the crown has a ragged outline
			for k in 14:
				var a7: float = hash2(sd, k, 85) * TAU
				var lp2 := c + Vector2(cos(a7), sin(a7)) * r * 0.93
				ci.draw_circle(lp2, r * 0.11, base_c.darkened(0.2) if sin(a7) > 0 else base_c.lightened(0.1))
			if theme == "meadow" and seed_f > 0.7:
				for k in 5:   # apples
					ci.draw_circle(c + Vector2((hash2(sd, k, 86) - 0.5) * r * 1.2, (hash2(sd, k, 87) - 0.3) * r), 1.3, Color(0.88, 0.15, 0.12))
			if theme == "autumn":
				for k in 4:
					ci.draw_circle(base + Vector2((hash2(sd, k, 88) - 0.5) * r * 1.8, 1.5 + hash2(sd, k, 89) * 3.0), 1.1, AUTUMN_LEAVES[(sd + k) % 5])


static func rock(ci: CanvasItem, c: Vector2, theme: String = "meadow") -> void:
	ci.draw_set_transform(c + Vector2(5, 9), 0.0, Vector2(1.25, 0.6))
	ci.draw_circle(Vector2.ZERO, 14.0, Color(0, 0, 0, 0.3))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var base := Color(0.42, 0.44, 0.47)
	var hi := Color(0.64, 0.66, 0.7)
	if theme == "desert":
		base = Color(0.6, 0.4, 0.28)
		hi = Color(0.82, 0.6, 0.42)
	elif theme == "autumn":
		base = Color(0.42, 0.38, 0.34)
		hi = Color(0.62, 0.58, 0.52)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-14, 8), c + Vector2(-12, -4), c + Vector2(-9, -9), c + Vector2(-1, -13), c + Vector2(6, -12), c + Vector2(13, -3), c + Vector2(14, 5), c + Vector2(10, 11), c + Vector2(-4, 12)]), base.darkened(0.15))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 6), c + Vector2(-10, -4), c + Vector2(-8, -8), c + Vector2(-1, -11), c + Vector2(5, -10), c + Vector2(-1, 0), c + Vector2(-6, 6)]), base)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -8), c + Vector2(-1, -11), c + Vector2(5, -10), c + Vector2(1, -2), c + Vector2(-6, -1)]), hi)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(5, -10), c + Vector2(13, -3), c + Vector2(14, 5), c + Vector2(6, 3), c + Vector2(1, -2)]), base.lightened(0.12))
	ci.draw_line(c + Vector2(-5, 6), c + Vector2(1, 1), base.darkened(0.4), 1.0)
	ci.draw_line(c + Vector2(7, 4), c + Vector2(10, 9), base.darkened(0.4), 1.0)
	if theme == "snow":
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -8), c + Vector2(-1, -12), c + Vector2(6, -11), c + Vector2(10, -5), c + Vector2(2, -3), c + Vector2(-6, -3)]), Color(0.96, 0.98, 1.0, 0.95))
	elif theme == "meadow" or theme == "oldtown":
		ci.draw_circle(c + Vector2(-8, 7), 3.0, Color(0.3, 0.5, 0.25, 0.8))
		ci.draw_circle(c + Vector2(-4, 10), 2.0, Color(0.34, 0.54, 0.28, 0.8))


# ------------------------------------------------------------------ scenery props
static func stump(ci: CanvasItem, b: Vector2, sd: int) -> void:
	ci.draw_set_transform(b + Vector2(3, 1), 0.0, Vector2(1.3, 0.5))
	ci.draw_circle(Vector2.ZERO, 6.0, Color(0, 0, 0, 0.22))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_rect(Rect2(b + Vector2(-4.5, -6.0), Vector2(9, 6.5)), Color(0.4, 0.27, 0.17))
	ci.draw_rect(Rect2(b + Vector2(-4.5, -6.0), Vector2(3.5, 6.5)), Color(0.5, 0.35, 0.22))
	ci.draw_set_transform(b + Vector2(0, -6.0), 0.0, Vector2(1.0, 0.45))
	ci.draw_circle(Vector2.ZERO, 4.5, Color(0.72, 0.55, 0.36))
	ci.draw_arc(Vector2.ZERO, 2.8, 0, TAU, 12, Color(0.55, 0.4, 0.25), 0.9)
	ci.draw_arc(Vector2.ZERO, 1.3, 0, TAU, 8, Color(0.55, 0.4, 0.25), 0.9)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if sd % 2 == 0:
		ci.draw_circle(b + Vector2(5.5, -1.5), 1.6, Color(0.8, 0.25, 0.2))
		ci.draw_circle(b + Vector2(5.0, -2.0), 0.4, Color.WHITE)


static func log_pile(ci: CanvasItem, b: Vector2) -> void:
	ci.draw_set_transform(b + Vector2(3, 1), 0.0, Vector2(1.4, 0.4))
	ci.draw_circle(Vector2.ZERO, 8.0, Color(0, 0, 0, 0.22))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for k in 3:
		var p := b + Vector2(-5.0 + float(k) * 5.0, -2.5 - (4.0 if k == 1 else 0.0))
		ci.draw_circle(p, 3.2, Color(0.4, 0.27, 0.17))
		ci.draw_circle(p, 2.5, Color(0.74, 0.58, 0.38))
		ci.draw_arc(p, 1.4, 0, TAU, 8, Color(0.55, 0.4, 0.25), 0.7)


static func flower_patch(ci: CanvasItem, b: Vector2, sd: int, theme: String) -> void:
	var cols: Array = [Color(1, 0.4, 0.5), Color(1, 0.85, 0.3), Color(0.8, 0.5, 1.0), Color(1, 1, 1), Color(1, 0.55, 0.2)]
	if theme == "autumn":
		cols = [Color(0.9, 0.5, 0.1), Color(0.85, 0.25, 0.15), Color(0.95, 0.75, 0.2)]
	elif theme == "desert":
		cols = [Color(0.95, 0.4, 0.55), Color(1, 0.8, 0.3)]
	for k in 9:
		var p := b + Vector2((hash2(sd, k, 91) - 0.5) * 18.0, (hash2(sd, k, 92) - 0.5) * 9.0 - 3.0)
		ci.draw_line(p, p + Vector2(0, 3.0), Color(0.2, 0.45, 0.2), 0.9)
		ci.draw_circle(p, 1.5, cols[(sd + k) % cols.size()])
		ci.draw_circle(p, 0.55, Color(1, 0.9, 0.3))


static func haystack(ci: CanvasItem, b: Vector2) -> void:
	ci.draw_set_transform(b + Vector2(4, 1), 0.0, Vector2(1.4, 0.45))
	ci.draw_circle(Vector2.ZERO, 9.0, Color(0, 0, 0, 0.22))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_rect(Rect2(b + Vector2(-8, -7), Vector2(16, 8)), Color(0.82, 0.66, 0.26))
	ci.draw_circle(b + Vector2(0, -7), 8.0, Color(0.9, 0.74, 0.32))
	for k in 6:
		ci.draw_line(b + Vector2(-7 + k * 2.8, -9 + abs(k - 2.5) * 1.5), b + Vector2(-7.5 + k * 2.8, 0), Color(0.7, 0.54, 0.2), 0.8)
	ci.draw_circle(b + Vector2(-3, -11), 2.0, Color(1, 0.9, 0.55))


static func snowman(ci: CanvasItem, b: Vector2) -> void:
	ci.draw_set_transform(b + Vector2(3, 1), 0.0, Vector2(1.3, 0.4))
	ci.draw_circle(Vector2.ZERO, 7.0, Color(0.5, 0.6, 0.8, 0.3))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_circle(b + Vector2(0, -4.0), 5.5, Color(0.9, 0.94, 0.99))
	ci.draw_circle(b + Vector2(0, -11.0), 4.3, Color(0.95, 0.97, 1.0))
	ci.draw_circle(b + Vector2(0, -16.0), 3.2, Color(1, 1, 1))
	ci.draw_circle(b + Vector2(-1.1, -16.6), 0.5, Color.BLACK)
	ci.draw_circle(b + Vector2(1.1, -16.6), 0.5, Color.BLACK)
	ci.draw_colored_polygon(PackedVector2Array([b + Vector2(0, -15.8), b + Vector2(3.4, -15.2), b + Vector2(0, -14.8)]), Color(1.0, 0.5, 0.1))
	ci.draw_rect(Rect2(b + Vector2(-3.0, -19.6), Vector2(6, 1.2)), Color(0.15, 0.15, 0.2))
	ci.draw_rect(Rect2(b + Vector2(-2.0, -23.0), Vector2(4, 3.6)), Color(0.15, 0.15, 0.2))
	ci.draw_rect(Rect2(b + Vector2(-3.4, -13.6), Vector2(6.8, 1.4)), Color(0.85, 0.15, 0.15))
	ci.draw_line(b + Vector2(-4, -11), b + Vector2(-9, -14), Color(0.35, 0.25, 0.15), 1.0)
	ci.draw_line(b + Vector2(4, -11), b + Vector2(9, -14), Color(0.35, 0.25, 0.15), 1.0)
	for k in 3:
		ci.draw_circle(b + Vector2(0, -11.0 + float(k) * 2.8 - 1.0), 0.5, Color(0.1, 0.1, 0.1))


static func bench(ci: CanvasItem, b: Vector2) -> void:
	ci.draw_set_transform(b + Vector2(3, 1), 0.0, Vector2(1.4, 0.4))
	ci.draw_circle(Vector2.ZERO, 8.0, Color(0, 0, 0, 0.22))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_rect(Rect2(b + Vector2(-8, -9), Vector2(16, 3)), Color(0.5, 0.33, 0.2))
	ci.draw_rect(Rect2(b + Vector2(-8, -9), Vector2(16, 1)), Color(0.65, 0.45, 0.28))
	ci.draw_rect(Rect2(b + Vector2(-8, -5), Vector2(16, 3)), Color(0.55, 0.37, 0.22))
	ci.draw_rect(Rect2(b + Vector2(-7, -2), Vector2(2, 3)), Color(0.2, 0.2, 0.22))
	ci.draw_rect(Rect2(b + Vector2(5, -2), Vector2(2, 3)), Color(0.2, 0.2, 0.22))


static func tumbleweed(ci: CanvasItem, c: Vector2, rot: float) -> void:
	ci.draw_set_transform(c + Vector2(2, 5), 0.0, Vector2(1.2, 0.4))
	ci.draw_circle(Vector2.ZERO, 6.0, Color(0, 0, 0, 0.2))
	ci.draw_set_transform(c, rot, Vector2.ONE)
	for k in 7:
		var a: float = TAU * float(k) / 7.0
		ci.draw_arc(Vector2.ZERO, 5.0, a, a + 2.2, 8, Color(0.6, 0.45, 0.25), 0.9)
	ci.draw_arc(Vector2.ZERO, 3.0, 0.5, 4.5, 8, Color(0.7, 0.55, 0.32), 0.9)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Street lamp standing on the pavement; returns nothing, the glow at night is drawn by the world view at `lamp_head(base)`.
static func lamp_head(base: Vector2) -> Vector2:
	return base + Vector2(2.5, -19.0)


static func lamp(ci: CanvasItem, base: Vector2) -> void:
	ci.draw_set_transform(base + Vector2(3, 1), 0.0, Vector2(1.5, 0.35))
	ci.draw_circle(Vector2.ZERO, 3.2, Color(0, 0, 0, 0.3))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_rect(Rect2(base + Vector2(-1.8, -2.0), Vector2(3.6, 2.4)), Color(0.28, 0.3, 0.34))
	ci.draw_line(base, base + Vector2(0, -18.0), Color(0.24, 0.26, 0.3), 1.8)
	ci.draw_line(base + Vector2(-0.4, -1), base + Vector2(-0.4, -17.5), Color(0.5, 0.52, 0.56), 0.6)
	ci.draw_line(base + Vector2(0, -18.0), base + Vector2(2.5, -19.5), Color(0.24, 0.26, 0.3), 1.4)
	Icons.rr(ci, Rect2(base + Vector2(0.2, -21.0), Vector2(5.0, 2.6)), Color(0.3, 0.32, 0.36), 1.2)
	ci.draw_rect(Rect2(base + Vector2(1.0, -18.7), Vector2(3.4, 0.9)), Color(1.0, 0.95, 0.75))
