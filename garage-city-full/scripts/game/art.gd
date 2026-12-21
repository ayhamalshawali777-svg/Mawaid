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


static func car(ci: CanvasItem, pos: Vector2, angle: float, col: Color, em: bool = false, t: float = 0.0, crashed: bool = false) -> void:
	# soft shadow first (offset in world space, then rotated body)
	ci.draw_set_transform(pos + Vector2(2.5, 3.5), angle, Vector2.ONE)
	Icons.rrp(ci, Rect2(-11, -6, 22, 12), Color(0, 0, 0, 0.3), 3.0)
	ci.draw_set_transform(pos, angle, Vector2.ONE)
	var body := col.darkened(0.45) if crashed else col
	# wheels poking out
	var wheel := Color(0.07, 0.07, 0.09)
	for wx in [-7.0, 5.0]:
		ci.draw_rect(Rect2(wx, -7.2, 4.6, 2.2), wheel)
		ci.draw_rect(Rect2(wx, 5.0, 4.6, 2.2), wheel)
	Icons.rrp(ci, Rect2(-11, -6, 22, 12), body, 3.0)
	Icons.rrp(ci, Rect2(-10, 2.0, 20, 4.0), body.darkened(0.22), 1.5)
	Icons.rrp(ci, Rect2(2.5, -5, 7.5, 4.0), body.lightened(0.28), 1.5)
	# cabin: rear glass, roof, windshield
	ci.draw_rect(Rect2(-6.8, -3.8, 2.0, 7.6), Color(0.08, 0.12, 0.18))
	Icons.rrp(ci, Rect2(-5, -4.2, 8.2, 8.4), body.lightened(0.06), 1.5)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(3.2, -4.2), Vector2(6.8, -3.0), Vector2(6.8, 3.0), Vector2(3.2, 4.2)]), Color(0.45, 0.65, 0.82) if not crashed else Color(0.2, 0.28, 0.36))
	ci.draw_line(Vector2(3.6, -3.4), Vector2(6.2, -2.4), Color(1, 1, 1, 0.5), 1.0)
	# lights
	if not crashed:
		ci.draw_rect(Rect2(9.8, -5.2, 1.6, 2.4), Color(1.0, 0.96, 0.7))
		ci.draw_rect(Rect2(9.8, 2.8, 1.6, 2.4), Color(1.0, 0.96, 0.7))
		ci.draw_rect(Rect2(-11.4, -5.0, 1.4, 2.0), Color(0.95, 0.15, 0.12))
		ci.draw_rect(Rect2(-11.4, 3.0, 1.4, 2.0), Color(0.95, 0.15, 0.12))
	if em and not crashed:
		var fl := int(t * 8.0) % 2 == 0
		ci.draw_rect(Rect2(-3.5, -4.4, 3.0, 4.2), Color(1, 0.1, 0.1) if fl else Color(0.2, 0.3, 1.0))
		ci.draw_rect(Rect2(-3.5, 0.2, 3.0, 4.2), Color(0.2, 0.3, 1.0) if fl else Color(1, 0.1, 0.1))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func house(ci: CanvasItem, x0: float, y0: float, cell: float, seed_i: int, lit: bool = false) -> void:
	var roof: Color = HOUSE_ROOFS[seed_i % HOUSE_ROOFS.size()]
	var wall: Color = HOUSE_WALLS[seed_i % HOUSE_WALLS.size()]
	var r := Rect2(x0 + 4, y0 + 4, cell - 8, cell - 8)
	shadow_rect(ci, r, Vector2(5, 6), 0.32, 5.0)
	Icons.rr(ci, r, roof.darkened(0.55), 5)
	var ro := r.grow(-1.5)
	Icons.rr(ci, Rect2(ro.position.x, ro.position.y, ro.size.x, ro.size.y * 0.5), roof.lightened(0.1), 4)
	Icons.rr(ci, Rect2(ro.position.x, ro.position.y + ro.size.y * 0.5, ro.size.x, ro.size.y * 0.5), roof.darkened(0.18), 4)
	ci.draw_line(Vector2(ro.position.x + 1, ro.position.y + ro.size.y * 0.5), Vector2(ro.end.x - 1, ro.position.y + ro.size.y * 0.5), roof.lightened(0.45), 1.6)
	ci.draw_rect(Rect2(ro.position.x + 2, ro.position.y + ro.size.y * 0.5 - 5, 6, 4), wall)
	for k in 3:
		var yy: float = ro.position.y + 4.0 + float(k) * 5.0
		ci.draw_line(Vector2(ro.position.x + 1, yy), Vector2(ro.end.x - 1, yy), Color(0, 0, 0, 0.1), 1.0)
	ci.draw_rect(Rect2(ro.end.x - 8, ro.position.y + 2, 4, 5), Color(0.35, 0.3, 0.3))
	if lit:
		ci.draw_rect(Rect2(r.position.x + 3, r.end.y - 5, 5, 3), Color(1.0, 0.85, 0.4))


## Garage body: shadow, forecourt slab, building with a coloured sign band showing the service icon + letter.
static func garage(ci: CanvasItem, x0: float, y0: float, w: float, tcol: Color, type: int, font: Font) -> void:
	var slab := Rect2(x0 + 1, y0 + 1, w - 4, w - 4)
	shadow_rect(ci, slab, Vector2(5, 6), 0.32, 8.0)
	Icons.rr(ci, slab, Color(0.4, 0.43, 0.5), 8)
	Icons.rr(ci, slab.grow(-2.0), Color(0.2, 0.23, 0.3), 7)
	# sign band
	var band := Rect2(x0 + 5, y0 + 5, w - 12, 28)
	Icons.rr(ci, Rect2(band.position.x, band.position.y + 2, band.size.x, band.size.y), tcol.darkened(0.4), 6)
	Icons.rr(ci, band, tcol, 6)
	Icons.rr(ci, Rect2(band.position.x + 2, band.position.y + 2, band.size.x - 4, 8), Color(1, 1, 1, 0.22), 4)
	var dark := Color(0.1, 0.12, 0.18)
	var ink := dark if (type == D.T_ER or type == D.T_WASH) else Color.WHITE
	Icons.draw(ci, "t%d" % type, Vector2(band.position.x + 17, band.position.y + 14), 11.0, Color(0.9, 0.12, 0.12) if type == D.T_ER else ink)
	ci.draw_string(font, Vector2(band.position.x + 30, band.position.y + 23), Tr.t("short.%d" % type), HORIZONTAL_ALIGNMENT_CENTER, band.size.x - 34, 22, ink)


static func tree(ci: CanvasItem, c: Vector2, r: float, seed_f: float, theme: String = "meadow") -> void:
	var tint := Color(0.13 + seed_f * 0.06, 0.38 + seed_f * 0.12, 0.17 + seed_f * 0.05)
	match theme:
		"autumn":
			tint = Color(0.72 + seed_f * 0.2, 0.34 + seed_f * 0.28, 0.1 + seed_f * 0.05)
		"desert":
			tint = Color(0.42 + seed_f * 0.1, 0.5 + seed_f * 0.1, 0.2)
		"snow":
			tint = Color(0.1 + seed_f * 0.04, 0.3 + seed_f * 0.08, 0.2 + seed_f * 0.04)
	ci.draw_set_transform(c + Vector2(r * 0.45, r * 0.55), 0.0, Vector2(1.1, 0.7))
	ci.draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.28))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_circle(c, r, tint.darkened(0.25))
	ci.draw_circle(c + Vector2(-r * 0.12, -r * 0.14), r * 0.82, tint)
	ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.32), r * 0.5, tint.lightened(0.18))
	ci.draw_circle(c + Vector2(-r * 0.42, -r * 0.45), r * 0.2, tint.lightened(0.38))
	if theme == "snow":
		ci.draw_circle(c + Vector2(-r * 0.15, -r * 0.3), r * 0.55, Color(0.95, 0.97, 1.0, 0.92))


static func rock(ci: CanvasItem, c: Vector2) -> void:
	ci.draw_set_transform(c + Vector2(5, 9), 0.0, Vector2(1.2, 0.6))
	ci.draw_circle(Vector2.ZERO, 14.0, Color(0, 0, 0, 0.3))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-14, 8), c + Vector2(-9, -9), c + Vector2(4, -13), c + Vector2(14, 0), c + Vector2(11, 11), c + Vector2(-4, 12)]), Color(0.42, 0.44, 0.47))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -9), c + Vector2(4, -13), c + Vector2(1, -1), c + Vector2(-7, 0)]), Color(0.62, 0.65, 0.68))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(4, -13), c + Vector2(14, 0), c + Vector2(6, 3), c + Vector2(1, -1)]), Color(0.52, 0.55, 0.58))
