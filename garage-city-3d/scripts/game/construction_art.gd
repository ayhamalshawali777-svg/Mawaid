extends RefCounted
## Drawing of the road crew: bulldozer, asphalt truck and roller (top-down, slightly tilted look like the cars).

const S = preload("res://scripts/game/sprites.gd")


static func _shadow(ci: CanvasItem, pos: Vector2, ang: float, size: Vector2) -> void:
	ci.draw_set_transform(pos + Vector2(3.0, 4.5), ang, Vector2.ONE)
	S.rr(ci, Rect2(-size.x * 0.5, -size.y * 0.5, size.x, size.y), Color(0, 0, 0, 0.16), 4.0)
	S.rr(ci, Rect2(-size.x * 0.5 + 1, -size.y * 0.5 + 1, size.x - 2, size.y - 2), Color(0, 0, 0, 0.2), 3.5)
	ci.draw_set_transform(pos + Vector2(0, 3.0), ang, Vector2.ONE)   # thickness
	S.rr(ci, Rect2(-size.x * 0.5, -size.y * 0.5 + 1, size.x, size.y - 2), Color(0.08, 0.08, 0.1), 3.0)
	ci.draw_set_transform(pos, ang, Vector2.ONE)


static func _beacon(ci: CanvasItem, p: Vector2, t: float, off: float) -> void:
	var on: bool = fmod(t * 3.0 + off, 1.0) < 0.5
	S.dot(ci, p, 2.0, Color(0.35, 0.25, 0.05))
	S.dot(ci, p, 1.5, Color(1.0, 0.7, 0.1) if on else Color(0.5, 0.35, 0.08))


static func dozer(ci: CanvasItem, pos: Vector2, ang: float, t: float, moving: bool = true) -> void:
	_shadow(ci, pos, ang, Vector2(32, 20))
	var yel := Color(0.98, 0.78, 0.1)
	var tread: float = fmod(t * 40.0, 3.0) if moving else 0.0
	for sy in [-10.5, 5.5]:
		S.rr(ci, Rect2(-14, sy, 26, 5), Color(0.1, 0.1, 0.12), 2.0)
		for k in 9:
			var tx: float = -13.0 + float(k) * 3.0 + tread
			if tx > -13.0 and tx < 11.5:
				S.line(ci, Vector2(tx, sy + 0.5), Vector2(tx, sy + 4.5), Color(0.32, 0.32, 0.36), 1.0)
		S.dot(ci, Vector2(-12.0, sy + 2.5), 2.6, Color(0.22, 0.22, 0.25))
		S.dot(ci, Vector2(10.0, sy + 2.5), 2.6, Color(0.22, 0.22, 0.25))
	S.rr(ci, Rect2(-13, -7, 24, 14), yel.darkened(0.3), 3.0)
	S.rr(ci, Rect2(-12.4, -6.4, 22.8, 12.8), yel, 3.0)
	S.rr(ci, Rect2(-11.5, -6.0, 21, 4.5), yel.lightened(0.25), 2.5)
	# engine hood with grille stripes
	S.rr(ci, Rect2(1.0, -5.0, 9.0, 10.0), yel.lightened(0.05), 2.0)
	for k in 3:
		S.line(ci, Vector2(3.0 + float(k) * 2.2, -4.0), Vector2(3.0 + float(k) * 2.2, 4.0), Color(0, 0, 0, 0.25), 0.9)
	# cab with glass
	S.rr(ci, Rect2(-10.5, -5.5, 10, 11), Color(0.15, 0.18, 0.22), 2.0)
	S.rr(ci, Rect2(-9.8, -4.8, 8.6, 9.6), Color(0.45, 0.62, 0.78), 1.8)
	S.fill(ci, Rect2(-9.8, -4.8, 8.6, 2.0), Color(1, 1, 1, 0.3))
	S.fill(ci, Rect2(-11.5, -6.0, 12, 2.2), yel.lightened(0.1))   # cab roof edge
	S.fill(ci, Rect2(-11.5, 3.8, 12, 2.2), yel.lightened(0.1))
	# exhaust
	S.fill(ci, Rect2(6.0, -3.0, 1.6, 3.6), Color(0.15, 0.15, 0.18))
	_beacon(ci, Vector2(-5.5, 0.0), t, 0.0)
	# push arms + blade
	S.line(ci, Vector2(10, -6), Vector2(14, -9), Color(0.25, 0.26, 0.3), 2.2)
	S.line(ci, Vector2(10, 6), Vector2(14, 9), Color(0.25, 0.26, 0.3), 2.2)
	S.rr(ci, Rect2(13.5, -11.5, 5.0, 23), Color(0.22, 0.23, 0.27), 1.6)
	S.fill(ci, Rect2(14.2, -10.8, 1.8, 21.6), Color(0.58, 0.6, 0.65))
	S.fill(ci, Rect2(18.2, -11.5, 1.2, 23), Color(0.85, 0.85, 0.2, 0.9))
	for k in 5:
		S.fill(ci, Rect2(18.0, -10.0 + float(k) * 4.8, 1.8, 2.0), Color(0.3, 0.3, 0.34))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Mobile crane truck for bridge works: cab in front, outriggers and a lifting boom with a hanging load.
## `hook`: where its hook is on the map (null = it hangs from the resting boom).
static func crane(ci: CanvasItem, pos: Vector2, ang: float, t: float, hook = null) -> void:
	_shadow(ci, pos, ang, Vector2(48, 19))
	var tyre := Color(0.07, 0.07, 0.09)
	for wx in [-17.0, -8.0, 12.0]:
		S.fill(ci, Rect2(wx, -10.5, 6.5, 3.0), tyre)
		S.fill(ci, Rect2(wx, 7.5, 6.5, 3.0), tyre)
	var yel := Color(0.98, 0.78, 0.1)
	S.rr(ci, Rect2(-23, -8.0, 33, 16), yel.darkened(0.35), 3.0)
	S.rr(ci, Rect2(-22.4, -7.4, 31.8, 14.8), yel, 3.0)
	# outriggers
	for sy in [-1.0, 1.0]:
		S.fill(ci, Rect2(-20, sy * 9.0 - 1.0, 14, 2.0), Color(0.25, 0.26, 0.3))
		S.fill(ci, Rect2(-21, sy * 9.0 - 2.0, 3.0, 4.0), Color(0.5, 0.5, 0.55))
	# turntable and boom (swings a little as it lifts)
	var sw: float = sin(t * 0.9) * 0.12
	var base := Vector2(-6.0, 0.0)
	S.dot(ci, base, 5.0, Color(0.2, 0.2, 0.24))
	S.dot(ci, base, 3.6, Color(0.55, 0.57, 0.62))
	if hook == null:
		var tip := base + Vector2.from_angle(sw) * 26.0
		S.line(ci, base, tip, Color(0.22, 0.23, 0.27), 4.2)
		S.line(ci, base, tip, yel.lightened(0.1), 2.6)
		S.line(ci, tip, tip + Vector2(0, 7.0 + sin(t * 1.6) * 1.2), Color(0.1, 0.1, 0.12), 1.0)
	# cab
	S.rr(ci, Rect2(10, -8, 12, 16), yel.darkened(0.4), 3.2)
	S.rr(ci, Rect2(10.6, -7.4, 10.8, 14.8), Color(0.95, 0.5, 0.1), 3.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(16.5, -6.0), Vector2(20.5, -4.6), Vector2(20.5, 4.6), Vector2(16.5, 6.0)]), Color(0.5, 0.7, 0.85))
	S.fill(ci, Rect2(21.0, -6.8, 1.6, 2.2), Color(1.0, 0.96, 0.7))
	S.fill(ci, Rect2(21.0, 4.6, 1.6, 2.2), Color(1.0, 0.96, 0.7))
	_beacon(ci, Vector2(12.0, 0.0), t, 0.2)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if hook != null:                        # the boom reaches over the load, the cable hangs straight down
		var foot := pos + base.rotated(ang)
		var top: Vector2 = hook + Vector2(0, -20.0)
		S.seg(ci, foot + Vector2(5, 9), top + Vector2(16, 34), Color(0, 0, 0, 0.13), 4.0)
		S.seg(ci, foot, top, Color(0.2, 0.2, 0.24), 5.4)
		S.seg(ci, foot, top, yel, 3.6)
		S.seg(ci, foot.lerp(top, 0.5), top, yel.lightened(0.35), 2.0)
		for k in 5:
			var q := foot.lerp(top, 0.12 + k * 0.17)
			S.dot(ci, q, 1.0, Color(0.35, 0.27, 0.05))
		S.line(ci, top, hook, Color(0.08, 0.08, 0.1), 1.0)
		for sx in [-7.0, 7.0]:              # slings
			S.seg(ci, hook, hook + Vector2(sx, 5.0), Color(0.08, 0.08, 0.1), 0.8)
		S.dot(ci, hook, 1.8, Color(0.85, 0.2, 0.1))


## Long lorry with a low bed for a whole tram section, a red tractor in front.
static func lowloader(ci: CanvasItem, pos: Vector2, ang: float, t: float) -> void:
	_shadow(ci, pos + Vector2(-8, 0).rotated(ang), ang, Vector2(108, 20))
	var tyre := Color(0.07, 0.07, 0.09)
	for wx in [-59.0, -51.0, -43.0, 24.0, 38.0]:
		S.fill(ci, Rect2(wx, -10.5, 6.5, 3.0), tyre)
		S.fill(ci, Rect2(wx, 7.5, 6.5, 3.0), tyre)
	S.rr(ci, Rect2(-62, -8.8, 86, 17.6), Color(0.15, 0.16, 0.19), 2.5)
	S.rr(ci, Rect2(-61.2, -8.0, 84.4, 16.0), Color(0.36, 0.38, 0.42), 2.0)
	for sy in [-4.5, 4.5]:
		S.fill(ci, Rect2(-60, sy - 0.8, 82, 1.6), Color(0.62, 0.64, 0.68))
	for k in 4:                             # warning stripes at the tail
		S.fill(ci, Rect2(-62, -8.0 + k * 4.0, 2.0, 2.0), Color(1.0, 0.8, 0.1) if k % 2 == 0 else Color(0.8, 0.12, 0.1))
	S.rr(ci, Rect2(26, -8.6, 19, 17.2), Color(0.45, 0.06, 0.05), 3.2)
	S.rr(ci, Rect2(26.6, -8.0, 17.8, 16.0), Color(0.86, 0.2, 0.16), 3.0)
	S.rr(ci, Rect2(28.0, -6.4, 8.0, 12.8), Color(0.95, 0.34, 0.28), 2.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(38.5, -6.4), Vector2(42.6, -5.0), Vector2(42.6, 5.0), Vector2(38.5, 6.4)]), Color(0.5, 0.7, 0.85))
	S.fill(ci, Rect2(43.8, -7.2, 1.6, 2.4), Color(1.0, 0.96, 0.7))
	S.fill(ci, Rect2(43.8, 4.8, 1.6, 2.4), Color(1.0, 0.96, 0.7))
	_beacon(ci, Vector2(31.0, -4.0), t, 0.1)
	_beacon(ci, Vector2(31.0, 4.0), t, 0.6)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Flatbed truck carrying bridge material: load 0 = timber planks, 1 = steel beams.
static func flatbed(ci: CanvasItem, pos: Vector2, ang: float, t: float, load: int) -> void:
	_shadow(ci, pos, ang, Vector2(46, 18))
	var tyre := Color(0.07, 0.07, 0.09)
	for wx in [-17.0, -9.0, 12.0]:
		S.fill(ci, Rect2(wx, -10.0, 6.5, 3.0), tyre)
		S.fill(ci, Rect2(wx, 7.0, 6.5, 3.0), tyre)
	S.rr(ci, Rect2(-24, -8.5, 33, 17), Color(0.17, 0.18, 0.21), 3.0)
	S.rr(ci, Rect2(-23.2, -7.8, 31.4, 15.6), Color(0.32, 0.34, 0.38), 2.6)
	if load == 0:
		for k in 5:
			var yy: float = -6.6 + float(k) * 2.9
			S.fill(ci, Rect2(-22, yy, 29, 2.4), Color(0.72, 0.54, 0.34) if k % 2 == 0 else Color(0.62, 0.45, 0.28))
			S.line(ci, Vector2(-22, yy), Vector2(7, yy), Color(1, 1, 1, 0.18), 0.8)
	elif load == 2:       # broken concrete and asphalt
		for k in 14:
			var rx: float = -21.0 + fmod(float(k) * 7.3, 27.0)
			var ry: float = -6.0 + fmod(float(k) * 5.1, 12.0)
			S.fill(ci, Rect2(rx, ry, 4.5 + float(k % 3), 3.5 + float(k % 2)), Color(0.5, 0.5, 0.52) if k % 2 == 0 else Color(0.3, 0.3, 0.33))
	elif load == 1:
		for k in 3:
			var yy2: float = -6.0 + float(k) * 4.6
			S.fill(ci, Rect2(-22, yy2, 29, 3.2), Color(0.42, 0.46, 0.52))
			S.fill(ci, Rect2(-22, yy2, 29, 1.0), Color(0.7, 0.74, 0.8))
			S.fill(ci, Rect2(-22, yy2 + 2.4, 29, 0.8), Color(0.2, 0.22, 0.26))
	for k in (3 if load != 3 else 0):       # straps
		S.line(ci, Vector2(-16.0 + float(k) * 10.0, -8.0), Vector2(-16.0 + float(k) * 10.0, 8.0), Color(0.95, 0.5, 0.1, 0.9), 1.2)
	S.rr(ci, Rect2(9, -8, 13, 16), Color(0.05, 0.3, 0.6), 3.2)
	S.rr(ci, Rect2(9.6, -7.4, 11.8, 14.8), Color(0.2, 0.5, 0.88), 3.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(16.5, -6.0), Vector2(20.5, -4.6), Vector2(20.5, 4.6), Vector2(16.5, 6.0)]), Color(0.5, 0.7, 0.85))
	S.fill(ci, Rect2(21.4, -6.8, 1.6, 2.2), Color(1.0, 0.96, 0.7))
	S.fill(ci, Rect2(21.4, 4.6, 1.6, 2.2), Color(1.0, 0.96, 0.7))
	_beacon(ci, Vector2(12.0, 0.0), t, 0.6)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Technician's pickup (small, with a roof light bar and a ladder rack).
static func pickup(ci: CanvasItem, pos: Vector2, ang: float, t: float) -> void:
	_shadow(ci, pos, ang, Vector2(26, 13))
	S.fill(ci, Rect2(-12, -6.5, 3, 2.4), Color(0.07, 0.07, 0.09))
	S.fill(ci, Rect2(-12, 4.1, 3, 2.4), Color(0.07, 0.07, 0.09))
	S.fill(ci, Rect2(5, -6.5, 3, 2.4), Color(0.07, 0.07, 0.09))
	S.fill(ci, Rect2(5, 4.1, 3, 2.4), Color(0.07, 0.07, 0.09))
	S.rr(ci, Rect2(-13, -6, 15, 12), Color(0.82, 0.84, 0.88), 2.0)          # bed
	S.line(ci, Vector2(-12, -3), Vector2(1, -3), Color(0.65, 0.5, 0.2), 1.4)   # ladder rack
	S.line(ci, Vector2(-12, 3), Vector2(1, 3), Color(0.65, 0.5, 0.2), 1.4)
	for k in 4:
		S.line(ci, Vector2(-10.0 + float(k) * 3.6, -3), Vector2(-10.0 + float(k) * 3.6, 3), Color(0.65, 0.5, 0.2), 1.0)
	S.rr(ci, Rect2(1, -6, 11, 12), Color(0.95, 0.5, 0.1), 2.6)               # cab
	ci.draw_colored_polygon(PackedVector2Array([Vector2(7.5, -4.6), Vector2(11, -3.6), Vector2(11, 3.6), Vector2(7.5, 4.6)]), Color(0.5, 0.7, 0.85))
	S.fill(ci, Rect2(11.4, -5.4, 1.2, 1.8), Color(1.0, 0.96, 0.7))
	S.fill(ci, Rect2(11.4, 3.6, 1.2, 1.8), Color(1.0, 0.96, 0.7))
	_beacon(ci, Vector2(3.0, 0.0), t, 0.1)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func paver(ci: CanvasItem, pos: Vector2, ang: float, t: float) -> void:
	_shadow(ci, pos, ang, Vector2(46, 18))
	var tyre := Color(0.07, 0.07, 0.09)
	for wx in [-17.0, -9.0, 12.0]:
		S.fill(ci, Rect2(wx, -10.0, 6.5, 3.0), tyre)
		S.fill(ci, Rect2(wx, 7.0, 6.5, 3.0), tyre)
		S.fill(ci, Rect2(wx + 1.5, -9.5, 3.5, 1.8), Color(0.5, 0.52, 0.56))
		S.fill(ci, Rect2(wx + 1.5, 7.7, 3.5, 1.8), Color(0.5, 0.52, 0.56))
	# dump bed
	S.rr(ci, Rect2(-23, -8.5, 31, 17), Color(0.17, 0.18, 0.21), 3.0)
	S.rr(ci, Rect2(-22.2, -7.8, 29.4, 15.6), Color(0.3, 0.32, 0.36), 2.6)
	S.rr(ci, Rect2(-20.5, -6.2, 26, 12.4), Color(0.05, 0.05, 0.06), 2.0)         # hot asphalt load
	for k in 5:
		var yy: float = -5.0 + float(k) * 2.5
		S.line(ci, Vector2(-19.5, yy), Vector2(4.0, yy + sin(t * 2.0 + float(k)) * 0.5), Color(0.2, 0.2, 0.25), 0.8)
	S.fill(ci, Rect2(-20.5, -6.2, 26, 1.4), Color(1.0, 0.45, 0.1, 0.35))               # glowing edge
	S.fill(ci, Rect2(-20.5, 4.8, 26, 1.4), Color(1.0, 0.45, 0.1, 0.25))
	for k in 4:
		S.line(ci, Vector2(-14.0 + float(k) * 7.0, -8.0), Vector2(-14.0 + float(k) * 7.0, 8.0), Color(0, 0, 0, 0.25), 1.0)
	# rear spreader (screed)
	S.rr(ci, Rect2(-27, -9.5, 5, 19), Color(0.35, 0.36, 0.4), 1.6)
	S.fill(ci, Rect2(-27, -9.5, 1.4, 19), Color(0.15, 0.15, 0.18))
	S.fill(ci, Rect2(-26.5, -2.5, 4.5, 5), Color(0.08, 0.08, 0.1))
	# cab
	S.rr(ci, Rect2(9, -8, 13, 16), Color(0.7, 0.32, 0.05), 3.2)
	S.rr(ci, Rect2(9.6, -7.4, 11.8, 14.8), Color(1.0, 0.55, 0.1), 3.0)
	S.rr(ci, Rect2(10.4, -7.0, 8.5, 5.0), Color(1.0, 0.72, 0.3), 2.4)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(16.5, -6.0), Vector2(20.5, -4.6), Vector2(20.5, 4.6), Vector2(16.5, 6.0)]), Color(0.5, 0.7, 0.85))
	S.line(ci, Vector2(17.0, -4.6), Vector2(20.0, -3.6), Color(1, 1, 1, 0.55), 1.0)
	S.fill(ci, Rect2(11.0, -5.0, 4.5, 10), Color(0.15, 0.17, 0.2))
	S.fill(ci, Rect2(21.4, -6.8, 1.6, 2.2), Color(1.0, 0.96, 0.7))
	S.fill(ci, Rect2(21.4, 4.6, 1.6, 2.2), Color(1.0, 0.96, 0.7))
	_beacon(ci, Vector2(12.0, 0.0), t, 0.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func roller(ci: CanvasItem, pos: Vector2, ang: float, t: float, moving: bool = true) -> void:
	var jit: float = sin(t * 70.0) * 0.5 if moving else 0.0
	_shadow(ci, pos + Vector2(0, jit), ang, Vector2(34, 19))
	var blue := Color(0.2, 0.5, 0.88)
	# drums (axis across the direction of travel)
	for dx in [9.5, -16.0]:
		S.rr(ci, Rect2(dx, -9.5, 8, 19), Color(0.35, 0.37, 0.42), 2.0)
		S.rr(ci, Rect2(dx + 0.5, -9.0, 4.4, 18), Color(0.82, 0.84, 0.88), 2.0)
		S.rr(ci, Rect2(dx + 4.4, -9.0, 3.1, 18), Color(0.55, 0.57, 0.62), 2.0)
		for k in 4:
			S.line(ci, Vector2(dx + 0.8, -6.5 + float(k) * 4.4), Vector2(dx + 7.0, -6.5 + float(k) * 4.4), Color(0, 0, 0, 0.12), 0.8)
	S.line(ci, Vector2(9.0, -8), Vector2(2, -6), Color(0.2, 0.2, 0.24), 2.0)
	S.line(ci, Vector2(9.0, 8), Vector2(2, 6), Color(0.2, 0.2, 0.24), 2.0)
	S.rr(ci, Rect2(-10, -6.5, 20, 13), blue.darkened(0.35), 3.0)
	S.rr(ci, Rect2(-9.4, -5.9, 18.8, 11.8), blue, 3.0)
	S.rr(ci, Rect2(-8.6, -5.5, 17, 4.2), blue.lightened(0.25), 2.4)
	# hood, seat and canopy
	S.rr(ci, Rect2(2.0, -4.2, 7, 8.4), blue.lightened(0.08), 2.0)
	S.fill(ci, Rect2(-6.5, -3.0, 5, 6), Color(0.12, 0.12, 0.14))
	S.fill(ci, Rect2(-8.0, -5.2, 11.0, 10.4), Color(0.9, 0.9, 0.92, 0.92))
	S.fill(ci, Rect2(-8.0, -5.2, 11.0, 2.0), Color(1, 1, 1, 0.9))
	S.fill(ci, Rect2(-8.0, 3.2, 11.0, 2.0), Color(0.7, 0.72, 0.76))
	S.fill(ci, Rect2(-7.5, -4.6, 1.2, 1.2), Color(0.3, 0.3, 0.34))
	S.fill(ci, Rect2(1.5, -4.6, 1.2, 1.2), Color(0.3, 0.3, 0.34))
	_beacon(ci, Vector2(-3.0, 0.0), t, 0.25)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Excavator: tracked body, cab, and a boom with a bucket that digs in and pulls back while it works.
static func excavator(ci: CanvasItem, pos: Vector2, ang: float, t: float, working: bool = false) -> void:
	_shadow(ci, pos, ang, Vector2(36, 24))
	var org := Color(0.95, 0.5, 0.1)
	var tread: float = fmod(t * 40.0, 3.0) if not working else 0.0
	for sy in [-11.5, 6.5]:
		S.rr(ci, Rect2(-15, sy, 28, 5.5), Color(0.1, 0.1, 0.12), 2.0)
		for k in 10:
			var tx: float = -14.0 + float(k) * 3.0 + tread
			if tx > -14.0 and tx < 12.5:
				S.line(ci, Vector2(tx, sy + 0.5), Vector2(tx, sy + 5.0), Color(0.32, 0.32, 0.36), 1.0)
	# upper body, counterweight and cab
	S.rr(ci, Rect2(-13, -8, 22, 16), org.darkened(0.35), 3.0)
	S.rr(ci, Rect2(-12.4, -7.4, 20.8, 14.8), org, 3.0)
	S.rr(ci, Rect2(-11.5, -7.0, 19, 4.6), org.lightened(0.25), 2.5)
	S.rr(ci, Rect2(-14.5, -6.0, 5, 12), Color(0.22, 0.22, 0.26), 2.0)             # counterweight
	S.rr(ci, Rect2(-3.0, -7.4, 10, 8.4), Color(0.15, 0.18, 0.22), 2.0)
	S.rr(ci, Rect2(-2.3, -6.8, 8.6, 7.2), Color(0.45, 0.62, 0.78), 1.8)
	S.fill(ci, Rect2(-2.3, -6.8, 8.6, 1.8), Color(1, 1, 1, 0.3))
	_beacon(ci, Vector2(-8.0, 3.0), t, 0.0)
	# boom + stick + bucket
	var reach: float = 22.0
	var bucket_open: float = 0.0
	if working:
		var ph: float = fmod(t * 1.7, 1.0)
		reach = 22.0 + sin(ph * TAU) * 5.5
		bucket_open = 0.5 + 0.5 * sin(ph * TAU)
	var base := Vector2(6.0, 4.0)
	var mid := base + Vector2(reach * 0.55, -3.5)
	var tip := base + Vector2(reach, -1.0)
	S.line(ci, base, mid, Color(0.7, 0.34, 0.06), 4.2)
	S.line(ci, base, mid, org, 2.8)
	S.line(ci, mid, tip, Color(0.3, 0.3, 0.34), 3.2)
	S.line(ci, mid, tip, Color(0.58, 0.6, 0.65), 1.6)
	var bw: float = 6.0 + bucket_open * 3.0
	ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-2, -bw * 0.5), tip + Vector2(5, -bw * 0.38), tip + Vector2(5, bw * 0.38), tip + Vector2(-2, bw * 0.5)]), Color(0.33, 0.34, 0.38))
	ci.draw_polyline(PackedVector2Array([tip + Vector2(-2, -bw * 0.5), tip + Vector2(5, -bw * 0.38), tip + Vector2(5, bw * 0.38), tip + Vector2(-2, bw * 0.5)]), Color(0.75, 0.77, 0.8), 1.0)
	for k in 3:
		S.line(ci, tip + Vector2(5, -bw * 0.3 + float(k) * bw * 0.3), tip + Vector2(7.5, -bw * 0.3 + float(k) * bw * 0.3), Color(0.85, 0.85, 0.88), 1.2)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Rock breaker: a heavy truck with a hydraulic hammer that pounds the stone.
static func breaker(ci: CanvasItem, pos: Vector2, ang: float, t: float, working: bool = false) -> void:
	var shake: float = sin(t * 60.0) * 0.6 if working else 0.0
	_shadow(ci, pos + Vector2(0, shake), ang, Vector2(40, 19))
	var tyre := Color(0.07, 0.07, 0.09)
	for wx in [-16.0, -7.0, 10.0]:
		S.fill(ci, Rect2(wx, -10.4, 7, 3.2), tyre)
		S.fill(ci, Rect2(wx, 7.2, 7, 3.2), tyre)
	var blu := Color(0.28, 0.45, 0.66)
	S.rr(ci, Rect2(-20, -8, 28, 16), blu.darkened(0.4), 3.0)
	S.rr(ci, Rect2(-19.4, -7.4, 26.8, 14.8), blu, 3.0)
	S.rr(ci, Rect2(-18.5, -7.0, 24, 4.4), blu.lightened(0.22), 2.4)
	S.fill(ci, Rect2(-17.0, -2.0, 18, 4.0), Color(0.2, 0.2, 0.24))                    # hydraulic power pack
	for k in 4:
		S.line(ci, Vector2(-15.0 + float(k) * 4.2, -1.6), Vector2(-15.0 + float(k) * 4.2, 1.6), Color(0.5, 0.5, 0.55), 1.0)
	# cab
	S.rr(ci, Rect2(8, -7.5, 11, 15), Color(0.82, 0.62, 0.08), 3.0)
	S.rr(ci, Rect2(8.6, -6.9, 9.8, 13.8), Color(1.0, 0.8, 0.15), 2.8)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(14.0, -6.0), Vector2(18.0, -4.6), Vector2(18.0, 4.6), Vector2(14.0, 6.0)]), Color(0.5, 0.7, 0.85))
	_beacon(ci, Vector2(10.0, 0.0), t, 0.3)
	# articulated arm with the hammer
	var drop: float = 0.0
	if working:
		drop = absf(sin(t * 16.0)) * 5.0
	var a0 := Vector2(18.0, 0.0)
	var a1 := Vector2(26.0, 0.0)
	var tip := Vector2(31.0 + drop * 0.6, 0.0)
	S.line(ci, a0, a1, Color(0.2, 0.2, 0.24), 4.0)
	S.line(ci, a0, a1, Color(0.95, 0.6, 0.1), 2.4)
	S.fill(ci, Rect2(a1.x - 1.0, -2.6, 7.0, 5.2), Color(0.22, 0.22, 0.26))
	S.line(ci, Vector2(a1.x + 3.0, 0), tip + Vector2(2, 0), Color(0.75, 0.77, 0.82), 2.2)   # moil point
	if working and drop > 3.0:
		S.dot(ci, tip + Vector2(4.0, 0), 3.2, Color(1.0, 0.9, 0.5, 0.85))
		S.dot(ci, tip + Vector2(4.0, 0), 1.6, Color(1, 1, 1, 0.95))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func cone(ci: CanvasItem, p: Vector2) -> void:
	S.dot(ci, p + Vector2(0.5, 1.5), 3.0, Color(0, 0, 0, 0.3))
	S.fill(ci, Rect2(p + Vector2(-3.0, -1.2), Vector2(6, 2.6)), Color(0.2, 0.2, 0.22))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8.0), p + Vector2(-2.8, 0.2), p + Vector2(2.8, 0.2)]), Color(1.0, 0.5, 0.1))
	S.line(ci, p + Vector2(-1.6, -3.6), p + Vector2(1.6, -3.6), Color(1, 1, 1, 0.95), 1.2)
	S.line(ci, p + Vector2(-2.2, -1.4), p + Vector2(2.2, -1.4), Color(1, 1, 1, 0.9), 1.2)
