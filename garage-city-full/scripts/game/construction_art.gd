extends RefCounted
## Drawing of the road crew: bulldozer, asphalt truck and roller (top-down, slightly tilted look like the cars).

const Icons = preload("res://scripts/ui/icons.gd")
const Art = preload("res://scripts/game/art.gd")


static func _shadow(ci: CanvasItem, pos: Vector2, ang: float, size: Vector2) -> void:
	ci.draw_set_transform(pos + Vector2(3.0, 4.5), ang, Vector2.ONE)
	Icons.rrp(ci, Rect2(-size.x * 0.5, -size.y * 0.5, size.x, size.y), Color(0, 0, 0, 0.16), 4.0)
	Icons.rrp(ci, Rect2(-size.x * 0.5 + 1, -size.y * 0.5 + 1, size.x - 2, size.y - 2), Color(0, 0, 0, 0.2), 3.5)
	ci.draw_set_transform(pos + Vector2(0, 3.0), ang, Vector2.ONE)   # thickness
	Icons.rrp(ci, Rect2(-size.x * 0.5, -size.y * 0.5 + 1, size.x, size.y - 2), Color(0.08, 0.08, 0.1), 3.0)
	ci.draw_set_transform(pos, ang, Vector2.ONE)


static func _beacon(ci: CanvasItem, p: Vector2, t: float, off: float) -> void:
	var on: bool = fmod(t * 3.0 + off, 1.0) < 0.5
	ci.draw_circle(p, 2.0, Color(0.35, 0.25, 0.05))
	ci.draw_circle(p, 1.5, Color(1.0, 0.7, 0.1) if on else Color(0.5, 0.35, 0.08))


static func dozer(ci: CanvasItem, pos: Vector2, ang: float, t: float, moving: bool = true) -> void:
	_shadow(ci, pos, ang, Vector2(32, 20))
	var yel := Color(0.98, 0.78, 0.1)
	var tread: float = fmod(t * 40.0, 3.0) if moving else 0.0
	for sy in [-10.5, 5.5]:
		Icons.rrp(ci, Rect2(-14, sy, 26, 5), Color(0.1, 0.1, 0.12), 2.0)
		for k in 9:
			var tx: float = -13.0 + float(k) * 3.0 + tread
			if tx > -13.0 and tx < 11.5:
				ci.draw_line(Vector2(tx, sy + 0.5), Vector2(tx, sy + 4.5), Color(0.32, 0.32, 0.36), 1.0)
		ci.draw_circle(Vector2(-12.0, sy + 2.5), 2.6, Color(0.22, 0.22, 0.25))
		ci.draw_circle(Vector2(10.0, sy + 2.5), 2.6, Color(0.22, 0.22, 0.25))
	Icons.rrp(ci, Rect2(-13, -7, 24, 14), yel.darkened(0.3), 3.0)
	Icons.rrp(ci, Rect2(-12.4, -6.4, 22.8, 12.8), yel, 3.0)
	Icons.rrp(ci, Rect2(-11.5, -6.0, 21, 4.5), yel.lightened(0.25), 2.5)
	# engine hood with grille stripes
	Icons.rrp(ci, Rect2(1.0, -5.0, 9.0, 10.0), yel.lightened(0.05), 2.0)
	for k in 3:
		ci.draw_line(Vector2(3.0 + float(k) * 2.2, -4.0), Vector2(3.0 + float(k) * 2.2, 4.0), Color(0, 0, 0, 0.25), 0.9)
	# cab with glass
	Icons.rrp(ci, Rect2(-10.5, -5.5, 10, 11), Color(0.15, 0.18, 0.22), 2.0)
	Icons.rrp(ci, Rect2(-9.8, -4.8, 8.6, 9.6), Color(0.45, 0.62, 0.78), 1.8)
	ci.draw_rect(Rect2(-9.8, -4.8, 8.6, 2.0), Color(1, 1, 1, 0.3))
	ci.draw_rect(Rect2(-11.5, -6.0, 12, 2.2), yel.lightened(0.1))   # cab roof edge
	ci.draw_rect(Rect2(-11.5, 3.8, 12, 2.2), yel.lightened(0.1))
	# exhaust
	ci.draw_rect(Rect2(6.0, -3.0, 1.6, 3.6), Color(0.15, 0.15, 0.18))
	_beacon(ci, Vector2(-5.5, 0.0), t, 0.0)
	# push arms + blade
	ci.draw_line(Vector2(10, -6), Vector2(14, -9), Color(0.25, 0.26, 0.3), 2.2)
	ci.draw_line(Vector2(10, 6), Vector2(14, 9), Color(0.25, 0.26, 0.3), 2.2)
	Icons.rrp(ci, Rect2(13.5, -11.5, 5.0, 23), Color(0.22, 0.23, 0.27), 1.6)
	ci.draw_rect(Rect2(14.2, -10.8, 1.8, 21.6), Color(0.58, 0.6, 0.65))
	ci.draw_rect(Rect2(18.2, -11.5, 1.2, 23), Color(0.85, 0.85, 0.2, 0.9))
	for k in 5:
		ci.draw_rect(Rect2(18.0, -10.0 + float(k) * 4.8, 1.8, 2.0), Color(0.3, 0.3, 0.34))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func paver(ci: CanvasItem, pos: Vector2, ang: float, t: float) -> void:
	_shadow(ci, pos, ang, Vector2(46, 18))
	var tyre := Color(0.07, 0.07, 0.09)
	for wx in [-17.0, -9.0, 12.0]:
		ci.draw_rect(Rect2(wx, -10.0, 6.5, 3.0), tyre)
		ci.draw_rect(Rect2(wx, 7.0, 6.5, 3.0), tyre)
		ci.draw_rect(Rect2(wx + 1.5, -9.5, 3.5, 1.8), Color(0.5, 0.52, 0.56))
		ci.draw_rect(Rect2(wx + 1.5, 7.7, 3.5, 1.8), Color(0.5, 0.52, 0.56))
	# dump bed
	Icons.rrp(ci, Rect2(-23, -8.5, 31, 17), Color(0.17, 0.18, 0.21), 3.0)
	Icons.rrp(ci, Rect2(-22.2, -7.8, 29.4, 15.6), Color(0.3, 0.32, 0.36), 2.6)
	Icons.rrp(ci, Rect2(-20.5, -6.2, 26, 12.4), Color(0.05, 0.05, 0.06), 2.0)         # hot asphalt load
	for k in 5:
		var yy: float = -5.0 + float(k) * 2.5
		ci.draw_line(Vector2(-19.5, yy), Vector2(4.0, yy + sin(t * 2.0 + float(k)) * 0.5), Color(0.2, 0.2, 0.25), 0.8)
	ci.draw_rect(Rect2(-20.5, -6.2, 26, 1.4), Color(1.0, 0.45, 0.1, 0.35))               # glowing edge
	ci.draw_rect(Rect2(-20.5, 4.8, 26, 1.4), Color(1.0, 0.45, 0.1, 0.25))
	for k in 4:
		ci.draw_line(Vector2(-14.0 + float(k) * 7.0, -8.0), Vector2(-14.0 + float(k) * 7.0, 8.0), Color(0, 0, 0, 0.25), 1.0)
	# rear spreader (screed)
	Icons.rrp(ci, Rect2(-27, -9.5, 5, 19), Color(0.35, 0.36, 0.4), 1.6)
	ci.draw_rect(Rect2(-27, -9.5, 1.4, 19), Color(0.15, 0.15, 0.18))
	ci.draw_rect(Rect2(-26.5, -2.5, 4.5, 5), Color(0.08, 0.08, 0.1))
	# cab
	Icons.rrp(ci, Rect2(9, -8, 13, 16), Color(0.7, 0.32, 0.05), 3.2)
	Icons.rrp(ci, Rect2(9.6, -7.4, 11.8, 14.8), Color(1.0, 0.55, 0.1), 3.0)
	Icons.rrp(ci, Rect2(10.4, -7.0, 8.5, 5.0), Color(1.0, 0.72, 0.3), 2.4)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(16.5, -6.0), Vector2(20.5, -4.6), Vector2(20.5, 4.6), Vector2(16.5, 6.0)]), Color(0.5, 0.7, 0.85))
	ci.draw_line(Vector2(17.0, -4.6), Vector2(20.0, -3.6), Color(1, 1, 1, 0.55), 1.0)
	ci.draw_rect(Rect2(11.0, -5.0, 4.5, 10), Color(0.15, 0.17, 0.2))
	ci.draw_rect(Rect2(21.4, -6.8, 1.6, 2.2), Color(1.0, 0.96, 0.7))
	ci.draw_rect(Rect2(21.4, 4.6, 1.6, 2.2), Color(1.0, 0.96, 0.7))
	_beacon(ci, Vector2(12.0, 0.0), t, 0.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func roller(ci: CanvasItem, pos: Vector2, ang: float, t: float, moving: bool = true) -> void:
	var jit: float = sin(t * 70.0) * 0.5 if moving else 0.0
	_shadow(ci, pos + Vector2(0, jit), ang, Vector2(34, 19))
	var blue := Color(0.2, 0.5, 0.88)
	# drums (axis across the direction of travel)
	for dx in [9.5, -16.0]:
		Icons.rrp(ci, Rect2(dx, -9.5, 8, 19), Color(0.35, 0.37, 0.42), 2.0)
		Icons.rrp(ci, Rect2(dx + 0.5, -9.0, 4.4, 18), Color(0.82, 0.84, 0.88), 2.0)
		Icons.rrp(ci, Rect2(dx + 4.4, -9.0, 3.1, 18), Color(0.55, 0.57, 0.62), 2.0)
		for k in 4:
			ci.draw_line(Vector2(dx + 0.8, -6.5 + float(k) * 4.4), Vector2(dx + 7.0, -6.5 + float(k) * 4.4), Color(0, 0, 0, 0.12), 0.8)
	ci.draw_line(Vector2(9.0, -8), Vector2(2, -6), Color(0.2, 0.2, 0.24), 2.0)
	ci.draw_line(Vector2(9.0, 8), Vector2(2, 6), Color(0.2, 0.2, 0.24), 2.0)
	Icons.rrp(ci, Rect2(-10, -6.5, 20, 13), blue.darkened(0.35), 3.0)
	Icons.rrp(ci, Rect2(-9.4, -5.9, 18.8, 11.8), blue, 3.0)
	Icons.rrp(ci, Rect2(-8.6, -5.5, 17, 4.2), blue.lightened(0.25), 2.4)
	# hood, seat and canopy
	Icons.rrp(ci, Rect2(2.0, -4.2, 7, 8.4), blue.lightened(0.08), 2.0)
	ci.draw_rect(Rect2(-6.5, -3.0, 5, 6), Color(0.12, 0.12, 0.14))
	ci.draw_rect(Rect2(-8.0, -5.2, 11.0, 10.4), Color(0.9, 0.9, 0.92, 0.92))
	ci.draw_rect(Rect2(-8.0, -5.2, 11.0, 2.0), Color(1, 1, 1, 0.9))
	ci.draw_rect(Rect2(-8.0, 3.2, 11.0, 2.0), Color(0.7, 0.72, 0.76))
	ci.draw_rect(Rect2(-7.5, -4.6, 1.2, 1.2), Color(0.3, 0.3, 0.34))
	ci.draw_rect(Rect2(1.5, -4.6, 1.2, 1.2), Color(0.3, 0.3, 0.34))
	_beacon(ci, Vector2(-3.0, 0.0), t, 0.25)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func cone(ci: CanvasItem, p: Vector2) -> void:
	ci.draw_circle(p + Vector2(0.5, 1.5), 3.0, Color(0, 0, 0, 0.3))
	ci.draw_rect(Rect2(p + Vector2(-3.0, -1.2), Vector2(6, 2.6)), Color(0.2, 0.2, 0.22))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8.0), p + Vector2(-2.8, 0.2), p + Vector2(2.8, 0.2)]), Color(1.0, 0.5, 0.1))
	ci.draw_line(p + Vector2(-1.6, -3.6), p + Vector2(1.6, -3.6), Color(1, 1, 1, 0.95), 1.2)
	ci.draw_line(p + Vector2(-2.2, -1.4), p + Vector2(2.2, -1.4), Color(1, 1, 1, 0.9), 1.2)
