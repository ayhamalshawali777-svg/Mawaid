extends RefCounted
## Vector icons drawn in code. Icons.draw(canvas_item, id, center, half_size, color).
## Used by the HUD, toolbar, menus and the illustrated help so no image assets are needed.

const FLAME := [Vector2(0.0, -1.0), Vector2(0.30, -0.48), Vector2(0.38, -0.12), Vector2(0.54, -0.32), Vector2(0.68, 0.14), Vector2(0.52, 0.58), Vector2(0.20, 0.84),
	Vector2(-0.20, 0.84), Vector2(-0.52, 0.58), Vector2(-0.66, 0.10), Vector2(-0.44, -0.34), Vector2(-0.30, -0.10), Vector2(-0.18, -0.54)]

static var _sb := StyleBoxFlat.new()


static func rr(ci: CanvasItem, rect: Rect2, col: Color, radius: float = 4.0) -> void:
	_sb.bg_color = col
	_sb.set_corner_radius_all(int(radius))
	_sb.border_width_left = 0
	_sb.border_width_right = 0
	_sb.border_width_top = 0
	_sb.border_width_bottom = 0
	ci.draw_style_box(_sb, rect)


## Cheap chamfered "rounded" rectangle (single polygon) for things drawn many times per frame, e.g. cars.
static func rrp(ci: CanvasItem, r: Rect2, col: Color, cut: float = 2.0) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	cut = minf(cut, minf(w, h) * 0.45)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x + cut, y), Vector2(x + w - cut, y), Vector2(x + w, y + cut), Vector2(x + w, y + h - cut), Vector2(x + w - cut, y + h), Vector2(x + cut, y + h), Vector2(x, y + h - cut), Vector2(x, y + cut)]), col)


static func _poly(ci: CanvasItem, pts: Array, c: Vector2, r: float, col: Color) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + (p as Vector2) * r)
	ci.draw_colored_polygon(out, col)


static func _drop(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	ci.draw_circle(p + Vector2(0, s * 0.35), s * 0.55, col)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.95), p + Vector2(-s * 0.5, s * 0.2), p + Vector2(s * 0.5, s * 0.2)]), col)


static func star_points(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + float(i) * PI / 5.0
		var rad := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	return pts


## Draws icon `id` centred at `c`, fitting a square of side 2*r.
static func draw(ci: CanvasItem, id: String, c: Vector2, r: float, col: Color = Color.WHITE) -> void:
	match id:
		"radar":
			ci.draw_line(c + Vector2(-r * 0.1, 0), c + Vector2(-r * 0.1, r), Color(0.75, 0.78, 0.84), r * 0.2)
			rr(ci, Rect2(c.x - r * 0.95, c.y - r * 0.8, r * 1.5, r * 0.95), Color(0.96, 0.97, 0.99), r * 0.2)
			ci.draw_rect(Rect2(c.x - r * 0.95, c.y - r * 0.12, r * 1.5, r * 0.16), Color(1.0, 0.72, 0.1))
			ci.draw_circle(c + Vector2(r * 0.12, -r * 0.42), r * 0.27, Color(0.08, 0.1, 0.15))
			ci.draw_circle(c + Vector2(r * 0.12, -r * 0.42), r * 0.17, Color(0.25, 0.5, 0.85))
			for k in 3:
				var a := -0.6 + k * 0.6
				ci.draw_line(c + Vector2(r * 0.62, -r * 0.35) + Vector2(cos(a), sin(a)) * r * 0.12, c + Vector2(r * 0.62, -r * 0.35) + Vector2(cos(a), sin(a)) * r * 0.46, Color(1, 0.92, 0.5), r * 0.12)
		"rail":
			for k in 4:
				ci.draw_rect(Rect2(c.x - r + k * r * 0.54, c.y - r * 0.68, r * 0.26, r * 1.36), Color(0.62, 0.45, 0.3))
			for s in [-0.36, 0.36]:
				ci.draw_line(c + Vector2(-r * 1.08, r * s), c + Vector2(r * 1.02, r * s), Color(0.35, 0.37, 0.42), r * 0.26)
				ci.draw_line(c + Vector2(-r * 1.08, r * s - r * 0.04), c + Vector2(r * 1.02, r * s - r * 0.04), Color(0.88, 0.9, 0.94), r * 0.13)
		"stop":
			ci.draw_rect(Rect2(c.x - r, c.y + r * 0.72, r * 2.0, r * 0.24), Color(0.8, 0.78, 0.74))
			ci.draw_rect(Rect2(c.x - r * 0.85, c.y - r * 0.4, r * 1.2, r * 1.12), Color(0.6, 0.82, 0.92, 0.5))
			for x in [-0.85, 0.35]:
				ci.draw_line(c + Vector2(r * x, -r * 0.4), c + Vector2(r * x, r * 0.72), Color(0.85, 0.88, 0.92), r * 0.12)
			rr(ci, Rect2(c.x - r, c.y - r * 0.68, r * 1.5, r * 0.32), Color(0.3, 0.68, 0.86), r * 0.1)
			ci.draw_rect(Rect2(c.x - r * 0.62, c.y + r * 0.22, r * 0.76, r * 0.16), Color(0.75, 0.52, 0.3))
			ci.draw_line(c + Vector2(r * 0.8, -r * 0.5), c + Vector2(r * 0.8, r * 0.72), Color(0.85, 0.88, 0.92), r * 0.12)
			ci.draw_circle(c + Vector2(r * 0.8, -r * 0.62), r * 0.32, Color(0.15, 0.5, 0.9))
			ci.draw_circle(c + Vector2(r * 0.8, -r * 0.62), r * 0.13, Color.WHITE)
		"ambulance":
			rr(ci, Rect2(c.x - r, c.y - r * 0.62, r * 1.34, r * 1.12), Color(0.97, 0.97, 1.0, col.a), r * 0.16)
			rr(ci, Rect2(c.x + r * 0.22, c.y - r * 0.26, r * 0.78, r * 0.76), Color(0.97, 0.97, 1.0, col.a), r * 0.16)
			_poly(ci, [Vector2(0.42, -0.16), Vector2(0.72, -0.16), Vector2(0.9, 0.14), Vector2(0.42, 0.14)], c, r, Color(0.35, 0.55, 0.75, col.a))
			ci.draw_rect(Rect2(c.x - r * 0.52, c.y - r * 0.2, r * 0.62, r * 0.22), Color(0.92, 0.16, 0.16, col.a))
			ci.draw_rect(Rect2(c.x - r * 0.32, c.y - r * 0.4, r * 0.22, r * 0.62), Color(0.92, 0.16, 0.16, col.a))
			ci.draw_rect(Rect2(c.x - r * 0.08, c.y - r * 0.8, r * 0.34, r * 0.18), Color(0.3, 0.55, 1.0, col.a))
			for wx in [-0.52, 0.52]:
				ci.draw_circle(c + Vector2(wx * r, r * 0.52), r * 0.24, Color(0.1, 0.11, 0.15, col.a))
				ci.draw_circle(c + Vector2(wx * r, r * 0.52), r * 0.1, Color(0.7, 0.72, 0.78, col.a))
		"firetruck":
			var red := Color(0.88, 0.13, 0.12, col.a)
			rr(ci, Rect2(c.x - r, c.y - r * 0.46, r * 1.42, r * 0.98), red, r * 0.1)
			rr(ci, Rect2(c.x + r * 0.3, c.y - r * 0.52, r * 0.72, r * 1.04), red, r * 0.14)
			_poly(ci, [Vector2(0.62, -0.36), Vector2(0.9, -0.36), Vector2(0.95, 0.02), Vector2(0.62, 0.02)], c, r, Color(0.7, 0.88, 1.0, col.a))
			for k in 2:
				ci.draw_rect(Rect2(c.x - r * 0.88 + k * r * 0.56, c.y - r * 0.28, r * 0.46, r * 0.44), Color(0.82, 0.85, 0.9, col.a))
			ci.draw_rect(Rect2(c.x - r, c.y + r * 0.24, r * 2.0, r * 0.12), Color(1, 1, 1, col.a))
			for y in [-0.82, -0.6]:
				ci.draw_line(c + Vector2(-r * 0.98, r * y), c + Vector2(r * 0.42, r * y), Color(0.9, 0.92, 0.95, col.a), r * 0.08)
			for k in 6:
				ci.draw_line(c + Vector2(r * (-0.86 + k * 0.24), -r * 0.82), c + Vector2(r * (-0.86 + k * 0.24), -r * 0.6), Color(0.9, 0.92, 0.95, col.a), r * 0.07)
			ci.draw_rect(Rect2(c.x + r * 0.56, c.y - r * 0.7, r * 0.3, r * 0.18), Color(0.3, 0.55, 1.0, col.a))
			for wx in [-0.56, 0.6]:
				ci.draw_circle(c + Vector2(wx * r, r * 0.54), r * 0.24, Color(0.1, 0.11, 0.15, col.a))
				ci.draw_circle(c + Vector2(wx * r, r * 0.54), r * 0.1, Color(0.7, 0.72, 0.78, col.a))
		"flame":
			_poly(ci, FLAME, c + Vector2(0, r * 0.05), r, Color(0.98, 0.33, 0.08, col.a))
			_poly(ci, FLAME, c + Vector2(0, r * 0.36), r * 0.58, Color(1.0, 0.8, 0.22, col.a))
		"perk":                       # a hand of cards
			for k in 3:
				ci.draw_set_transform(c + Vector2((k - 1) * r * 0.42, absf(k - 1.0) * r * 0.12), (k - 1) * 0.3, Vector2.ONE)
				rr(ci, Rect2(-r * 0.44, -r * 0.74, r * 0.88, r * 1.42), Color(0.1, 0.13, 0.2, col.a), r * 0.16)
				rr(ci, Rect2(-r * 0.37, -r * 0.67, r * 0.74, r * 1.28), [Color(0.45, 0.72, 1.0, col.a), Color(0.5, 0.9, 0.6, col.a), Color(1.0, 0.8, 0.3, col.a)][k], r * 0.12)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw(ci, "star", c + Vector2(r * 0.5, r * 0.02), r * 0.26, Color(1, 1, 1, col.a))
		"heat":                       # three roads: free, busy, jammed
			for k in 3:
				rr(ci, Rect2(c.x - r * 0.92 + k * r * 0.66, c.y - r * 0.9, r * 0.52, r * 1.8), Color([Color(0.3, 0.88, 0.42), Color(1.0, 0.82, 0.2), Color(1.0, 0.3, 0.24)][k], col.a), r * 0.12)
				for j in 3:
					ci.draw_rect(Rect2(c.x - r * 0.71 + k * r * 0.66, c.y - r * 0.72 + j * r * 0.56, r * 0.1, r * 0.32), Color(0.12, 0.15, 0.2, 0.75 * col.a))
		"album":
			rr(ci, Rect2(c.x - r * 0.82, c.y - r * 0.92, r * 1.64, r * 1.84), Color(0.62, 0.32, 0.2, col.a), r * 0.18)
			rr(ci, Rect2(c.x - r * 0.52, c.y - r * 0.8, r * 1.24, r * 1.6), Color(0.96, 0.93, 0.85, col.a), r * 0.1)
			ci.draw_circle(c + Vector2(-r * 0.12, -r * 0.34), r * 0.27, Color(0.93, 0.36, 0.34, col.a))
			ci.draw_circle(c + Vector2(r * 0.42, -r * 0.02), r * 0.24, Color(0.3, 0.62, 0.95, col.a))
			draw(ci, "star", c + Vector2(-r * 0.04, r * 0.42), r * 0.3, Color(0.98, 0.72, 0.18, col.a))
		"film":
			rr(ci, Rect2(c.x - r * 0.95, c.y - r * 0.7, r * 1.9, r * 1.4), col, r * 0.16)
			for k in 5:
				for y in [-0.6, 0.42]:
					ci.draw_rect(Rect2(c.x - r * 0.84 + k * r * 0.37, c.y + r * y, r * 0.2, r * 0.18), Color(0.1, 0.13, 0.19))
			_poly(ci, [Vector2(-0.22, -0.36), Vector2(0.42, 0.0), Vector2(-0.22, 0.36)], c, r, Color(0.1, 0.13, 0.19))
		"tram":
			_mini_tram(ci, c + Vector2(0, -r * 0.02), r * 1.02, Color(0.93, 0.25, 0.22) if col == Color.WHITE else col, Color(0.88, 0.95, 1.0) if col == Color.WHITE else Color.WHITE)
		"undo":
			ci.draw_arc(c + Vector2(r * 0.05, r * 0.12), r * 0.62, -PI * 0.75, PI * 0.62, 24, col, r * 0.24, true)
			_poly(ci, [Vector2(-0.95, -0.42), Vector2(-0.12, -0.95), Vector2(-0.1, 0.12)], c, r, col)
		"back":
			ci.draw_line(c + Vector2(r * 0.8, 0), c + Vector2(-r * 0.6, 0), col, r * 0.26, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.1, -r * 0.65), c + Vector2(-r * 0.75, 0), c + Vector2(-r * 0.1, r * 0.65)]), col, r * 0.26, true)
		"power":
			_poly(ci, [Vector2(0.28, -1.0), Vector2(-0.62, 0.16), Vector2(-0.04, 0.16), Vector2(-0.26, 1.0), Vector2(0.62, -0.22), Vector2(0.06, -0.22)], c, r, col)
		"road":
			rr(ci, Rect2(c.x - r, c.y - r * 0.55, r * 2.0, r * 1.1), Color(0.3, 0.32, 0.38), r * 0.18)
			ci.draw_line(c + Vector2(-r, -r * 0.55), c + Vector2(r, -r * 0.55), Color(0.78, 0.8, 0.86), r * 0.12)
			ci.draw_line(c + Vector2(-r, r * 0.55), c + Vector2(r, r * 0.55), Color(0.78, 0.8, 0.86), r * 0.12)
			for k in 3:
				ci.draw_line(c + Vector2(-r * 0.85 + k * r * 0.62, 0), c + Vector2(-r * 0.5 + k * r * 0.62, 0), Color(1, 1, 1, 0.85), r * 0.12)
		"avenue":
			rr(ci, Rect2(c.x - r, c.y - r * 0.75, r * 2.0, r * 1.5), Color(0.2, 0.22, 0.28), r * 0.18)
			ci.draw_line(c + Vector2(-r, -r * 0.08), c + Vector2(r, -r * 0.08), Color(1.0, 0.84, 0.25), r * 0.1)
			ci.draw_line(c + Vector2(-r, r * 0.08), c + Vector2(r, r * 0.08), Color(1.0, 0.84, 0.25), r * 0.1)
			ci.draw_line(c + Vector2(-r, -r * 0.7), c + Vector2(r, -r * 0.7), Color(0.85, 0.87, 0.92), r * 0.1)
			ci.draw_line(c + Vector2(-r, r * 0.7), c + Vector2(r, r * 0.7), Color(0.85, 0.87, 0.92), r * 0.1)
		"signal":
			rr(ci, Rect2(c.x - r * 0.42, c.y - r, r * 0.84, r * 2.0), Color(0.12, 0.13, 0.17), r * 0.3)
			ci.draw_circle(c + Vector2(0, -r * 0.58), r * 0.25, Color(0.95, 0.25, 0.22))
			ci.draw_circle(c + Vector2(0, 0), r * 0.25, Color(0.5, 0.42, 0.15))
			ci.draw_circle(c + Vector2(0, r * 0.58), r * 0.25, Color(0.4, 0.95, 0.5))
		"round":
			ci.draw_arc(c, r * 0.64, 0, TAU, 32, Color(0.3, 0.32, 0.38), r * 0.5)
			ci.draw_circle(c, r * 0.36, Color(0.33, 0.62, 0.34))
			ci.draw_arc(c, r * 0.64, 0.3, 2.4, 14, Color(1, 1, 1, 0.9), r * 0.1)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(cos(2.5), sin(2.5)) * r * 0.64 + Vector2(-r * 0.2, -r * 0.18), c + Vector2(cos(2.5), sin(2.5)) * r * 0.64 + Vector2(r * 0.22, -r * 0.14), c + Vector2(cos(2.5), sin(2.5)) * r * 0.64 + Vector2(0, r * 0.26)]), Color(1, 1, 1, 0.9))
		"bridge":
			rr(ci, Rect2(c.x - r, c.y + r * 0.1, r * 2.0, r * 0.85), Color(0.35, 0.65, 0.92), r * 0.12)
			ci.draw_arc(c + Vector2(0, r * 0.75), r * 0.5, PI, TAU, 14, Color(0.3, 0.2, 0.12), r * 0.14)
			rr(ci, Rect2(c.x - r, c.y - r * 0.4, r * 2.0, r * 0.55), Color(0.72, 0.55, 0.34), r * 0.1)
			ci.draw_line(c + Vector2(-r, -r * 0.4), c + Vector2(r, -r * 0.4), Color(0.4, 0.28, 0.16), r * 0.14)
			for k in 4:
				ci.draw_line(c + Vector2(-r * 0.7 + k * r * 0.47, -r * 0.35), c + Vector2(-r * 0.7 + k * r * 0.47, r * 0.1), Color(0.5, 0.37, 0.22), r * 0.07)
		"erase":    # demolition: wrecking ball on a chain, rubble at the foot
			var pivot := c + Vector2(r * 0.7, -r * 0.85)
			var ball := c + Vector2(-r * 0.3, r * 0.2)
			ci.draw_line(c + Vector2(r * 0.95, r * 0.9), pivot, Color(0.95, 0.75, 0.2), r * 0.2)             # crane arm
			ci.draw_line(pivot, ball, Color(0.78, 0.8, 0.86), r * 0.1)                                         # chain
			ci.draw_circle(ball, r * 0.56, Color(0.08, 0.09, 0.12))
			ci.draw_circle(ball, r * 0.5, Color(0.72, 0.75, 0.83))
			ci.draw_circle(ball + Vector2(r * 0.12, r * 0.12), r * 0.28, Color(0.5, 0.53, 0.62))
			ci.draw_circle(ball + Vector2(-r * 0.17, -r * 0.17), r * 0.14, Color(1, 1, 1, 0.9))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r, r * 0.95), c + Vector2(-r * 0.75, r * 0.62), c + Vector2(-r * 0.5, r * 0.95)]), Color(0.95, 0.62, 0.42))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.1, r * 0.95), c + Vector2(r * 0.15, r * 0.7), c + Vector2(r * 0.4, r * 0.95)]), Color(0.85, 0.86, 0.9))
		"oneway":
			rr(ci, Rect2(c.x - r, c.y - r * 0.5, r * 2.0, r), Color(0.3, 0.32, 0.38), r * 0.14)
			ci.draw_line(c + Vector2(-r * 0.7, 0), c + Vector2(r * 0.25, 0), Color(1, 1, 1), r * 0.2)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.15, -r * 0.4), c + Vector2(r * 0.85, 0), c + Vector2(r * 0.15, r * 0.4)]), Color(1, 1, 1))
		"vip":
			_poly(ci, [Vector2(-0.8, 0.5), Vector2(-0.8, -0.45), Vector2(-0.4, -0.05), Vector2(0, -0.7), Vector2(0.4, -0.05), Vector2(0.8, -0.45), Vector2(0.8, 0.5)], c, r, Color(1.0, 0.82, 0.25))
			ci.draw_rect(Rect2(c.x - r * 0.8, c.y + r * 0.55, r * 1.6, r * 0.22), Color(0.85, 0.62, 0.15))
		"combo":
			ci.draw_circle(c + Vector2(-r * 0.45, 0), r * 0.42, Color(0.31, 0.55, 1.0))
			ci.draw_circle(c + Vector2(r * 0.45, 0), r * 0.42, Color(0.24, 0.78, 0.85))
			ci.draw_line(c + Vector2(-r * 0.1, 0), c + Vector2(r * 0.1, 0), Color.WHITE, r * 0.18)
		"bolt":
			_poly(ci, [Vector2(0.25, -1), Vector2(-0.6, 0.1), Vector2(-0.05, 0.1), Vector2(-0.25, 1), Vector2(0.6, -0.2), Vector2(0.05, -0.2)], c, r, Color(1.0, 0.9, 0.3))
		"party":
			_poly(ci, [Vector2(-0.8, 0.8), Vector2(-0.1, -0.7), Vector2(0.7, 0.1)], c, r, Color(1.0, 0.55, 0.85))
			ci.draw_circle(c + Vector2(0.45, -0.6) * r, r * 0.14, Color(1, 0.9, 0.3))
			ci.draw_circle(c + Vector2(0.75, -0.2) * r, r * 0.12, Color(0.4, 0.9, 1.0))
			ci.draw_circle(c + Vector2(0.1, -0.95) * r, r * 0.12, Color(0.5, 1.0, 0.5))
		"bay":
			rr(ci, Rect2(c.x - r * 0.7, c.y - r * 0.85, r * 1.4, r * 1.7), Color(0.14, 0.16, 0.22), r * 0.2)
			ci.draw_line(c + Vector2(-r * 0.35, 0), c + Vector2(r * 0.35, 0), Color(0.5, 1, 0.65), r * 0.22)
			ci.draw_line(c + Vector2(0, -r * 0.35), c + Vector2(0, r * 0.35), Color(0.5, 1, 0.65), r * 0.22)
		"turbo":
			_poly(ci, [Vector2(0.2, -1), Vector2(-0.6, 0.12), Vector2(-0.08, 0.12), Vector2(-0.24, 1), Vector2(0.62, -0.22), Vector2(0.08, -0.22)], c, r, Color(1.0, 0.82, 0.2))
		"t0", "type0":  # repair: wrench
			ci.draw_line(c + Vector2(-0.65, 0.65) * r, c + Vector2(0.3, -0.3) * r, col, r * 0.3)
			ci.draw_arc(c + Vector2(0.42, -0.42) * r, r * 0.34, -PI / 4.0 + 0.8, -PI / 4.0 + TAU - 0.8, 16, col, r * 0.26)
		"t1", "type1":  # fuel pump
			rr(ci, Rect2(c.x - r * 0.6, c.y - r * 0.85, r * 0.85, r * 1.7), col, r * 0.14)
			rr(ci, Rect2(c.x - r * 0.45, c.y - r * 0.68, r * 0.55, r * 0.5), Color(0, 0, 0, 0.35), r * 0.08)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0.25, -0.1) * r, c + Vector2(0.62, -0.1) * r, c + Vector2(0.62, 0.55) * r]), col, r * 0.14)
			_drop(ci, c + Vector2(-0.18, 0.28) * r, r * 0.28, Color(0, 0, 0, 0.35))
		"t2", "type2":  # charge: plug + bolt
			_poly(ci, [Vector2(0.2, -0.95), Vector2(-0.55, 0.1), Vector2(-0.06, 0.1), Vector2(-0.22, 0.95), Vector2(0.58, -0.2), Vector2(0.08, -0.2)], c, r, col)
		"t3", "type3":  # body shop: car silhouette
			rr(ci, Rect2(c.x - r, c.y - r * 0.1, r * 2.0, r * 0.62), col, r * 0.2)
			_poly(ci, [Vector2(-0.55, -0.08), Vector2(-0.3, -0.62), Vector2(0.4, -0.62), Vector2(0.7, -0.08)], c, r, col)
			ci.draw_circle(c + Vector2(-0.55, 0.52) * r, r * 0.24, Color(0.1, 0.1, 0.14))
			ci.draw_circle(c + Vector2(0.55, 0.52) * r, r * 0.24, Color(0.1, 0.1, 0.14))
		"t4", "type4":  # wash: droplets
			_drop(ci, c + Vector2(-0.05, -0.15) * r, r * 0.8, col)
			_drop(ci, c + Vector2(-0.62, 0.5) * r, r * 0.42, col)
			_drop(ci, c + Vector2(0.58, 0.45) * r, r * 0.48, col)
		"t5", "type5":  # emergency: cross
			rr(ci, Rect2(c.x - r * 0.28, c.y - r * 0.9, r * 0.56, r * 1.8), col, r * 0.1)
			rr(ci, Rect2(c.x - r * 0.9, c.y - r * 0.28, r * 1.8, r * 0.56), col, r * 0.1)
		"clock":
			ci.draw_arc(c, r * 0.85, 0, TAU, 28, col, r * 0.2)
			ci.draw_line(c, c + Vector2(0, -r * 0.55), col, r * 0.16)
			ci.draw_line(c, c + Vector2(r * 0.4, r * 0.1), col, r * 0.16)
		"flag":
			ci.draw_line(c + Vector2(-r * 0.6, r), c + Vector2(-r * 0.6, -r), col, r * 0.16)
			_poly(ci, [Vector2(-0.6, -0.95), Vector2(0.85, -0.5), Vector2(-0.6, -0.05)], c, r, col)
		"coin":
			ci.draw_circle(c, r * 0.9, Color(1.0, 0.8, 0.2))
			ci.draw_arc(c, r * 0.62, 0, TAU, 20, Color(0.85, 0.6, 0.1), r * 0.12)
			ci.draw_line(c + Vector2(0, -r * 0.38), c + Vector2(0, r * 0.38), Color(0.85, 0.6, 0.1), r * 0.2)
		"crash":
			var pts := PackedVector2Array()
			for i in 16:
				var a := float(i) * TAU / 16.0
				pts.append(c + Vector2(cos(a), sin(a)) * r * (1.0 if i % 2 == 0 else 0.55))
			ci.draw_colored_polygon(pts, Color(1.0, 0.55, 0.15))
			ci.draw_circle(c, r * 0.4, Color(1.0, 0.9, 0.4))
		"angry":
			ci.draw_circle(c, r * 0.92, Color(0.95, 0.3, 0.25))
			ci.draw_line(c + Vector2(-0.6, -0.5) * r, c + Vector2(-0.12, -0.2) * r, Color(0.2, 0.05, 0.05), r * 0.16)
			ci.draw_line(c + Vector2(0.6, -0.5) * r, c + Vector2(0.12, -0.2) * r, Color(0.2, 0.05, 0.05), r * 0.16)
			ci.draw_circle(c + Vector2(-0.3, -0.05) * r, r * 0.09, Color(0.2, 0.05, 0.05))
			ci.draw_circle(c + Vector2(0.3, -0.05) * r, r * 0.09, Color(0.2, 0.05, 0.05))
			ci.draw_arc(c + Vector2(0, 0.75) * r, r * 0.4, PI + 0.5, TAU - 0.5, 10, Color(0.2, 0.05, 0.05), r * 0.14)
		"car":
			rr(ci, Rect2(c.x - r, c.y - r * 0.5, r * 2.0, r), col, r * 0.3)
			rr(ci, Rect2(c.x - r * 0.1, c.y - r * 0.36, r * 0.55, r * 0.72), Color(0.14, 0.2, 0.3, 0.9), r * 0.1)
			ci.draw_rect(Rect2(c.x + r * 0.85, c.y - r * 0.4, r * 0.15, r * 0.22), Color(1, 0.95, 0.6))
			ci.draw_rect(Rect2(c.x + r * 0.85, c.y + r * 0.18, r * 0.15, r * 0.22), Color(1, 0.95, 0.6))
		"menu":
			for k in 3:
				rr(ci, Rect2(c.x - r * 0.8, c.y - r * 0.7 + k * r * 0.65, r * 1.6, r * 0.22), col, r * 0.1)
		"pause":
			rr(ci, Rect2(c.x - r * 0.55, c.y - r * 0.7, r * 0.38, r * 1.4), col, r * 0.1)
			rr(ci, Rect2(c.x + r * 0.17, c.y - r * 0.7, r * 0.38, r * 1.4), col, r * 0.1)
		"play":
			_poly(ci, [Vector2(-0.45, -0.75), Vector2(0.75, 0), Vector2(-0.45, 0.75)], c, r, col)
		"ff2":
			_poly(ci, [Vector2(-0.8, -0.65), Vector2(0.0, 0), Vector2(-0.8, 0.65)], c, r, col)
			_poly(ci, [Vector2(0.0, -0.65), Vector2(0.8, 0), Vector2(0.0, 0.65)], c, r, col)
		"ff3":
			_poly(ci, [Vector2(-0.95, -0.55), Vector2(-0.4, 0), Vector2(-0.95, 0.55)], c, r, col)
			_poly(ci, [Vector2(-0.3, -0.55), Vector2(0.25, 0), Vector2(-0.3, 0.55)], c, r, col)
			_poly(ci, [Vector2(0.35, -0.55), Vector2(0.9, 0), Vector2(0.35, 0.55)], c, r, col)
		"zoom_in", "zoom_out":
			ci.draw_arc(c + Vector2(-0.15, -0.15) * r, r * 0.6, 0, TAU, 24, col, r * 0.2)
			ci.draw_line(c + Vector2(0.3, 0.3) * r, c + Vector2(0.85, 0.85) * r, col, r * 0.26)
			ci.draw_line(c + Vector2(-0.4, -0.15) * r, c + Vector2(0.1, -0.15) * r, col, r * 0.15)
			if id == "zoom_in":
				ci.draw_line(c + Vector2(-0.15, -0.4) * r, c + Vector2(-0.15, 0.1) * r, col, r * 0.15)
		"fit":
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var corner := c + Vector2(sx, sy) * r * 0.8
					ci.draw_line(corner, corner + Vector2(-sx * r * 0.5, 0), col, r * 0.18)
					ci.draw_line(corner, corner + Vector2(0, -sy * r * 0.5), col, r * 0.18)
		"home":
			_poly(ci, [Vector2(-0.95, -0.05), Vector2(0, -0.9), Vector2(0.95, -0.05)], c, r, col)
			rr(ci, Rect2(c.x - r * 0.65, c.y - r * 0.05, r * 1.3, r * 0.9), col, r * 0.08)
			rr(ci, Rect2(c.x - r * 0.15, c.y + r * 0.3, r * 0.3, r * 0.55), Color(0, 0, 0, 0.35), r * 0.05)
		"gear":
			for k in 8:
				var a := float(k) * TAU / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * r * 0.6, c + Vector2(cos(a), sin(a)) * r * 0.95, col, r * 0.3)
			ci.draw_arc(c, r * 0.58, 0, TAU, 24, col, r * 0.3)
		"star":
			ci.draw_colored_polygon(star_points(c, r), col)
		"lock":
			rr(ci, Rect2(c.x - r * 0.65, c.y - r * 0.1, r * 1.3, r * 0.95), col, r * 0.15)
			ci.draw_arc(c + Vector2(0, -r * 0.1), r * 0.42, PI, TAU, 12, col, r * 0.2)
		"moon":
			var oc := c + Vector2(-0.1, 0.0) * r
			var orad := r * 0.85
			var ic := oc + Vector2(0.45, -0.18) * r
			var irad := r * 0.72
			var outer: Array = []
			var inner: Array = []
			for i in 41:
				var a := TAU * float(i) / 40.0
				var po := oc + Vector2(cos(a), sin(a)) * orad
				if po.distance_to(ic) > irad:
					outer.append(po)
				var pi_ := ic + Vector2(cos(a), sin(a)) * irad
				if pi_.distance_to(oc) < orad:
					inner.append(pi_)
			if outer.size() > 1 and inner.size() > 1:
				if (outer[outer.size() - 1] as Vector2).distance_to(inner[0]) > (outer[outer.size() - 1] as Vector2).distance_to(inner[inner.size() - 1]):
					inner.reverse()
				ci.draw_colored_polygon(PackedVector2Array(outer + inner), col)
		"note":
			ci.draw_line(c + Vector2(-0.3, 0.55) * r, c + Vector2(-0.3, -0.75) * r, col, r * 0.16)
			ci.draw_line(c + Vector2(0.62, 0.35) * r, c + Vector2(0.62, -0.95) * r, col, r * 0.16)
			ci.draw_line(c + Vector2(-0.38, -0.68) * r, c + Vector2(0.7, -0.88) * r, col, r * 0.3)
			ci.draw_circle(c + Vector2(-0.54, 0.58) * r, r * 0.32, col)
			ci.draw_circle(c + Vector2(0.38, 0.4) * r, r * 0.32, col)
		"speaker":                    # a loudspeaker
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.95, -0.32) * r, c + Vector2(-0.5, -0.32) * r, c + Vector2(0.05, -0.8) * r, c + Vector2(0.05, 0.8) * r, c + Vector2(-0.5, 0.32) * r, c + Vector2(-0.95, 0.32) * r]), col)
			ci.draw_arc(c + Vector2(0.1, 0) * r, r * 0.42, -0.9, 0.9, 10, col, r * 0.16, true)
			ci.draw_arc(c + Vector2(0.1, 0) * r, r * 0.8, -0.9, 0.9, 14, col, r * 0.16, true)
		"cloud":
			ci.draw_circle(c + Vector2(-0.4, 0.1) * r, r * 0.42, col)
			ci.draw_circle(c + Vector2(0.05, -0.2) * r, r * 0.55, col)
			ci.draw_circle(c + Vector2(0.5, 0.15) * r, r * 0.38, col)
			rr(ci, Rect2(c.x - r * 0.8, c.y + r * 0.05, r * 1.6, r * 0.45), col, r * 0.2)
		"rain":
			draw(ci, "cloud", c + Vector2(0, -0.25) * r, r * 0.8, col)
			for k in 3:
				ci.draw_line(c + Vector2(-0.45 + k * 0.45, 0.45) * r, c + Vector2(-0.6 + k * 0.45, 0.9) * r, Color(0.5, 0.75, 1.0), r * 0.14)
		"fog":
			for k in 3:
				ci.draw_line(c + Vector2(-0.8, -0.5 + k * 0.5) * r, c + Vector2(0.8, -0.5 + k * 0.5) * r, col, r * 0.18)
		"check":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.7, 0.05) * r, c + Vector2(-0.2, 0.55) * r, c + Vector2(0.75, -0.55) * r]), col, r * 0.26)
		"cross":
			ci.draw_line(c + Vector2(-0.6, -0.6) * r, c + Vector2(0.6, 0.6) * r, col, r * 0.26)
			ci.draw_line(c + Vector2(0.6, -0.6) * r, c + Vector2(-0.6, 0.6) * r, col, r * 0.26)
		"warn":
			_poly(ci, [Vector2(0, -0.95), Vector2(-0.95, 0.75), Vector2(0.95, 0.75)], c, r, Color(1.0, 0.82, 0.2))
			ci.draw_line(c + Vector2(0, -0.35) * r, c + Vector2(0, 0.25) * r, Color(0.2, 0.12, 0.0), r * 0.17)
			ci.draw_circle(c + Vector2(0, 0.52) * r, r * 0.1, Color(0.2, 0.12, 0.0))
		"help":
			ci.draw_circle(c, r * 0.92, col)
			ci.draw_arc(c + Vector2(0, -0.2) * r, r * 0.28, PI, TAU + 1.2, 12, Color(0.1, 0.12, 0.2), r * 0.18)
			ci.draw_circle(c + Vector2(0, 0.55) * r, r * 0.1, Color(0.1, 0.12, 0.2))
		"finger":
			ci.draw_circle(c, r * 0.5, Color(1, 1, 1, 0.35))
			ci.draw_circle(c, r * 0.28, Color(1, 1, 1, 0.9))
			ci.draw_arc(c, r * 0.75, 0, TAU, 20, Color(1, 1, 1, 0.6), r * 0.08)
		"house":
			rr(ci, Rect2(c.x - r * 0.75, c.y - r * 0.55, r * 1.5, r * 1.3), Color(0.92, 0.78, 0.6), r * 0.1)
			_poly(ci, [Vector2(-0.95, -0.4), Vector2(0, -1.0), Vector2(0.95, -0.4)], c, r, Color(0.78, 0.36, 0.3))
			rr(ci, Rect2(c.x - r * 0.15, c.y + r * 0.1, r * 0.3, r * 0.65), Color(0.4, 0.28, 0.2), r * 0.05)
		"garage":
			rr(ci, Rect2(c.x - r * 0.9, c.y - r * 0.5, r * 1.8, r * 1.35), col, r * 0.12)
			rr(ci, Rect2(c.x - r * 0.55, c.y - r * 0.05, r * 1.1, r * 0.9), Color(0, 0, 0, 0.35), r * 0.08)
			rr(ci, Rect2(c.x - r * 1.0, c.y - r * 0.85, r * 2.0, r * 0.4), col.lightened(0.15), r * 0.1)
		"pinch":
			ci.draw_circle(c + Vector2(-0.55, 0.55) * r, r * 0.3, Color(1, 1, 1, 0.9))
			ci.draw_circle(c + Vector2(0.55, -0.55) * r, r * 0.3, Color(1, 1, 1, 0.9))
			ci.draw_line(c + Vector2(-0.25, 0.25) * r, c + Vector2(0.25, -0.25) * r, Color(1, 1, 1, 0.6), r * 0.1)
		_:
			ci.draw_circle(c, r * 0.5, col)


static func _mini_tram(ci: CanvasItem, c: Vector2, r: float, col: Color, win := Color(0.1, 0.42, 0.8)) -> void:
	ci.draw_line(c + Vector2(-r * 0.45, -r * 1.02), c + Vector2(r * 0.45, -r * 1.02), col, r * 0.16)
	ci.draw_line(c + Vector2(0, -r), c + Vector2(0, -r * 0.7), col, r * 0.16)
	rrp(ci, Rect2(c.x - r * 0.62, c.y - r * 0.76, r * 1.24, r * 1.4), col, r * 0.26)
	ci.draw_rect(Rect2(c.x - r * 0.42, c.y - r * 0.5, r * 0.84, r * 0.56), win)
	for s in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(s * r * 0.34, r * 0.34), r * 0.12, win)
		ci.draw_line(c + Vector2(s * r * 0.36, r * 0.62), c + Vector2(s * r * 0.66, r * 1.0), col, r * 0.17)
