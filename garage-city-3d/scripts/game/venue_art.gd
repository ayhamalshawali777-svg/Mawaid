extends RefCounted
## Art for the 30 featured venues (2x2 cells). One parametric drawer: every venue differs in roof style, colours,
## facade sign and a decoration on its lot (see core/venues.gd). Same tilted look as houses and landmarks.

const Art = preload("res://scripts/game/art.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const LandmarkArt = preload("res://scripts/game/landmark_art.gd")
const Venues = preload("res://scripts/core/venues.gd")

const SIDE := ["ferris", "mast", "tank", "track", "rink", "pool", "boat"]


static func draw(ci: CanvasItem, vid: int, x0: float, y0: float, w: float, theme: String) -> void:
	var d: Dictionary = Venues.def(vid)
	var wall: Color = d["wall"]
	var roofc: Color = d["roof"]
	var trim: Color = d["trim"]
	var style: String = d["style"]
	var extra: String = d["extra"]
	var pad := Color(0.66, 0.67, 0.7)
	if theme == "snow":
		pad = Color(0.9, 0.93, 0.97)
	elif theme == "desert":
		pad = Color(0.84, 0.74, 0.54)
	elif theme == "meadow" or theme == "autumn":
		pad = Color(0.7, 0.72, 0.68)
	var slab := LandmarkArt._slab(ci, x0, y0, w, pad)
	var side: bool = SIDE.has(extra)
	var bx: float = x0 + 6.0
	var bw: float = (w - 38.0) if side else (w - 16.0)
	if side:
		_side_extra(ci, extra, Rect2(bx + bw + 4.0, y0 + 8.0, slab.end.x - (bx + bw + 4.0) - 3.0, slab.size.y - 16.0), vid)
	else:
		_front_extra(ci, extra, slab, vid, trim)
	var roof := Rect2(bx - 1.0, y0 + 6.0, bw + 2.0, 22.0)
	var fas := Rect2(bx, roof.end.y, bw, 24.0)
	ci.draw_rect(Rect2(bx + 3, fas.end.y, bw, 5.0), Color(0, 0, 0, 0.34))
	_roof(ci, style, roof, roofc, trim, theme, vid)
	_facade(ci, style, fas, wall, trim, d["sign"], vid)
	if style == "tower":
		_tower(ci, roof, wall, roofc, trim, d["sign"])
	if bool(d.get("vip", false)):
		# red carpet + gold rail for the VIP venues
		ci.draw_rect(Rect2(fas.position.x + bw * 0.5 - 4.0, fas.end.y, 8.0, 9.0), Color(0.75, 0.12, 0.2))
		ci.draw_rect(Rect2(fas.position.x + bw * 0.5 - 6.0, fas.end.y + 1.0, 1.6, 7.0), Color(1.0, 0.82, 0.3))
		ci.draw_rect(Rect2(fas.position.x + bw * 0.5 + 4.4, fas.end.y + 1.0, 1.6, 7.0), Color(1.0, 0.82, 0.3))


static func _roof(ci: CanvasItem, style: String, roof: Rect2, col: Color, trim: Color, theme: String, vid: int) -> void:
	Icons.rr(ci, roof, col.darkened(0.2), 3)
	Icons.rr(ci, roof.grow(-1.6), col, 2)
	match style:
		"gable":
			var mid: float = roof.position.y + roof.size.y * 0.45
			ci.draw_rect(Rect2(roof.position.x + 1.6, roof.position.y + 1.6, roof.size.x - 3.2, mid - roof.position.y - 1.6), col.lightened(0.18))
			ci.draw_line(Vector2(roof.position.x + 2, mid), Vector2(roof.end.x - 2, mid), col.darkened(0.35), 1.6)
			var n: int = int(roof.size.x / 6.0)
			for k in n:
				var sx: float = roof.position.x + 4.0 + float(k) * 6.0
				ci.draw_line(Vector2(sx, mid + 2.0), Vector2(sx, roof.end.y - 2.0), Color(0, 0, 0, 0.14), 1.0)
			ci.draw_rect(Rect2(roof.end.x - 12.0, roof.position.y - 7.0, 6, 9), Color(0.5, 0.36, 0.3))
			ci.draw_rect(Rect2(roof.end.x - 13.0, roof.position.y - 8.0, 8, 2.4), Color(0.25, 0.2, 0.2))
		"flat":
			ci.draw_rect(Rect2(roof.position.x + 1.6, roof.position.y + 1.6, roof.size.x - 3.2, 2.0), col.lightened(0.3))
			for q in 2:
				var vx: float = roof.position.x + 6.0 + float(q) * (roof.size.x * 0.4)
				ci.draw_rect(Rect2(vx, roof.position.y + 8.0, 10, 7), Color(0.6, 0.62, 0.68))
				ci.draw_rect(Rect2(vx, roof.position.y + 8.0, 10, 1.6), Color(1, 1, 1, 0.45))
				ci.draw_circle(Vector2(vx + 5, roof.position.y + 11.8), 2.2, Color(0.28, 0.3, 0.34))
		"dome":
			var c := Vector2(roof.position.x + roof.size.x * 0.5, roof.position.y + roof.size.y * 0.5)
			ci.draw_circle(c + Vector2(1.5, 2.0), 10.5, Color(0, 0, 0, 0.25))
			ci.draw_circle(c, 10.0, col.lightened(0.05))
			ci.draw_arc(c, 10.0, 0, TAU, 24, col.darkened(0.4), 1.2)
			ci.draw_circle(c + Vector2(-3.0, -3.5), 5.2, col.lightened(0.28))
			ci.draw_circle(c + Vector2(-4.0, -4.5), 2.0, Color(1, 1, 1, 0.5))
			ci.draw_line(c + Vector2(0, -10), c + Vector2(0, -15), trim, 1.4)
			ci.draw_circle(c + Vector2(0, -15.5), 1.6, trim)
		"sawtooth":
			var n2: int = 4
			for k in n2:
				var sx: float = roof.position.x + 3.0 + float(k) * (roof.size.x - 6.0) / float(n2)
				var sw: float = (roof.size.x - 6.0) / float(n2)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(sx, roof.end.y - 3), Vector2(sx, roof.position.y + 4), Vector2(sx + sw, roof.end.y - 3)]), col.lightened(0.14))
				ci.draw_line(Vector2(sx, roof.position.y + 4), Vector2(sx, roof.end.y - 3), Color(0.7, 0.85, 1.0, 0.8), 1.8)
			ci.draw_rect(Rect2(roof.end.x - 9.0, roof.position.y - 10.0, 6, 14), Color(0.5, 0.42, 0.4))
			ci.draw_rect(Rect2(roof.end.x - 10.0, roof.position.y - 11.5, 8, 2.6), Color(0.22, 0.2, 0.2))
		"awning", "tower":
			ci.draw_rect(Rect2(roof.position.x + 1.6, roof.position.y + 1.6, roof.size.x - 3.2, 2.4), col.lightened(0.25))
			if style == "awning":
				ci.draw_rect(Rect2(roof.end.x - 12.0, roof.position.y - 6.0, 5, 9), Color(0.5, 0.36, 0.3))
	if theme == "snow" and not (style == "gable" and col.get_luminance() > 0.8):
		Icons.rr(ci, Rect2(roof.position.x, roof.position.y, roof.size.x, roof.size.y - 3), Color(0.97, 0.98, 1.0, 0.88), 3)
		ci.draw_line(Vector2(roof.position.x + 2, roof.end.y - 2), Vector2(roof.end.x - 2, roof.end.y - 2), Color(0.75, 0.84, 0.95), 1.4)


static func _facade(ci: CanvasItem, style: String, fas: Rect2, wall: Color, trim: Color, sign_icon: String, vid: int) -> void:
	ci.draw_rect(Rect2(fas.position.x, fas.position.y + 2, fas.size.x, fas.size.y), wall.darkened(0.55))
	Icons.rr(ci, fas, wall, 2)
	ci.draw_rect(Rect2(fas.position.x, fas.position.y, fas.size.x, 2.2), wall.lightened(0.5))
	ci.draw_rect(Rect2(fas.position.x, fas.position.y + 2.2, fas.size.x, 2.4), trim)
	# windows either side of the door, glassy
	var bw: float = fas.size.x
	var nwin: int = 2 if bw < 46.0 else 3
	var gw: float = 8.0
	for k in nwin:
		var left: bool = k % 2 == 0
		var row: int = k / 2
		var wx: float = fas.position.x + 3.0 if left else fas.end.x - 3.0 - gw
		var wy: float = fas.position.y + 8.0 + float(row) * 8.0
		ci.draw_rect(Rect2(wx, wy, gw, 6), Color(0.26, 0.38, 0.55))
		ci.draw_rect(Rect2(wx, wy, gw, 2), Color(0.62, 0.8, 0.96, 0.75))
		ci.draw_line(Vector2(wx + gw * 0.5, wy), Vector2(wx + gw * 0.5, wy + 6), Color(1, 1, 1, 0.6), 0.8)
	var ex: float = fas.position.x + bw * 0.5 - 4.5
	ci.draw_rect(Rect2(ex, fas.position.y + 11.0, 9, 13), trim.darkened(0.45))
	ci.draw_rect(Rect2(ex + 4.0, fas.position.y + 11.0, 1.0, 13), Color(1, 1, 1, 0.6))
	# shop sign above the door
	Icons.rr(ci, Rect2(ex - 4.0, fas.position.y + 5.0, 17, 6), trim.darkened(0.15), 2)
	Icons.draw(ci, sign_icon, Vector2(ex + 4.5, fas.position.y + 8.0), 2.5, Color.WHITE)
	if style == "awning":
		# striped awning over the front
		var ay: float = fas.position.y + 4.0
		var n: int = int(bw / 5.0)
		for k in n:
			var ax: float = fas.position.x + float(k) * bw / float(n)
			ci.draw_rect(Rect2(ax, ay, bw / float(n) + 0.5, 5.0), trim if k % 2 == 0 else Color(1, 1, 1, 0.95))
		ci.draw_rect(Rect2(fas.position.x, ay + 5.0, bw, 1.2), Color(0, 0, 0, 0.25))


static func _tower(ci: CanvasItem, roof: Rect2, wall: Color, roofc: Color, trim: Color, sign_icon: String) -> void:
	var tx: float = roof.position.x + roof.size.x * 0.5 - 7.0
	var ty: float = roof.position.y - 12.0
	ci.draw_rect(Rect2(tx + 2.0, ty + 3.0, 14, 24), Color(0, 0, 0, 0.25))
	ci.draw_rect(Rect2(tx, ty + 6.0, 14, 22), wall.darkened(0.12))
	ci.draw_rect(Rect2(tx, ty + 6.0, 4.0, 22), Color(1, 1, 1, 0.16))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(tx - 2.0, ty + 7.0), Vector2(tx + 7.0, ty - 5.0), Vector2(tx + 16.0, ty + 7.0)]), roofc.darkened(0.1))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(tx - 2.0, ty + 7.0), Vector2(tx + 7.0, ty - 5.0), Vector2(tx + 7.0, ty + 7.0)]), roofc.lightened(0.18))
	ci.draw_circle(Vector2(tx + 7.0, ty + 14.0), 4.6, Color(1, 1, 0.96))
	ci.draw_arc(Vector2(tx + 7.0, ty + 14.0), 4.6, 0, TAU, 14, trim.darkened(0.3), 1.2)
	ci.draw_line(Vector2(tx + 7.0, ty + 14.0), Vector2(tx + 7.0, ty + 11.0), Color(0.15, 0.15, 0.2), 1.0)
	ci.draw_line(Vector2(tx + 7.0, ty + 14.0), Vector2(tx + 9.2, ty + 14.8), Color(0.15, 0.15, 0.2), 1.0)
	ci.draw_line(Vector2(tx + 7.0, ty - 5.0), Vector2(tx + 7.0, ty - 10.0), Color(0.3, 0.3, 0.35), 1.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(tx + 7.0, ty - 10.0), Vector2(tx + 14.0, ty - 8.0), Vector2(tx + 7.0, ty - 6.0)]), trim)


static func _front_extra(ci: CanvasItem, extra: String, slab: Rect2, vid: int, trim: Color) -> void:
	var y: float = slab.end.y - 7.0
	var x: float = slab.position.x + 5.0
	var wdt: float = slab.size.x - 10.0
	match extra:
		"flowers":
			for k in 8:
				var fx: float = x + 2.0 + float(k) * (wdt - 4.0) / 7.0
				var fy: float = y + (k % 2) * 2.0
				ci.draw_circle(Vector2(fx, fy), 2.6, Color(0.3, 0.6, 0.3))
				ci.draw_circle(Vector2(fx, fy - 1.0), 2.0, [Color(0.95, 0.4, 0.5), Color(1.0, 0.85, 0.3), Color(0.8, 0.5, 0.95), Color(1, 1, 1)][k % 4])
		"tables":
			for k in 3:
				var tx: float = x + 8.0 + float(k) * 22.0
				ci.draw_circle(Vector2(tx, y - 1.0), 4.4, Color(0, 0, 0, 0.2))
				ci.draw_circle(Vector2(tx, y - 2.0), 4.2, Color(0.95, 0.95, 0.98))
				ci.draw_circle(Vector2(tx - 6.0, y - 2.0), 1.8, trim)
				ci.draw_circle(Vector2(tx + 6.0, y - 2.0), 1.8, trim)
		"trees":
			for k in 3:
				var tx2: float = x + 6.0 + float(k) * 26.0
				ci.draw_circle(Vector2(tx2 + 2.0, y), 6.5, Color(0, 0, 0, 0.2))
				ci.draw_circle(Vector2(tx2, y - 2.0), 6.0, Color(0.24, 0.5, 0.28))
				ci.draw_circle(Vector2(tx2 - 2.0, y - 4.0), 3.4, Color(0.36, 0.64, 0.38))
		"cars":
			for k in 3:
				var cx: float = x + 4.0 + float(k) * 22.0
				ci.draw_rect(Rect2(cx, y - 6.0, 16, 8), Color.from_hsv(float(k) * 0.3 + 0.05, 0.6, 0.85))
				ci.draw_rect(Rect2(cx + 3.0, y - 8.0, 9, 4), Color(0.7, 0.85, 0.95))
				ci.draw_circle(Vector2(cx + 3.5, y + 2.0), 1.8, Color(0.1, 0.1, 0.12))
				ci.draw_circle(Vector2(cx + 12.5, y + 2.0), 1.8, Color(0.1, 0.1, 0.12))
		"stalls":
			for k in 3:
				var sx: float = x + 2.0 + float(k) * 22.0
				ci.draw_rect(Rect2(sx, y - 7.0, 17, 5), trim if k % 2 == 0 else Color(0.95, 0.95, 0.98))
				ci.draw_rect(Rect2(sx, y - 2.0, 17, 5), Color(0.55, 0.4, 0.28))
		"pumps":
			for k in 3:
				var px: float = x + 8.0 + float(k) * 22.0
				ci.draw_rect(Rect2(px, y - 8.0, 6, 10), trim)
				ci.draw_rect(Rect2(px + 1.0, y - 7.0, 4, 3), Color(0.9, 0.95, 1.0))
		"lights":
			for k in 9:
				var lx: float = x + 2.0 + float(k) * (wdt - 4.0) / 8.0
				ci.draw_circle(Vector2(lx, y - 2.0 + sin(float(k)) * 1.5), 1.8, Color.from_hsv(float(k) / 9.0, 0.7, 1.0))
		_:
			pass


static func _side_extra(ci: CanvasItem, extra: String, r: Rect2, vid: int) -> void:
	var c := r.get_center()
	match extra:
		"ferris":
			var wc := Vector2(c.x, r.position.y + 15.0)
			ci.draw_line(wc, wc + Vector2(-8, 24), Color(0.35, 0.35, 0.4), 2.0)
			ci.draw_line(wc, wc + Vector2(8, 24), Color(0.35, 0.35, 0.4), 2.0)
			ci.draw_arc(wc, 13.0, 0, TAU, 28, Color(0.95, 0.95, 1.0), 1.6)
			ci.draw_arc(wc, 7.0, 0, TAU, 20, Color(0.8, 0.8, 0.9), 1.0)
			for k in 8:
				var a: float = float(k) * TAU / 8.0
				ci.draw_line(wc, wc + Vector2(cos(a), sin(a)) * 13.0, Color(0.85, 0.85, 0.95), 1.0)
				ci.draw_circle(wc + Vector2(cos(a), sin(a)) * 13.0, 2.4, Color.from_hsv(float(k) / 8.0, 0.65, 1.0))
			ci.draw_circle(wc, 2.2, Color(0.5, 0.5, 0.55))
		"mast":
			ci.draw_line(Vector2(c.x - 6, r.end.y - 4), Vector2(c.x, r.position.y - 4), Color(0.85, 0.2, 0.2), 2.0)
			ci.draw_line(Vector2(c.x + 6, r.end.y - 4), Vector2(c.x, r.position.y - 4), Color(0.85, 0.2, 0.2), 2.0)
			for k in 5:
				var yy: float = r.end.y - 4.0 - float(k) * (r.size.y / 5.0)
				var hw: float = 6.0 * (1.0 - float(k) / 5.6)
				ci.draw_line(Vector2(c.x - hw, yy), Vector2(c.x + hw, yy), Color(0.95, 0.95, 0.98), 1.2)
			ci.draw_circle(Vector2(c.x, r.position.y - 5.0), 2.0, Color(1.0, 0.3, 0.3))
		"tank":
			for k in 2:
				var tc := Vector2(c.x, r.position.y + 12.0 + float(k) * 24.0)
				ci.draw_circle(tc + Vector2(1.5, 2.0), 11.0, Color(0, 0, 0, 0.25))
				ci.draw_circle(tc, 10.5, Color(0.78, 0.8, 0.84))
				ci.draw_circle(tc + Vector2(-3, -3), 5.0, Color(1, 1, 1, 0.35))
				ci.draw_arc(tc, 10.5, 0, TAU, 20, Color(0.4, 0.42, 0.48), 1.2)
		"track":
			var ov := Rect2(r.position.x, r.position.y + 6.0, r.size.x, r.size.y - 12.0)
			Icons.rr(ci, ov, Color(0.28, 0.3, 0.34), 12)
			Icons.rr(ci, ov.grow(-5.0), Color(0.42, 0.62, 0.38), 8)
			Icons.rr(ci, ov, Color(1, 1, 1, 0.0), 12)
			ci.draw_rect(Rect2(ov.position.x + 8.0, ov.position.y + 2.0, ov.size.x - 16.0, 2.0), Color(1, 1, 1, 0.9))
		"rink":
			var rv := Rect2(r.position.x, r.position.y + 6.0, r.size.x, r.size.y - 12.0)
			Icons.rr(ci, rv, Color(0.9, 0.95, 1.0), 10)
			Icons.rr(ci, rv.grow(-2.0), Color(0.72, 0.88, 0.98), 9)
			ci.draw_arc(rv.get_center(), 6.0, 0, TAU, 18, Color(1, 1, 1, 0.8), 1.2)
			ci.draw_line(rv.position + Vector2(5, rv.size.y * 0.5), rv.end - Vector2(5, rv.size.y * 0.5), Color(0.9, 0.3, 0.3, 0.8), 1.2)
		"pool":
			var pv := Rect2(r.position.x, r.position.y + 10.0, r.size.x, r.size.y - 22.0)
			Icons.rr(ci, pv.grow(2.0), Color(0.92, 0.94, 0.96), 4)
			Icons.rr(ci, pv, Color(0.25, 0.7, 0.9), 3)
			for k in 4:
				ci.draw_line(pv.position + Vector2(3, 6.0 + float(k) * 8.0), pv.position + Vector2(pv.size.x - 3, 6.0 + float(k) * 8.0), Color(1, 1, 1, 0.3), 1.0)
		"boat":
			var wv := Rect2(r.position.x, r.position.y + 8.0, r.size.x, r.size.y - 16.0)
			Icons.rr(ci, wv, Color(0.28, 0.6, 0.85), 4)
			var bc := wv.get_center()
			ci.draw_colored_polygon(PackedVector2Array([bc + Vector2(-9, 0), bc + Vector2(9, 0), bc + Vector2(6, 6), bc + Vector2(-6, 6)]), Color(0.95, 0.95, 1.0))
			ci.draw_line(bc + Vector2(0, 0), bc + Vector2(0, -12), Color(0.5, 0.4, 0.3), 1.2)
			ci.draw_colored_polygon(PackedVector2Array([bc + Vector2(0, -12), bc + Vector2(8, -2), bc + Vector2(0, -2)]), Color(0.95, 0.3, 0.3))
