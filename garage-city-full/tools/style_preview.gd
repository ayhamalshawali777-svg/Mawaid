extends SceneTree
## Concept render ONLY (not used by the game): proposed "more realistic" look for houses, roads and trees.
## xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tools/style_preview.gd -- <out.png>

class Scene extends Node2D:
	var rng := RandomNumberGenerator.new()

	func vg(r: Rect2, top: Color, bot: Color) -> void:
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([top, top, bot, bot]))

	func ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 28:
			var a := TAU * float(i) / 28.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		rng.seed = 11
		# ---- grass: base gradient + thousands of blades + mown stripes
		vg(Rect2(0, 0, 1280, 720), Color(0.33, 0.52, 0.2), Color(0.27, 0.45, 0.17))
		for k in 9000:
			var p := Vector2(rng.randf() * 1280, rng.randf() * 720)
			var g := rng.randf()
			var col := Color(0.2 + g * 0.22, 0.42 + g * 0.22, 0.12 + g * 0.1, 0.55)
			draw_line(p, p + Vector2(rng.randf_range(-1.5, 1.5), -rng.randf_range(3, 7)), col, 1.2)
		for k in 120:
			var p := Vector2(rng.randf() * 1280, rng.randf() * 720)
			draw_circle(p, rng.randf_range(1.2, 2.2), [Color(1, 1, 1, 0.8), Color(1, 0.9, 0.3, 0.8), Color(0.95, 0.5, 0.6, 0.8)][k % 3])
		_road()
		for h in [[110, 150, 0], [470, 140, 1], [830, 160, 2]]:
			_house(Vector2(h[0], h[1]), h[2])
		_tree(Vector2(380, 345), 1.0, 0)
		_tree(Vector2(780, 335), 1.1, 1)
		_tree(Vector2(1190, 350), 1.2, 0)
		_tree(Vector2(60, 640), 1.25, 1)
		_tree(Vector2(1120, 650), 1.3, 0)
		_lamp(Vector2(300, 452))
		_lamp(Vector2(1000, 452))
		_car(Vector2(330, 500), Color(0.8, 0.12, 0.12))
		_car(Vector2(900, 535), Color(0.16, 0.38, 0.75), true)
		draw_string(ThemeDB.fallback_font, Vector2(24, 36), "Concept: proposed realistic style (houses, roads, trees)", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.9))

	# ------------------------------------------------------------ road
	func _road() -> void:
		var y0 := 420.0
		# sidewalk top
		vg(Rect2(0, y0, 1280, 36), Color(0.76, 0.76, 0.74), Color(0.68, 0.68, 0.66))
		for x in range(0, 1280, 44):
			draw_line(Vector2(x, y0), Vector2(x, y0 + 36), Color(0, 0, 0, 0.18), 1.2)
		draw_rect(Rect2(0, y0 + 30, 1280, 6), Color(0.82, 0.82, 0.8))       # curb top face
		draw_rect(Rect2(0, y0 + 36, 1280, 5), Color(0.5, 0.5, 0.5))          # curb face
		# asphalt
		vg(Rect2(0, y0 + 41, 1280, 150), Color(0.2, 0.21, 0.23), Color(0.16, 0.17, 0.19))
		for k in 5000:
			var p := Vector2(rng.randf() * 1280, y0 + 41 + rng.randf() * 150)
			var v := rng.randf()
			draw_rect(Rect2(p, Vector2(2, 2)), Color(v, v, v, 0.08 + rng.randf() * 0.08))
		for k in 14:     # tar repair lines / cracks
			var p := Vector2(rng.randf() * 1280, y0 + 50 + rng.randf() * 130)
			draw_line(p, p + Vector2(rng.randf_range(20, 70), rng.randf_range(-6, 6)), Color(0.05, 0.05, 0.06, 0.5), 1.4)
		# tyre wear lanes
		for ly in [y0 + 80, y0 + 100, y0 + 138, y0 + 158]:
			draw_rect(Rect2(0, ly, 1280, 7), Color(0, 0, 0, 0.16))
		# lane markings: centre double yellow, white edge lines
		draw_rect(Rect2(0, y0 + 112, 1280, 3), Color(0.95, 0.78, 0.15, 0.9))
		draw_rect(Rect2(0, y0 + 118, 1280, 3), Color(0.95, 0.78, 0.15, 0.9))
		draw_rect(Rect2(0, y0 + 48, 1280, 3), Color(0.92, 0.92, 0.9, 0.85))
		draw_rect(Rect2(0, y0 + 180, 1280, 3), Color(0.92, 0.92, 0.9, 0.85))
		# crosswalk
		for k in 9:
			draw_rect(Rect2(620 + k * 14, y0 + 53, 8, 122), Color(0.93, 0.93, 0.9, 0.9))
		# bottom curb + sidewalk
		draw_rect(Rect2(0, y0 + 191, 1280, 5), Color(0.5, 0.5, 0.5))
		draw_rect(Rect2(0, y0 + 196, 1280, 6), Color(0.82, 0.82, 0.8))
		vg(Rect2(0, y0 + 202, 1280, 40), Color(0.7, 0.7, 0.68), Color(0.62, 0.62, 0.6))
		for x in range(0, 1280, 44):
			draw_line(Vector2(x, y0 + 202), Vector2(x, y0 + 242), Color(0, 0, 0, 0.18), 1.2)
		# manhole + drain
		ell(Vector2(500, y0 + 150), 12, 6, Color(0.1, 0.1, 0.11))
		draw_arc(Vector2(500, y0 + 150), 11, 0, TAU, 20, Color(0.35, 0.35, 0.38), 1.5)
		for k in 5:
			draw_line(Vector2(1010 + k * 4, y0 + 185), Vector2(1010 + k * 4, y0 + 190), Color(0, 0, 0, 0.8), 1.5)
		# street lamp

	func _lamp(b: Vector2) -> void:
		ell(b + Vector2(6, 2), 9, 3, Color(0, 0, 0, 0.3))
		draw_line(b, b + Vector2(0, -78), Color(0.22, 0.24, 0.27), 3.5)
		draw_line(b + Vector2(0, -78), b + Vector2(16, -82), Color(0.22, 0.24, 0.27), 3)
		draw_rect(Rect2(b + Vector2(12, -86), Vector2(14, 6)), Color(0.3, 0.32, 0.36))
		draw_rect(Rect2(b + Vector2(14, -80), Vector2(10, 2)), Color(1, 0.95, 0.7))

	# ------------------------------------------------------------ house
	func _house(o: Vector2, kind: int) -> void:
		var w := 240.0
		var wall_h := 96.0
		var wall_top := o.y + 110.0
		var wall: Color = [Color(0.84, 0.76, 0.62), Color(0.66, 0.3, 0.22), Color(0.88, 0.88, 0.86)][kind]
		var roof: Color = [Color(0.5, 0.22, 0.16), Color(0.28, 0.3, 0.36), Color(0.45, 0.3, 0.22)][kind]
		# cast shadow on the lawn
		draw_colored_polygon(PackedVector2Array([Vector2(o.x, wall_top + wall_h), Vector2(o.x + w, wall_top + wall_h), Vector2(o.x + w + 50, wall_top + wall_h + 22), Vector2(o.x + 40, wall_top + wall_h + 22)]), Color(0, 0, 0, 0.3))
		# foundation
		draw_rect(Rect2(o.x - 2, wall_top + wall_h - 8, w + 4, 8), Color(0.45, 0.45, 0.45))
		# front wall with subtle top-to-bottom shading
		vg(Rect2(o.x, wall_top, w, wall_h - 8), wall.lightened(0.06), wall.darkened(0.12))
		if kind == 0:     # horizontal siding
			for r in 12:
				draw_line(Vector2(o.x, wall_top + 8 + r * 7.2), Vector2(o.x + w, wall_top + 8 + r * 7.2), Color(0, 0, 0, 0.13), 1.2)
				draw_line(Vector2(o.x, wall_top + 9.2 + r * 7.2), Vector2(o.x + w, wall_top + 9.2 + r * 7.2), Color(1, 1, 1, 0.12), 1.0)
		elif kind == 1:   # brick courses
			for r in 11:
				var yy := wall_top + 4 + r * 8.0
				draw_line(Vector2(o.x, yy), Vector2(o.x + w, yy), Color(0.85, 0.8, 0.72, 0.35), 1.2)
				for c in 22:
					var xx := o.x + float(c) * 11.0 + (5.5 if r % 2 == 0 else 0.0)
					draw_line(Vector2(xx, yy), Vector2(xx, yy + 8.0), Color(0.85, 0.8, 0.72, 0.3), 1.0)
					if rng.randf() < 0.18:
						draw_rect(Rect2(xx + 1, yy + 1, 9, 6), Color(0, 0, 0, 0.1))
		else:             # stucco
			for k in 400:
				draw_rect(Rect2(o.x + rng.randf() * w, wall_top + rng.randf() * (wall_h - 8), 2, 2), Color(0, 0, 0, 0.06))
		# windows with glass reflection, frames, sills, shutters
		for wx in [o.x + 26.0, o.x + w - 84.0]:
			for wr in [0]:
				var wy := wall_top + 18.0
				if kind == 1:
					draw_rect(Rect2(wx - 12, wy, 10, 48), Color(0.2, 0.3, 0.25))
					draw_rect(Rect2(wx + 60, wy, 10, 48), Color(0.2, 0.3, 0.25))
				draw_rect(Rect2(wx - 3, wy - 3, 62, 54), Color(0.95, 0.95, 0.93))
				vg(Rect2(wx, wy, 56, 48), Color(0.45, 0.62, 0.78), Color(0.18, 0.28, 0.4))
				draw_colored_polygon(PackedVector2Array([Vector2(wx + 6, wy), Vector2(wx + 26, wy), Vector2(wx + 8, wy + 48), Vector2(wx, wy + 48), Vector2(wx, wy + 20)]), Color(1, 1, 1, 0.22))
				draw_rect(Rect2(wx + 27, wy, 2, 48), Color(0.95, 0.95, 0.93))
				draw_rect(Rect2(wx, wy + 23, 56, 2), Color(0.95, 0.95, 0.93))
				draw_rect(Rect2(wx - 5, wy + 50, 66, 5), Color(0.9, 0.9, 0.88))
				draw_rect(Rect2(wx - 5, wy + 55, 66, 3), Color(0, 0, 0, 0.25))
				# curtains
				draw_rect(Rect2(wx + 2, wy + 2, 10, 30), Color(0.95, 0.9, 0.8, 0.55))
		# door with porch and steps
		var dx := o.x + w * 0.5 - 18.0
		var dy := wall_top + 24.0
		draw_rect(Rect2(dx - 6, dy - 6, 48, 74), Color(0.95, 0.95, 0.93))
		vg(Rect2(dx, dy, 36, 68), [Color(0.4, 0.22, 0.14), Color(0.15, 0.3, 0.4), Color(0.5, 0.15, 0.15)][kind].lightened(0.1), [Color(0.4, 0.22, 0.14), Color(0.15, 0.3, 0.4), Color(0.5, 0.15, 0.15)][kind].darkened(0.25))
		draw_rect(Rect2(dx + 5, dy + 6, 11, 22), Color(0, 0, 0, 0.2))
		draw_rect(Rect2(dx + 20, dy + 6, 11, 22), Color(0, 0, 0, 0.2))
		draw_circle(Vector2(dx + 30, dy + 38), 2, Color(0.9, 0.78, 0.3))
		draw_rect(Rect2(dx - 14, dy + 68, 64, 6), Color(0.72, 0.72, 0.7))
		draw_rect(Rect2(dx - 8, dy + 74, 52, 5), Color(0.62, 0.62, 0.6))
		draw_rect(Rect2(dx - 24, dy - 12, 84, 6), Color(0.92, 0.92, 0.9))          # canopy
		draw_rect(Rect2(dx - 24, dy - 6, 84, 3), Color(0, 0, 0, 0.25))
		# roof: front slope seen from the street, shingles in rows, gradient, ridge and eaves
		var rt := o.y + 20.0
		var rb := wall_top - 2.0
		var poly := PackedVector2Array([Vector2(o.x - 16, rb + 8), Vector2(o.x + 34, rt), Vector2(o.x + w - 34, rt), Vector2(o.x + w + 16, rb + 8)])
		draw_colored_polygon(PackedVector2Array([poly[0] + Vector2(0, 6), poly[3] + Vector2(0, 6), poly[3] + Vector2(0, 14), poly[0] + Vector2(0, 14)]), Color(0, 0, 0, 0.35))
		draw_polygon(poly, PackedColorArray([roof.darkened(0.1), roof.lightened(0.12), roof.lightened(0.12), roof.darkened(0.1)]))
		var rows := 9
		for r in rows:
			var t := float(r) / float(rows)
			var yy := lerpf(rt, rb + 8, t)
			var xl := lerpf(o.x + 34, o.x - 16, t)
			var xr := lerpf(o.x + w - 34, o.x + w + 16, t)
			draw_line(Vector2(xl, yy), Vector2(xr, yy), Color(0, 0, 0, 0.28), 1.6)
			var n := int((xr - xl) / 14.0)
			for c in n:
				var sx := xl + float(c) * 14.0 + (7.0 if r % 2 == 0 else 0.0)
				draw_line(Vector2(sx, yy), Vector2(sx, yy + (rb + 8 - rt) / float(rows)), Color(0, 0, 0, 0.18), 1.0)
				if rng.randf() < 0.25:
					draw_rect(Rect2(sx + 1, yy + 1, 12, (rb + 8 - rt) / float(rows) - 2), Color(1, 1, 1, 0.07) if rng.randf() < 0.5 else Color(0, 0, 0, 0.1))
		draw_line(Vector2(o.x + 34, rt), Vector2(o.x + w - 34, rt), roof.lightened(0.35), 4.0)     # ridge cap
		draw_line(Vector2(o.x - 16, rb + 8), Vector2(o.x + w + 16, rb + 8), roof.lightened(0.2), 3.0)  # eave edge
		draw_line(Vector2(o.x - 16, rb + 10), Vector2(o.x + w + 16, rb + 10), Color(0.95, 0.95, 0.93), 3.0)  # gutter
		# chimney with smoke
		var cx := o.x + w - 70.0
		draw_rect(Rect2(cx, rt - 26, 24, 42), Color(0.5, 0.28, 0.22))
		for r in 5:
			draw_line(Vector2(cx, rt - 20 + r * 8), Vector2(cx + 24, rt - 20 + r * 8), Color(0.85, 0.8, 0.72, 0.4), 1.0)
		draw_rect(Rect2(cx - 3, rt - 30, 30, 6), Color(0.65, 0.65, 0.65))
		for k in 5:
			ell(Vector2(cx + 12 + k * 4.0, rt - 42 - k * 13.0), 7 + k * 3.0, 5 + k * 2.0, Color(0.9, 0.9, 0.92, 0.28 - k * 0.04))
		# hedge, flowers, mailbox, fence
		for k in 9:
			ell(Vector2(o.x + 6 + k * 14.0, wall_top + wall_h + 3), 12, 9, Color(0.14 + 0.03 * (k % 2), 0.36, 0.14))
			ell(Vector2(o.x + 3 + k * 14.0, wall_top + wall_h - 1), 6, 4, Color(0.25, 0.52, 0.2, 0.7))
		for k in 7:
			draw_circle(Vector2(o.x + 14 + k * 33.0, wall_top + wall_h + 8), 3.0, [Color(0.95, 0.35, 0.45), Color(1, 0.85, 0.25), Color(0.95, 0.95, 1.0)][k % 3])
		# garden path to the sidewalk
		draw_colored_polygon(PackedVector2Array([Vector2(dx - 4, wall_top + wall_h + 8), Vector2(dx + 40, wall_top + wall_h + 8), Vector2(dx + 54, 420), Vector2(dx - 18, 420)]), Color(0.72, 0.68, 0.6))
		for r in 5:
			draw_line(Vector2(dx - 4 - r * 3, wall_top + wall_h + 20 + r * 18), Vector2(dx + 40 + r * 3, wall_top + wall_h + 20 + r * 18), Color(0, 0, 0, 0.2), 1.2)

	# ------------------------------------------------------------ tree
	func _tree(b: Vector2, s: float, kind: int) -> void:
		ell(b + Vector2(34 * s, 4 * s), 62 * s, 16 * s, Color(0, 0, 0, 0.3))
		# trunk: tapered, bark lines, root flare
		var th := 78.0 * s
		var tw := 15.0 * s
		draw_colored_polygon(PackedVector2Array([b + Vector2(-tw * 0.8, 0), b + Vector2(-tw * 0.4, -th), b + Vector2(tw * 0.4, -th), b + Vector2(tw * 0.8, 0)]), Color(0.3, 0.2, 0.12))
		draw_colored_polygon(PackedVector2Array([b + Vector2(tw * 0.1, 0), b + Vector2(tw * 0.1, -th), b + Vector2(tw * 0.4, -th), b + Vector2(tw * 0.8, 0)]), Color(0.18, 0.12, 0.08, 0.7))
		for k in 7:
			var bx := -tw * 0.5 + float(k) * tw * 0.16
			draw_line(b + Vector2(bx, -2), b + Vector2(bx * 0.6, -th + 6), Color(0.12, 0.08, 0.05, 0.45), 1.2)
		if kind == 1:
			# conifer: stacked tiers
			for t in 9:
				var ty := -th * 0.45 - float(t) * 22.0 * s
				var tr := (62.0 - float(t) * 6.2) * s
				var col := Color(0.1, 0.3, 0.16).lerp(Color(0.2, 0.45, 0.24), float(t) / 9.0)
				draw_colored_polygon(PackedVector2Array([b + Vector2(-tr, ty), b + Vector2(0, ty - 38 * s), b + Vector2(tr, ty)]), col.darkened(0.25))
				draw_polygon(PackedVector2Array([b + Vector2(-tr * 0.95, ty - 2), b + Vector2(0, ty - 38 * s), b + Vector2(tr * 0.3, ty - 4)]), PackedColorArray([col.lightened(0.1), col.lightened(0.25), col]))
				for q in 14:
					var qx := rng.randf_range(-tr * 0.8, tr * 0.8)
					draw_line(b + Vector2(qx, ty - rng.randf() * 10), b + Vector2(qx * 0.9, ty + 4), Color(0.05, 0.2, 0.1, 0.5), 1.4)
			return
		# broadleaf crown: many overlapping lobes lit from the top-left, dark underside, leaf speckle
		var cc := b + Vector2(0, -th - 40 * s)
		draw_line(b + Vector2(0, -th), cc + Vector2(-20 * s, 0), Color(0.25, 0.16, 0.1), 6.0 * s)
		draw_line(b + Vector2(0, -th), cc + Vector2(22 * s, -6 * s), Color(0.25, 0.16, 0.1), 6.0 * s)
		var lobes := []
		for k in 22:
			var a := rng.randf() * TAU
			var rr := rng.randf() * 52.0 * s
			lobes.append(cc + Vector2(cos(a) * rr * 1.15, sin(a) * rr * 0.8))
		lobes.sort_custom(func(p, q): return p.y < q.y)
		for p in lobes:
			var r := rng.randf_range(24, 34) * s
			var lit := clampf(0.5 + (cc.y - p.y) / (90.0 * s) - (p.x - cc.x) / (260.0 * s), 0.0, 1.0)
			var base := Color(0.1, 0.27, 0.1).lerp(Color(0.42, 0.62, 0.2), lit)
			ell(p + Vector2(3, 5) * s, r, r * 0.9, base.darkened(0.35))
			ell(p, r, r * 0.9, base)
			ell(p + Vector2(-r * 0.25, -r * 0.3), r * 0.55, r * 0.45, base.lightened(0.18))
			for q in 10:
				var lp: Vector2 = p + Vector2(rng.randf_range(-r, r) * 0.8, rng.randf_range(-r, r) * 0.7)
				draw_circle(lp, rng.randf_range(1.5, 3.2) * s, base.lightened(rng.randf_range(0.1, 0.35)) if rng.randf() < 0.5 else base.darkened(0.3))

	# ------------------------------------------------------------ car
	func _car(p: Vector2, col: Color, flip: bool = false) -> void:
		var d := -1.0 if flip else 1.0
		ell(p + Vector2(0, 30), 46, 9, Color(0, 0, 0, 0.4))
		var body := PackedVector2Array([p + Vector2(-46 * d, 20), p + Vector2(-46 * d, 2), p + Vector2(-34 * d, -4), p + Vector2(-22 * d, -22), p + Vector2(14 * d, -22), p + Vector2(32 * d, -4), p + Vector2(46 * d, 2), p + Vector2(46 * d, 20)])
		draw_polygon(body, PackedColorArray([col.darkened(0.3), col, col.lightened(0.05), col.lightened(0.25), col.lightened(0.2), col.lightened(0.05), col, col.darkened(0.3)]))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-20 * d, -4), p + Vector2(-12 * d, -19), p + Vector2(0, -19), p + Vector2(0, -4)]), Color(0.2, 0.3, 0.42))
		draw_colored_polygon(PackedVector2Array([p + Vector2(4 * d, -4), p + Vector2(4 * d, -19), p + Vector2(14 * d, -19), p + Vector2(28 * d, -4)]), Color(0.2, 0.3, 0.42))
		draw_line(p + Vector2(-44 * d, 6), p + Vector2(44 * d, 6), Color(1, 1, 1, 0.3), 1.5)
		draw_rect(Rect2(p + Vector2(-46, 20), Vector2(92, 5)), Color(0.08, 0.08, 0.1))
		for wx in [-28.0, 28.0]:
			draw_circle(p + Vector2(wx, 24), 11, Color(0.06, 0.06, 0.07))
			draw_circle(p + Vector2(wx, 24), 6, Color(0.72, 0.74, 0.78))
			draw_circle(p + Vector2(wx, 24), 2, Color(0.3, 0.3, 0.34))
		draw_circle(p + Vector2(44 * d, 8), 3, Color(1, 0.95, 0.7))
		draw_circle(p + Vector2(-44 * d, 8), 2.5, Color(0.9, 0.1, 0.1))


var out := "/tmp/preview.png"
var frame := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	root.add_child(Scene.new())


func _process(_d: float) -> bool:
	frame += 1
	if frame == 6:
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
	return false
