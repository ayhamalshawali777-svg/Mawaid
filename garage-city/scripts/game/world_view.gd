extends Node2D
## Dynamic world layer, redrawn every frame: buildings, cars, signals, effects, weather and the build ghost.
## The static map underneath lives in terrain_layer.gd.

const D = preload("res://scripts/core/data.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL
const C_WATER2 := Color(0.55, 0.78, 0.95)
const HOUSE_COLS := [Color(0.95, 0.80, 0.62), Color(0.93, 0.72, 0.72), Color(0.78, 0.86, 0.95), Color(0.88, 0.85, 0.66), Color(0.82, 0.76, 0.92)]

var game            # the Game node: sim, hover/tool state, popups, effects
var sim
var anim_t := 0.0
var _font: Font
var _sb := StyleBoxFlat.new()
var _marks := {}
var _ver := -1
var _water: Array = []
var _signals: Array = []
var _junctions: Array = []


func setup(g) -> void:
	game = g
	sim = g.sim
	_font = Tr.font()
	_water.clear()
	for i in sim.NCELLS:
		if sim.terrain[i] == 1:
			_water.append(i)


func refresh_font() -> void:
	_font = Tr.font()


func _process(delta: float) -> void:
	anim_t += delta
	if sim.net_ver != _ver:
		_ver = sim.net_ver
		_rebuild_marks()
		_signals.clear()
		_junctions.clear()
		for i in sim.NCELLS:
			if sim.road[i] == 0:
				continue
			if sim.ctrl[i] == 1:
				_signals.append(i)
			elif sim.ctrl[i] == 0 and sim.nbr_count(i) >= 3:
				_junctions.append(i)
	queue_redraw()


func _rr(r: Rect2, color: Color, radius: int = 4) -> void:
	_sb.bg_color = color
	_sb.set_corner_radius_all(radius)
	draw_style_box(_sb, r)


func _txt(pos: Vector2, text: String, size: int, color: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font, pos, text, align as HorizontalAlignment, width, size, color)


func _draw() -> void:
	_draw_water_waves()
	_draw_roadworks()
	_draw_signals()
	_draw_junction_warnings()
	if game.night:
		draw_rect(Rect2(0, 0, MAP_W, MAP_H), Color(0.03, 0.05, 0.18, 0.5))
	_draw_buildings()
	_draw_cars()
	_draw_fx()
	if game.fog:
		_draw_fog()
	if game.rain:
		_draw_rain()
	_draw_ghost()
	_draw_popups()


func _draw_water_waves() -> void:
	for i in _water:
		var x: int = i % COLS
		var y: int = i / COLS
		var ph := anim_t * 1.3 + float(x * 7 + y * 3)
		var wy: float = y * CELL + CELL * 0.5 + sin(ph) * 3.0
		draw_line(Vector2(x * CELL + 8, wy), Vector2(x * CELL + 20, wy), C_WATER2, 2.0)
		draw_line(Vector2(x * CELL + 22, wy + 9), Vector2(x * CELL + 31, wy + 9), C_WATER2, 2.0)


func _draw_roadworks() -> void:
	if not sim.st["events"]:
		return
	for i in sim.NCELLS:
		if sim.blocked[i] > sim.time and sim.road[i] > 0:
			var r := Rect2((i % COLS) * CELL, (i / COLS) * CELL, CELL, CELL)
			draw_rect(r, Color(1.0, 0.6, 0.1, 0.35))
			for k in range(-2, 3):
				draw_line(r.position + Vector2(k * 10, CELL), r.position + Vector2(k * 10 + CELL, 0), Color(1, 1, 1, 0.7), 4.0)
			for corner in [Vector2(6, 6), Vector2(CELL - 6, CELL - 6)]:
				draw_colored_polygon(PackedVector2Array([r.position + corner + Vector2(0, -6), r.position + corner + Vector2(-5, 5), r.position + corner + Vector2(5, 5)]), Color(1.0, 0.45, 0.05))


func _draw_signals() -> void:
	for i in _signals:
		var c: Vector2 = sim.center(i)
		var st: int = sim.signal_state(i)
		var gc := Color(0.35, 0.95, 0.45)
		var rc := Color(0.95, 0.25, 0.2)
		var h_col := gc if st == 0 else rc
		var v_col := gc if st == 1 else rc
		draw_circle(c, 5.0, Color(0.1, 0.12, 0.16))
		for s in [-1.0, 1.0]:
			draw_circle(c + Vector2(s * 15.0, 0), 3.5, h_col)
			draw_circle(c + Vector2(0, s * 15.0), 3.5, v_col)


func _draw_junction_warnings() -> void:
	var a := 0.5 + 0.3 * sin(anim_t * 4.0)
	for i in _junctions:
		var p := Vector2((i % COLS) * CELL + CELL - 8, (i / COLS) * CELL + 8)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(-5, 4), p + Vector2(5, 4)]), Color(1.0, 0.85, 0.2, a))


func _draw_buildings() -> void:
	for b in sim.buildings:
		if b.removed:
			continue
		if b.kind == "house":
			_draw_house(b)
		else:
			_draw_garage(b)


func _door_marks(b, color: Color) -> void:
	for p in _marks.get(b, []):
		draw_circle(p, 3.5, color)


## Pre-computes where the little "connected" dots go on every building (only when the network changes).
func _rebuild_marks() -> void:
	_marks.clear()
	for b in sim.buildings:
		if b.removed:
			continue
		var list: Array = []
		for dc in sim.doors_of(b):
			for yy in range(b.y, b.y + b.h):
				for xx in range(b.x, b.x + b.w):
					for d in 4:
						var nx: int = xx + sim.DX[d]
						var ny: int = yy + sim.DY[d]
						if sim.inb(nx, ny) and sim.idx(nx, ny) == dc:
							list.append(Vector2((xx + 0.5) * CELL, (yy + 0.5) * CELL) + Vector2(sim.DX[d], sim.DY[d]) * (CELL * 0.5 - 2.0))
		_marks[b] = list


func _draw_house(b) -> void:
	var x0: float = b.x * CELL
	var y0: float = b.y * CELL
	var col: Color = HOUSE_COLS[(b.x * 7 + b.y * 13) % HOUSE_COLS.size()]
	_rr(Rect2(x0 + 6, y0 + 8, CELL - 10, CELL - 10), Color(0, 0, 0, 0.18), 6)
	_rr(Rect2(x0 + 5, y0 + 5, CELL - 10, CELL - 10), col, 6)
	_rr(Rect2(x0 + 9, y0 + 9, CELL - 18, CELL - 18), col.darkened(0.25), 4)
	draw_rect(Rect2(x0 + 22, y0 + 10, 4, 6), col.darkened(0.45))
	_door_marks(b, Color(1, 1, 1, 0.9))
	var n: int = mini(b.pending.size(), 6)
	for k in n:
		var r = b.pending[k]
		var c := Vector2(x0 + CELL * 0.5 + (k - (n - 1) * 0.5) * 14.0, y0 - 7)
		var tc: Color = D.TYPES[r.type]["color"]
		draw_circle(c, 6.5, Color(0, 0, 0, 0.45))
		draw_circle(c, 5.0, tc)
		var frac: float = clampf(r.p / r.pm, 0.0, 1.0)
		var rc := Color(0.4, 0.95, 0.5).lerp(Color(1.0, 0.25, 0.2), 1.0 - frac)
		draw_arc(c, 8.0, -PI / 2.0, -PI / 2.0 + TAU * frac, 16, rc, 2.5)
		if r.em:
			draw_rect(Rect2(c.x - 1, c.y - 3.5, 2, 7), Color(0.9, 0.1, 0.1))
			draw_rect(Rect2(c.x - 3.5, c.y - 1, 7, 2), Color(0.9, 0.1, 0.1))
	if sim.doors_of(b).is_empty():
		var a := 0.6 + 0.4 * sin(anim_t * 5.0)
		var c2 := Vector2(x0 + CELL - 4, y0 + 4)
		draw_circle(c2, 7.0, Color(0.95, 0.25, 0.2, a))
		_txt(c2 + Vector2(-5, 5), "!", 14, Color.WHITE, 10.0, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_garage(b) -> void:
	var x0: float = b.x * CELL
	var y0: float = b.y * CELL
	var w: float = b.w * CELL
	var tcol: Color = D.TYPES[b.type]["color"]
	_rr(Rect2(x0 + 4, y0 + 6, w - 4, w - 4), Color(0, 0, 0, 0.2), 8)
	_rr(Rect2(x0 + 2, y0 + 2, w - 6, w - 6), Color(0.19, 0.22, 0.29), 8)
	_rr(Rect2(x0 + 5, y0 + 5, w - 12, 28), tcol, 6)
	var tc := Color(0.1, 0.12, 0.18) if b.type == D.T_ER or b.type == D.T_WASH else Color.WHITE
	_txt(Vector2(x0 + 5, y0 + 27), Tr.t("short.%d" % b.type), 24, tc, w - 12, HORIZONTAL_ALIGNMENT_CENTER)
	if b.type == D.T_ER:
		draw_rect(Rect2(x0 + 12, y0 + 18, 14, 4), Color(0.9, 0.1, 0.1))
	for i in b.bays:
		var bx: float = x0 + 8 + i * 16.5
		_rr(Rect2(bx, y0 + 38, 14, 28), Color(0.1, 0.12, 0.17), 3)
		if i < b.active.size():
			var a: Dictionary = b.active[i]
			var frac: float = clampf(a["t"] / a["tot"], 0.0, 1.0)
			var hh: float = 26.0 * frac
			_rr(Rect2(bx + 1, y0 + 39 + (26.0 - hh), 12, maxf(hh, 2.0)), tcol.lightened(0.1), 2)
	for k in b.parked.size():
		draw_circle(Vector2(x0 + w - 12 - k * 9, y0 + 36), 3.2, Color(1, 1, 1, 0.9))
	for k in b.turbo:
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + w - 9, y0 + 50 + k * 8), Vector2(x0 + w - 15, y0 + 55 + k * 8), Vector2(x0 + w - 3, y0 + 55 + k * 8)]), Color(1.0, 0.8, 0.2))
	var load: int = b.used() + b.incoming
	if load >= b.cap():
		var a2 := 0.55 + 0.4 * sin(anim_t * 6.0)
		draw_rect(Rect2(x0 + 1, y0 + 1, w - 4, w - 4), Color(1.0, 0.3, 0.25, a2), false, 3.0)
	if b.flash > 0.0:
		draw_rect(Rect2(x0 + 1, y0 + 1, w - 4, w - 4), Color(1, 1, 1, b.flash * 0.8), false, 3.0)
	_door_marks(b, tcol)


func _draw_cars() -> void:
	for c in sim.cars:
		var tcol: Color = D.TYPES[c.type]["color"]
		var crashed: bool = c.crash_until >= 0.0
		var body: Color = tcol if not crashed else tcol.darkened(0.5)
		draw_set_transform(c.pos, c.angle, Vector2.ONE)
		if game.night and not crashed:
			draw_colored_polygon(PackedVector2Array([Vector2(8, -3), Vector2(34, -12), Vector2(34, 12), Vector2(8, 3)]), Color(1.0, 0.95, 0.6, 0.16))
		draw_rect(Rect2(-8, -4, 17, 11), Color(0, 0, 0, 0.22))
		draw_rect(Rect2(-8, -5, 16, 10), body)
		draw_rect(Rect2(0, -4, 5, 8), Color(0.15, 0.2, 0.3, 0.9))
		draw_rect(Rect2(7, -4, 2, 2), Color(1, 0.95, 0.6))
		draw_rect(Rect2(7, 2, 2, 2), Color(1, 0.95, 0.6))
		if c.em and not crashed:
			var fl := int(anim_t * 8.0) % 2 == 0
			draw_rect(Rect2(-3, -4, 3, 3), Color(1, 0.1, 0.1) if fl else Color(0.2, 0.3, 1.0))
			draw_rect(Rect2(-3, 1, 3, 3), Color(0.2, 0.3, 1.0) if fl else Color(1, 0.1, 0.1))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if crashed:
			for k in 3:
				var ph := fmod(anim_t * 0.8 + k * 0.33, 1.0)
				draw_circle(c.pos + Vector2(sin(ph * 6.0 + k) * 4.0, -8.0 - ph * 18.0), 4.0 + ph * 4.0, Color(0.25, 0.25, 0.28, 0.5 * (1.0 - ph)))
			if int(anim_t * 4.0) % 2 == 0:
				draw_colored_polygon(PackedVector2Array([c.pos + Vector2(0, -16), c.pos + Vector2(-6, -5), c.pos + Vector2(6, -5)]), Color(1.0, 0.7, 0.1))
		else:
			var frac: float = clampf(c.p / c.pm, 0.0, 1.0)
			if frac < 0.6:
				var bw := 16.0
				draw_rect(Rect2(c.pos.x - 8, c.pos.y - 13, bw, 3), Color(0, 0, 0, 0.55))
				var rc := Color(1.0, 0.8, 0.2).lerp(Color(1.0, 0.2, 0.15), 1.0 - frac / 0.6)
				draw_rect(Rect2(c.pos.x - 8, c.pos.y - 13, bw * (frac / 0.6), 3), rc)


func _draw_fx() -> void:
	for f in game.fx:
		var t: float = f["age"] / 0.7
		draw_arc(f["pos"], 8.0 + t * 40.0, 0.0, TAU, 24, Color(1.0, 0.6, 0.15, 1.0 - t), 4.0)
		draw_circle(f["pos"], 14.0 * (1.0 - t), Color(1.0, 0.95, 0.7, 0.8 * (1.0 - t)))


func _draw_popups() -> void:
	for p in game.popups:
		var t: float = p["age"] / 1.3
		var col: Color = p["color"]
		col.a = 1.0 - t * t
		var pos: Vector2 = p["pos"] + Vector2(-60, -18 - t * 26.0)
		var txt: String = Tr.t(p["text"])
		draw_string_outline(_font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, 5, Color(0, 0, 0, col.a * 0.8))
		draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, col)


func _draw_fog() -> void:
	var fc := Color(0.85, 0.88, 0.93, 0.16)
	var fb := Color(0.9, 0.92, 0.96, 0.09)
	if game.night:
		fc = Color(0.42, 0.48, 0.65, 0.12)
		fb = Color(0.5, 0.56, 0.72, 0.07)
	draw_rect(Rect2(0, 0, MAP_W, MAP_H), fc)
	for i in 9:
		var cx := fmod(float(i) * 233.0 + anim_t * (6.0 + float(i % 3) * 3.0), MAP_W + 400.0) - 200.0
		var cy := 70.0 + fmod(float(i) * 97.0, MAP_H - 100.0)
		draw_circle(Vector2(cx, cy), 120.0 + float(i % 4) * 30.0, fb)


func _draw_rain() -> void:
	draw_rect(Rect2(0, 0, MAP_W, MAP_H), Color(0.1, 0.15, 0.3, 0.10))
	for i in 140:
		var x := fmod(float(i) * 97.3 + anim_t * 50.0, MAP_W)
		var y := fmod(float(i) * 53.7 + anim_t * (520.0 + float(i % 5) * 60.0), MAP_H)
		draw_line(Vector2(x, y), Vector2(x - 4, y + 13), Color(0.8, 0.9, 1.0, 0.35), 1.5)


func _draw_ghost() -> void:
	if game.phase != "play" or not sim.inb(game.hover.x, game.hover.y):
		return
	var t: String = game.drag_tool if game.dragging else game.tool
	if t.begins_with("g"):
		var tl: Vector2i = game.ghost_top_left()
		var type := int(t.substr(1))
		var ok: bool = sim.can_place_garage(tl.x, tl.y) and sim.money >= int(D.TYPES[type]["cost"])
		var col := Color(0.3, 0.9, 0.5, 0.45) if ok else Color(1.0, 0.3, 0.3, 0.45)
		draw_rect(Rect2(tl.x * CELL, tl.y * CELL, CELL * 2, CELL * 2), col)
		draw_rect(Rect2(tl.x * CELL, tl.y * CELL, CELL * 2, CELL * 2), Color(1, 1, 1, 0.8), false, 2.0)
		_txt(Vector2(tl.x * CELL, tl.y * CELL + 50), Tr.t("short.%d" % type), 30, Color(1, 1, 1, 0.9), CELL * 2, HORIZONTAL_ALIGNMENT_CENTER)
	elif t == "bay" or t == "turbo":
		var g = sim.garage_at_cell(game.hover.x, game.hover.y)
		if g != null:
			draw_rect(Rect2(g.x * CELL, g.y * CELL, CELL * 2, CELL * 2), Color(1, 1, 1, 0.9), false, 3.0)
	else:
		draw_rect(Rect2(game.hover.x * CELL, game.hover.y * CELL, CELL, CELL), Color(1, 1, 1, 0.7), false, 2.0)

