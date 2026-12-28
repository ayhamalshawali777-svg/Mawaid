extends RefCounted
## Static art for landmark buildings (2x2 cells): the Depot (heavy trucks, avenue access) and the Clinic.
## Same tilted-camera look as houses and garages: a roof face seen from above plus a front wall with thickness.

const Art = preload("res://scripts/game/art.gd")
const Icons = preload("res://scripts/ui/icons.gd")


static func draw(ci: CanvasItem, kind: String, x0: float, y0: float, w: float, theme: String, unlocked: bool = true) -> void:
	if kind == "depot":
		_depot(ci, x0, y0, w, theme)
	else:
		_clinic(ci, x0, y0, w, theme)


static func _slab(ci: CanvasItem, x0: float, y0: float, w: float, col: Color) -> Rect2:
	var slab := Rect2(x0 + 1, y0 + 1, w - 4, w - 4)
	Art.shadow_rect(ci, slab, Vector2(5, 6), 0.34, 8.0)
	Icons.rr(ci, slab, Color(0.64, 0.65, 0.68), 8)
	Icons.rr(ci, slab.grow(-2.0), col, 7)
	for k in 14:
		var gx: float = slab.position.x + 5.0 + Art.hash2(int(x0), int(y0), 700 + k) * (slab.size.x - 10.0)
		var gy: float = slab.position.y + 5.0 + Art.hash2(int(x0), int(y0), 730 + k) * (slab.size.y - 10.0)
		ci.draw_rect(Rect2(gx, gy, 2, 2), Color(1, 1, 1, 0.06))
	return slab


static func _depot(ci: CanvasItem, x0: float, y0: float, w: float, theme: String) -> void:
	var slab := _slab(ci, x0, y0, w, Color(0.2, 0.21, 0.25))
	# hazard line along the loading apron
	var ay: float = slab.end.y - 9.0
	for k in 9:
		var hx: float = slab.position.x + 5.0 + float(k) * 7.6
		ci.draw_colored_polygon(PackedVector2Array([Vector2(hx, ay), Vector2(hx + 4.0, ay), Vector2(hx + 2.0, ay + 4.0), Vector2(hx - 2.0, ay + 4.0)]), Color(1.0, 0.8, 0.15, 0.85) if k % 2 == 0 else Color(0.1, 0.1, 0.12, 0.85))
	var bx: float = x0 + 6.0
	var bw: float = w - 16.0
	var roof := Rect2(bx - 1.0, y0 + 6.0, bw + 2.0, 24.0)
	var fas := Rect2(bx, roof.end.y, bw, 26.0)
	ci.draw_rect(Rect2(bx + 3, fas.end.y, bw, 5.0), Color(0, 0, 0, 0.4))
	# roof: orange-grey corrugated metal with ridge vents
	Icons.rr(ci, roof, Color(0.74, 0.46, 0.2), 3)
	Icons.rr(ci, roof.grow(-1.8), Color(0.82, 0.54, 0.26), 2)
	var nrib: int = int(roof.size.x / 5.0)
	for k in nrib:
		var rx: float = roof.position.x + 3.0 + float(k) * (roof.size.x - 6.0) / float(nrib - 1)
		ci.draw_line(Vector2(rx, roof.position.y + 2.5), Vector2(rx, roof.end.y - 2.0), Color(0, 0, 0, 0.16), 1.0)
		ci.draw_line(Vector2(rx + 1.0, roof.position.y + 2.5), Vector2(rx + 1.0, roof.end.y - 2.0), Color(1, 1, 1, 0.16), 1.0)
	for q in 3:
		var vx: float = roof.position.x + 9.0 + float(q) * 18.0
		ci.draw_rect(Rect2(vx, roof.position.y + 8.0, 9, 6), Color(0.55, 0.57, 0.62))
		ci.draw_rect(Rect2(vx, roof.position.y + 8.0, 9, 1.6), Color(1, 1, 1, 0.45))
		ci.draw_circle(Vector2(vx + 4.5, roof.position.y + 11.2), 2.0, Color(0.25, 0.27, 0.3))
	# smokestack
	var sx: float = roof.end.x - 10.0
	ci.draw_rect(Rect2(sx - 3, roof.position.y - 12.0, 7, 16), Color(0.5, 0.35, 0.3))
	ci.draw_rect(Rect2(sx - 3, roof.position.y - 12.0, 2.2, 16), Color(1, 1, 1, 0.18))
	ci.draw_rect(Rect2(sx - 4, roof.position.y - 13.5, 9, 3), Color(0.25, 0.2, 0.2))
	if theme == "snow":
		Icons.rr(ci, Rect2(roof.position.x, roof.position.y, roof.size.x, roof.size.y - 3), Color(0.97, 0.98, 1.0, 0.93), 3)
		ci.draw_line(Vector2(roof.position.x + 2, roof.end.y - 2), Vector2(roof.end.x - 2, roof.end.y - 2), Color(0.75, 0.84, 0.95), 1.4)
	# front wall + roller doors
	ci.draw_rect(Rect2(fas.position.x, fas.position.y + 2, fas.size.x, fas.size.y), Color(0.3, 0.3, 0.34))
	Icons.rr(ci, fas, Color(0.78, 0.8, 0.84), 2)
	ci.draw_rect(Rect2(fas.position.x, fas.position.y, fas.size.x, 2.4), Color(1, 1, 1, 0.6))
	ci.draw_rect(Rect2(fas.position.x, fas.position.y + 3.0, fas.size.x, 4.0), Color(1.0, 0.75, 0.12))    # sign band
	for k in 6:
		ci.draw_rect(Rect2(fas.position.x + 3.0 + float(k) * 8.2, fas.position.y + 3.0, 4.0, 4.0), Color(0.12, 0.12, 0.14))
	for k in 2:
		var dx: float = fas.position.x + 6.0 + float(k) * 28.0
		var dr := Rect2(dx, fas.position.y + 9.0, 22, 17)
		ci.draw_rect(dr, Color(0.16, 0.17, 0.2))
		for r in 5:
			ci.draw_line(Vector2(dr.position.x + 1, dr.position.y + 2.0 + float(r) * 3.0), Vector2(dr.end.x - 1, dr.position.y + 2.0 + float(r) * 3.0), Color(0.88, 0.62, 0.2), 1.6)
		ci.draw_rect(Rect2(dr.position.x - 1, dr.position.y - 1, dr.size.x + 2, 1.4), Color(0.2, 0.2, 0.24))
	# crates stacked beside the building
	for c in [Vector2(slab.end.x - 15, slab.end.y - 24), Vector2(slab.end.x - 15, slab.end.y - 33), Vector2(slab.end.x - 25, slab.end.y - 24)]:
		ci.draw_rect(Rect2(c.x, c.y, 9, 8), Color(0.66, 0.46, 0.25))
		ci.draw_rect(Rect2(c.x, c.y, 9, 2.2), Color(0.82, 0.62, 0.38))
		ci.draw_line(Vector2(c.x + 4.5, c.y), Vector2(c.x + 4.5, c.y + 8), Color(0, 0, 0, 0.25), 1.0)


static func _clinic(ci: CanvasItem, x0: float, y0: float, w: float, theme: String) -> void:
	var slab := _slab(ci, x0, y0, w, Color(0.76, 0.8, 0.84))
	# parking bays at the front
	for k in 4:
		var px: float = slab.position.x + 7.0 + float(k) * 15.0
		ci.draw_line(Vector2(px, slab.end.y - 13.0), Vector2(px, slab.end.y - 4.0), Color(1, 1, 1, 0.8), 1.4)
	var bx: float = x0 + 6.0
	var bw: float = w - 16.0
	var roof := Rect2(bx - 1.0, y0 + 6.0, bw + 2.0, 22.0)
	var fas := Rect2(bx, roof.end.y, bw, 26.0)
	ci.draw_rect(Rect2(bx + 3, fas.end.y, bw, 5.0), Color(0, 0, 0, 0.32))
	# roof: flat, pale blue with a red cross and a rooftop helipad ring
	Icons.rr(ci, roof, Color(0.55, 0.68, 0.82), 3)
	Icons.rr(ci, roof.grow(-1.8), Color(0.72, 0.82, 0.92), 2)
	var rc := Vector2(roof.position.x + roof.size.x * 0.34, roof.position.y + roof.size.y * 0.5)
	ci.draw_rect(Rect2(rc.x - 3.0, rc.y - 8.0, 6.0, 16.0), Color(0.85, 0.15, 0.18))
	ci.draw_rect(Rect2(rc.x - 8.0, rc.y - 3.0, 16.0, 6.0), Color(0.85, 0.15, 0.18))
	var hc := Vector2(roof.position.x + roof.size.x * 0.76, roof.position.y + roof.size.y * 0.5)
	ci.draw_circle(hc, 8.0, Color(0.35, 0.4, 0.48))
	ci.draw_arc(hc, 6.6, 0, TAU, 20, Color(1, 1, 1, 0.9), 1.2)
	ci.draw_line(hc + Vector2(-2.6, -3.2), hc + Vector2(-2.6, 3.2), Color(1, 1, 1, 0.95), 1.4)
	ci.draw_line(hc + Vector2(2.6, -3.2), hc + Vector2(2.6, 3.2), Color(1, 1, 1, 0.95), 1.4)
	ci.draw_line(hc + Vector2(-2.6, 0), hc + Vector2(2.6, 0), Color(1, 1, 1, 0.95), 1.4)
	if theme == "snow":
		Icons.rr(ci, Rect2(roof.position.x, roof.position.y, roof.size.x, roof.size.y - 3), Color(0.97, 0.98, 1.0, 0.9), 3)
		ci.draw_circle(rc, 0.1, Color(0, 0, 0, 0))
	# front wall: white with window rows, central entrance and canopy
	ci.draw_rect(Rect2(fas.position.x, fas.position.y + 2, fas.size.x, fas.size.y), Color(0.55, 0.58, 0.64))
	Icons.rr(ci, fas, Color(0.95, 0.96, 0.98), 2)
	ci.draw_rect(Rect2(fas.position.x, fas.position.y, fas.size.x, 2.4), Color(1, 1, 1))
	ci.draw_rect(Rect2(fas.position.x, fas.position.y + 2.4, fas.size.x, 2.0), Color(0.82, 0.15, 0.18))
	for k in 2:
		for r in 2:
			var wx: float = fas.position.x + 4.0 + float(k) * (bw - 18.0)
			var wy: float = fas.position.y + 8.0 + float(r) * 9.0
			ci.draw_rect(Rect2(wx, wy, 10, 6), Color(0.28, 0.4, 0.58))
			ci.draw_rect(Rect2(wx, wy, 10, 2), Color(0.6, 0.78, 0.95, 0.75))
			ci.draw_line(Vector2(wx + 5, wy), Vector2(wx + 5, wy + 6), Color(1, 1, 1, 0.7), 0.8)
	var ex: float = fas.position.x + bw * 0.5 - 6.0
	ci.draw_rect(Rect2(ex, fas.position.y + 12.0, 12, 14), Color(0.2, 0.32, 0.46))
	ci.draw_rect(Rect2(ex + 5.5, fas.position.y + 12.0, 1.0, 14), Color(1, 1, 1, 0.7))
	ci.draw_rect(Rect2(ex - 3, fas.position.y + 8.0, 18, 3.4), Color(0.82, 0.15, 0.18))
	ci.draw_rect(Rect2(ex - 3, fas.position.y + 11.0, 18, 1.4), Color(0, 0, 0, 0.25))
