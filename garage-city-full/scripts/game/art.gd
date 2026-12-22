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


static func house(ci: CanvasItem, x0: float, y0: float, cell: float, seed_i: int, lit: bool = false, theme: String = "meadow") -> void:
	var si: int = seed_i % 5
	var plot := Rect2(x0 + 1.5, y0 + 1.5, cell - 3.0, cell - 3.0)
	# garden plot: lawn / yard, fence, hedges
	match theme:
		"desert":
			Icons.rr(ci, plot, Color(0.86, 0.74, 0.5, 0.75), 6)
			Icons.rr(ci, plot.grow(-1.5), Color(0.9, 0.8, 0.56, 0.5), 5)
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
	if theme == "meadow" or theme == "autumn":
		ci.draw_rect(plot, Color(1, 1, 1, 0.5), false, 1.0)   # picket fence
	var r := Rect2(x0 + 5, y0 + 5, cell - 10, cell - 10)
	# long soft shadow to the lower right
	shadow_rect(ci, r, Vector2(4.5, 5.5), 0.3, 4.0)
	match theme:
		"desert":
			var wall: Color = ADOBE[si]
			Icons.rr(ci, r, wall.darkened(0.25), 3)
			Icons.rr(ci, r.grow(-1.3), wall, 2)
			ci.draw_rect(r.grow(-4.0), wall.darkened(0.06))
			ci.draw_rect(r.grow(-4.0), wall.darkened(0.3), false, 1.0)
			if si % 2 == 0:
				ci.draw_circle(r.get_center() + Vector2(3, -3), 5.0, Color(0.7, 0.75, 0.78))
				ci.draw_circle(r.get_center() + Vector2(3, -3), 3.6, Color(0.82, 0.86, 0.88))
			else:
				ci.draw_rect(Rect2(r.position + Vector2(5, 5), Vector2(7, 5)), Color(0.72, 0.74, 0.76))
				ci.draw_rect(Rect2(r.position + Vector2(6, 6), Vector2(5, 3)), Color(0.55, 0.57, 0.6))
			# striped awning
			for k in 4:
				ci.draw_rect(Rect2(r.position.x + 3 + k * 5, r.end.y - 6, 3, 4), Color(0.2, 0.55, 0.7) if k % 2 == 0 else Color(0.95, 0.95, 0.92))
			ci.draw_circle(Vector2(r.end.x - 3, r.end.y - 3), 3.0, Color(0.3, 0.5, 0.26))
		"oldtown":
			var wall2: Color = Color(0.7, 0.55, 0.45) if si % 2 == 0 else Color(0.78, 0.74, 0.66)
			Icons.rr(ci, r, wall2.darkened(0.3), 2)
			var rc: Color = TILE_ROOFS[si]
			var ro := r.grow(-1.5)
			ci.draw_rect(ro, rc)
			ci.draw_rect(Rect2(ro.position.x, ro.position.y, ro.size.x, ro.size.y * 0.5), rc.lightened(0.1))
			ci.draw_rect(Rect2(ro.position.x, ro.position.y + ro.size.y * 0.5, ro.size.x, ro.size.y * 0.5), rc.darkened(0.16))
			for k in 6:
				var yy: float = ro.position.y + 2.0 + float(k) * 4.0
				var off: float = 0.0 if k % 2 == 0 else 2.0
				var xx: float = ro.position.x + off
				while xx < ro.end.x:
					ci.draw_arc(Vector2(xx + 2.0, yy), 2.0, 0.0, PI, 5, rc.darkened(0.28), 0.8)
					xx += 4.0
			ci.draw_line(Vector2(ro.position.x, ro.position.y + ro.size.y * 0.5), Vector2(ro.end.x, ro.position.y + ro.size.y * 0.5), rc.lightened(0.5), 1.6)
			_chimney(ci, Vector2(ro.end.x - 8, ro.position.y + 2), false)
			ci.draw_rect(Rect2(ro.position.x + 2, ro.end.y - 4, 5, 2.4), Color(0.2, 0.25, 0.3))
		_:
			var snow: bool = theme == "snow"
			var rc2: Color = CABIN_ROOFS[si] if theme == "autumn" else HOUSE_ROOFS[si]
			Icons.rr(ci, r, rc2.darkened(0.55), 4)
			var ro2 := r.grow(-1.3)
			Icons.rr(ci, Rect2(ro2.position.x, ro2.position.y, ro2.size.x, ro2.size.y * 0.5 + 1), rc2.lightened(0.1), 3)
			Icons.rr(ci, Rect2(ro2.position.x, ro2.position.y + ro2.size.y * 0.5, ro2.size.x, ro2.size.y * 0.5), rc2.darkened(0.2), 3)
			_shingles(ci, Rect2(ro2.position.x, ro2.position.y, ro2.size.x, ro2.size.y * 0.5), rc2.lightened(0.1), 3)
			_shingles(ci, Rect2(ro2.position.x, ro2.position.y + ro2.size.y * 0.5, ro2.size.x, ro2.size.y * 0.5), rc2.darkened(0.2), 3)
			ci.draw_line(Vector2(ro2.position.x + 1, ro2.position.y + ro2.size.y * 0.5), Vector2(ro2.end.x - 1, ro2.position.y + ro2.size.y * 0.5), rc2.lightened(0.55), 1.8)
			# dormer window
			if si % 2 == 1:
				ci.draw_rect(Rect2(ro2.position.x + 3, ro2.position.y + ro2.size.y * 0.5 - 6, 7, 6), Color(0.94, 0.9, 0.8))
				ci.draw_rect(Rect2(ro2.position.x + 4.5, ro2.position.y + ro2.size.y * 0.5 - 4.5, 4, 3), Color(0.35, 0.5, 0.65))
			_chimney(ci, Vector2(ro2.end.x - 8, ro2.position.y + 2), snow)
			if snow:
				# thick snow on the roof, thin dark edge peeking out
				Icons.rr(ci, ro2.grow(-1.6), Color(0.97, 0.98, 1.0, 0.95), 3)
				ci.draw_rect(Rect2(ro2.position.x + 2, ro2.position.y + ro2.size.y * 0.55, ro2.size.x - 4, ro2.size.y * 0.4), Color(0.84, 0.9, 0.97, 0.9))
				ci.draw_line(Vector2(ro2.position.x + 2, ro2.position.y + ro2.size.y * 0.5), Vector2(ro2.end.x - 2, ro2.position.y + ro2.size.y * 0.5), Color(0.7, 0.8, 0.92), 1.0)
	# garden bits: bushes at the corners, a flower bed
	var bush := Color(0.2, 0.45, 0.2) if theme != "snow" else Color(0.85, 0.9, 0.95)
	if theme == "desert":
		bush = Color(0.4, 0.5, 0.22)
	if theme == "autumn":
		bush = Color(0.7, 0.4, 0.12)
	ci.draw_circle(Vector2(x0 + 4.2, y0 + cell - 4.5), 3.0, bush.darkened(0.2))
	ci.draw_circle(Vector2(x0 + 4.0, y0 + cell - 5.0), 2.5, bush)
	ci.draw_circle(Vector2(x0 + cell - 4.2, y0 + 4.5), 2.8, bush.darkened(0.2))
	ci.draw_circle(Vector2(x0 + cell - 4.4, y0 + 4.2), 2.3, bush.lightened(0.1))
	if theme == "meadow":
		var fc: Color = [Color(1, 0.4, 0.5), Color(1, 0.85, 0.3), Color(0.8, 0.5, 1.0), Color(1, 1, 1), Color(1, 0.55, 0.2)][si]
		ci.draw_circle(Vector2(x0 + 5, y0 + 5), 1.1, fc)
		ci.draw_circle(Vector2(x0 + 7, y0 + 4), 1.1, fc)
	if lit:
		ci.draw_rect(Rect2(r.position.x + 3, r.end.y - 5, 5, 3), Color(1.0, 0.85, 0.4))


## Garage body: shadow, asphalt forecourt with painted lines, roof / sign band showing the service icon + letter.
static func garage(ci: CanvasItem, x0: float, y0: float, w: float, tcol: Color, type: int, font: Font, theme: String = "meadow") -> void:
	var slab := Rect2(x0 + 1, y0 + 1, w - 4, w - 4)
	shadow_rect(ci, slab, Vector2(5, 6), 0.34, 8.0)
	Icons.rr(ci, slab, Color(0.62, 0.63, 0.66), 8)                 # concrete kerb
	Icons.rr(ci, slab.grow(-2.0), Color(0.19, 0.2, 0.25), 7)       # asphalt
	# asphalt grain and painted lane marks on the forecourt
	for k in 14:
		var gx: float = slab.position.x + 5.0 + hash2(int(x0), int(y0), 200 + k) * (slab.size.x - 10.0)
		var gy: float = slab.position.y + 36.0 + hash2(int(x0), int(y0), 230 + k) * (slab.size.y - 42.0)
		ci.draw_rect(Rect2(gx, gy, 2, 2), Color(1, 1, 1, 0.05))
	ci.draw_line(Vector2(slab.position.x + 5, slab.end.y - 5), Vector2(slab.end.x - 5, slab.end.y - 5), Color(1.0, 0.86, 0.3, 0.55), 1.2)
	# roof / sign band
	var band := Rect2(x0 + 5, y0 + 5, w - 12, 28)
	Icons.rr(ci, Rect2(band.position.x + 1, band.position.y + 5, band.size.x, band.size.y), Color(0, 0, 0, 0.35), 6)   # drop shadow onto forecourt
	Icons.rr(ci, Rect2(band.position.x, band.position.y + 2, band.size.x, band.size.y), tcol.darkened(0.45), 6)
	Icons.rr(ci, band, tcol, 6)
	# corrugated roof ribs + highlight edge
	for k in 8:
		var rx: float = band.position.x + 4.0 + float(k) * (band.size.x - 8.0) / 7.0
		ci.draw_line(Vector2(rx, band.position.y + 11), Vector2(rx, band.end.y - 3), Color(0, 0, 0, 0.12), 1.0)
		ci.draw_line(Vector2(rx + 1.0, band.position.y + 11), Vector2(rx + 1.0, band.end.y - 3), Color(1, 1, 1, 0.1), 1.0)
	Icons.rr(ci, Rect2(band.position.x + 2, band.position.y + 2, band.size.x - 4, 8), Color(1, 1, 1, 0.26), 4)
	ci.draw_line(Vector2(band.position.x + 5, band.end.y - 1), Vector2(band.end.x - 5, band.end.y - 1), tcol.darkened(0.55), 1.0)
	# rooftop details by service
	match type:
		D.T_CHARGE:
			for k in 3:
				ci.draw_rect(Rect2(band.end.x - 26 + k * 8, band.position.y + 12, 7, 10), Color(0.14, 0.24, 0.45))
				ci.draw_line(Vector2(band.end.x - 22.5 + k * 8, band.position.y + 12), Vector2(band.end.x - 22.5 + k * 8, band.position.y + 22), Color(0.4, 0.6, 0.9, 0.7), 0.8)
		D.T_WASH:
			for k in 3:
				ci.draw_circle(Vector2(band.end.x - 22 + k * 8, band.position.y + 18 + (k % 2) * 3), 2.6, Color(1, 1, 1, 0.55))
		D.T_FUEL:
			ci.draw_rect(Rect2(band.end.x - 22, band.position.y + 13, 14, 7), Color(0.78, 0.8, 0.84))
			ci.draw_rect(Rect2(band.end.x - 22, band.position.y + 13, 14, 2), Color(1, 1, 1, 0.4))
		_:
			ci.draw_circle(Vector2(band.end.x - 12, band.position.y + 17), 3.4, Color(0.72, 0.74, 0.78))
			ci.draw_circle(Vector2(band.end.x - 12, band.position.y + 17), 1.8, Color(0.35, 0.37, 0.42))
	var dark := Color(0.1, 0.12, 0.18)
	var ink := dark if (type == D.T_ER or type == D.T_WASH) else Color.WHITE
	Icons.draw(ci, "t%d" % type, Vector2(band.position.x + 17, band.position.y + 14), 11.0, Color(0.9, 0.12, 0.12) if type == D.T_ER else ink)
	ci.draw_string(font, Vector2(band.position.x + 30, band.position.y + 23), Tr.t("short.%d" % type), HORIZONTAL_ALIGNMENT_CENTER, band.size.x - 34, 22, ink)
	if theme == "snow":
		Icons.rr(ci, Rect2(band.position.x + 1, band.position.y - 1, band.size.x - 2, 7), Color(0.97, 0.98, 1.0, 0.95), 4)
	# traffic cones at the forecourt corners
	for cp in [Vector2(slab.position.x + 5, slab.end.y - 7), Vector2(slab.end.x - 5, slab.end.y - 7)]:
		ci.draw_circle(cp, 2.4, Color(1.0, 0.5, 0.1))
		ci.draw_circle(cp, 1.1, Color(1, 1, 1, 0.9))


# ------------------------------------------------------------------ trees
const AUTUMN_LEAVES := [Color(0.85, 0.4, 0.1), Color(0.78, 0.2, 0.12), Color(0.92, 0.68, 0.15), Color(0.7, 0.45, 0.1), Color(0.55, 0.5, 0.15)]


## Which kind of plant to draw for a theme / random value: "broad", "conifer", "palm", "cactus", "shrub", "bare", "bush".
static func tree_kind(theme: String, f: float) -> String:
	match theme:
		"autumn":
			return "broad" if f < 0.62 else ("conifer" if f < 0.78 else ("bare" if f < 0.9 else "bush"))
		"oldtown":
			return "broad" if f < 0.75 else "bush"
		"desert":
			return "palm" if f < 0.4 else ("cactus" if f < 0.68 else "shrub")
		"snow":
			return "conifer" if f < 0.72 else ("bare" if f < 0.88 else "bush")
		_:
			return "broad" if f < 0.66 else ("conifer" if f < 0.82 else "bush")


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


static func tree(ci: CanvasItem, c: Vector2, r: float, seed_f: float, theme: String = "meadow", kind: String = "") -> void:
	if kind == "":
		kind = tree_kind(theme, seed_f)
	var sd: int = int(seed_f * 9973.0) + 11
	# shadows: wide soft one and a tighter dark one
	ci.draw_set_transform(c + Vector2(r * 0.55, r * 0.62), 0.0, Vector2(1.15, 0.72))
	ci.draw_circle(Vector2.ZERO, r * 1.12, Color(0, 0, 0, 0.12))
	ci.draw_circle(Vector2.ZERO, r * 0.9, Color(0, 0, 0, 0.2))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	match kind:
		"conifer":
			var gc := Color(0.1 + seed_f * 0.04, 0.3 + seed_f * 0.1, 0.18 + seed_f * 0.05)
			var snowy: bool = theme == "snow"
			if theme == "autumn":
				gc = Color(0.15, 0.34, 0.16)
			var rot: float = seed_f * 3.0
			for layer in 4:
				var rl: float = r * (1.0 - 0.2 * float(layer))
				var lc := gc.lightened(0.07 * float(layer))
				_star_fill(ci, c, rl, 9, 0.5, rot + float(layer) * 0.35, lc.darkened(0.28))
				_star_fill(ci, c + Vector2(-rl * 0.05, -rl * 0.06), rl * 0.92, 9, 0.52, rot + float(layer) * 0.35, lc)
				if snowy:
					_star_fill(ci, c + Vector2(-rl * 0.14, -rl * 0.16), rl * 0.7, 9, 0.5, rot + float(layer) * 0.35, Color(0.95, 0.97, 1.0, 0.82))
			ci.draw_circle(c + Vector2(-r * 0.04, -r * 0.05), r * 0.1, Color(0.45, 0.3, 0.18) if not snowy else Color(1, 1, 1))
		"palm":
			var pc := Color(0.2 + seed_f * 0.08, 0.5 + seed_f * 0.1, 0.2)
			var rot2: float = seed_f * 2.0
			ci.draw_set_transform(c + Vector2(3, 4), 0.0, Vector2.ONE)
			for k in 9:
				var a0: float = rot2 + TAU * float(k) / 9.0
				ci.draw_line(Vector2.ZERO, Vector2(cos(a0), sin(a0)) * r * 1.05, Color(0, 0, 0, 0.16), r * 0.34)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for k in 9:
				var a: float = rot2 + TAU * float(k) / 9.0
				var dir := Vector2(cos(a), sin(a))
				var perp := Vector2(-dir.y, dir.x)
				var tip: Vector2 = c + dir * r * 1.05
				var mid: Vector2 = c + dir * r * 0.55
				ci.draw_colored_polygon(PackedVector2Array([c, mid + perp * r * 0.3, tip, mid - perp * r * 0.3]), pc.darkened(0.12 + 0.06 * float(k % 2)))
				ci.draw_colored_polygon(PackedVector2Array([c, mid + perp * r * 0.12, tip, mid - perp * r * 0.2]), pc.lightened(0.08 * float(k % 3)))
				ci.draw_line(c, tip, pc.darkened(0.45), 1.0)
			ci.draw_circle(c, r * 0.2, Color(0.36, 0.24, 0.12))
			ci.draw_circle(c + Vector2(-1, -1), r * 0.12, Color(0.55, 0.38, 0.2))
		"cactus":
			var cc2 := Color(0.22, 0.46, 0.28)
			var rr: float = r * 0.5
			ci.draw_circle(c, rr, cc2.darkened(0.25))
			ci.draw_circle(c + Vector2(-1, -1), rr * 0.88, cc2)
			for k in 8:
				var a: float = TAU * float(k) / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * rr * 0.2, c + Vector2(cos(a), sin(a)) * rr * 0.92, cc2.darkened(0.3), 1.0)
				ci.draw_circle(c + Vector2(cos(a), sin(a)) * rr * 0.98, 0.9, Color(0.95, 0.9, 0.7))
			ci.draw_circle(c + Vector2(-rr * 0.3, -rr * 0.3), rr * 0.3, cc2.lightened(0.2))
			var armc: Vector2 = c + Vector2(cos(seed_f * 6.0), sin(seed_f * 6.0)) * rr * 1.25
			ci.draw_circle(armc, rr * 0.5, cc2.darkened(0.2))
			ci.draw_circle(armc + Vector2(-0.5, -0.5), rr * 0.42, cc2)
			ci.draw_circle(c + Vector2(rr * 0.1, -rr * 0.1), 1.6, Color(0.95, 0.4, 0.6))
		"shrub":
			var sc := Color(0.5 + seed_f * 0.1, 0.5, 0.26)
			_lobes(ci, c, r * 0.35, r * 0.38, 5, sc.darkened(0.2), seed_f * 4.0, 0.08, sd)
			_lobes(ci, c + Vector2(-1, -1), r * 0.22, r * 0.3, 4, sc, seed_f * 3.0, 0.1, sd + 3)
			for k in 5:
				ci.draw_circle(c + Vector2((hash2(sd, k, 1) - 0.5) * r, (hash2(sd, k, 2) - 0.5) * r), 1.2, sc.lightened(0.3))
		"bare":
			var bc := Color(0.3, 0.22, 0.16) if theme != "snow" else Color(0.32, 0.26, 0.22)
			for k in 6:
				var a: float = seed_f * 3.0 + TAU * float(k) / 6.0
				var d := Vector2(cos(a), sin(a))
				var e: Vector2 = c + d * r * 0.8
				ci.draw_line(c, e, bc, 2.0)
				for s in [-0.6, 0.6]:
					var d2 := d.rotated(s)
					ci.draw_line(c + d * r * 0.5, c + d * r * 0.5 + d2 * r * 0.5, bc, 1.3)
					if theme == "snow":
						ci.draw_circle(c + d * r * 0.5 + d2 * r * 0.35, 1.3, Color(1, 1, 1, 0.9))
			ci.draw_circle(c, r * 0.14, bc.darkened(0.2))
		"bush":
			var bg := Color(0.2 + seed_f * 0.05, 0.42, 0.2)
			if theme == "autumn":
				bg = AUTUMN_LEAVES[sd % 5].darkened(0.1)
			elif theme == "snow":
				bg = Color(0.82, 0.88, 0.95)
			_lobes(ci, c, r * 0.3, r * 0.45, 5, bg.darkened(0.2), seed_f * 5.0, 0.06, sd)
			_lobes(ci, c + Vector2(-1, -1.5), r * 0.18, r * 0.36, 4, bg, seed_f * 4.0, 0.08, sd + 5)
			ci.draw_circle(c + Vector2(-r * 0.2, -r * 0.25), r * 0.2, bg.lightened(0.25))
		_:
			# broadleaf: layered lobes, highlights, leaf speckle
			var base := Color(0.22 + seed_f * 0.08, 0.46 + seed_f * 0.1, 0.18 + seed_f * 0.05)
			match theme:
				"autumn":
					base = AUTUMN_LEAVES[sd % 5]
				"oldtown":
					base = Color(0.26, 0.46, 0.26)
			ci.draw_circle(c, r, base.darkened(0.42))
			_lobes(ci, c, r * 0.58, r * 0.5, 8, base.darkened(0.28), seed_f * 6.0, 0.07, sd)
			_lobes(ci, c + Vector2(-r * 0.04, -r * 0.05), r * 0.4, r * 0.46, 6, base.darkened(0.08), seed_f * 5.0, 0.09, sd + 2)
			_lobes(ci, c + Vector2(-r * 0.1, -r * 0.12), r * 0.2, r * 0.36, 4, base.lightened(0.06), seed_f * 3.0, 0.1, sd + 4)
			ci.draw_circle(c + Vector2(-r * 0.32, -r * 0.34), r * 0.3, base.lightened(0.2))
			ci.draw_circle(c + Vector2(-r * 0.4, -r * 0.42), r * 0.14, base.lightened(0.38))
			for k in 9:
				var a: float = hash2(sd, k, 3) * TAU
				var d: float = hash2(sd, k, 4) * r * 0.8
				ci.draw_circle(c + Vector2(cos(a), sin(a)) * d, r * 0.07, base.lightened(0.25) if k % 2 == 0 else base.darkened(0.3))
			ci.draw_arc(c, r * 0.96, 0.2, 1.4, 10, base.darkened(0.55), 1.4)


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
