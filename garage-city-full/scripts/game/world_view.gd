extends Node2D
## Dynamic world layer, redrawn every frame: buildings, cars, signals, effects, weather and the build ghost.
## The static map underneath lives in terrain_layer.gd.

const D = preload("res://scripts/core/data.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const CArt = preload("res://scripts/game/construction_art.gd")
const Art = preload("res://scripts/game/art.gd")
const S = preload("res://scripts/game/sprites.gd")
const BridgeArt = preload("res://scripts/game/bridge_art.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Tram = preload("res://scripts/core/tram.gd")
const Pics = preload("res://scripts/game/pics.gd")
const Planner = preload("res://scripts/game/planner.gd")
const Life = preload("res://scripts/game/life.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Town = preload("res://scripts/game/town_art.gd")
const Venues = preload("res://scripts/core/venues.gd")
const Save = preload("res://scripts/systems/save.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL
const SHARP := 2.5

var game            # the Game node: sim, hover/tool state, popups, effects
var sim
var anim_t := 0.0
var _font: Font
var _doors := {}
var _ver := -1
var _signals: Array = []
var _blocked: Array = []         # cells closed by roadworks (looked up twice a second)
var _scan_t := 0.0
var _symbols := false
var _posts: Array = []           # masts, cameras and crossing lights: [foot, picture, crossing (-1 none), camera (-1 none)]
var _stands: Array = []          # stations: [cell, side of the track]
var film := false                 # the replay is running: only the town, no work, no signs, no hints
var heat_on := false              # the traffic view
var _over := {}                 # overpass cell -> direction of its deck (another road runs underneath)
var _fx_on := true
var _joins: Array = []          # buildings without a road that the current plan would connect
var _joins_key := ""
var _spots: Array = []          # free cells a station could stand on
var _spot_t := -1.0
var _spot_ver := -1
var life: Life


func setup(g) -> void:
	game = g
	sim = g.sim
	life = Life.new()
	life.setup(sim)
	_font = Tr.font()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func refresh_font() -> void:
	_font = Tr.font()


func _process(delta: float) -> void:
	anim_t += delta
	life.update(delta, game.night)
	if sim.net_ver != _ver:
		_ver = sim.net_ver
		_doors.clear()
		for b in sim.buildings:
			if not b.removed:
				_doors[b] = not sim.doors_of(b).is_empty()
		_signals.clear()
		_over.clear()
		_find_posts()
		for i in sim.NCELLS:
			if sim.road[i] == 0:
				continue
			if sim.ctrl[i] == 1:
				_signals.append(i)
			elif sim.ctrl[i] == 3:
				var ax: int = sim.bridge_axis(i)
				if BridgeArt.crosses(sim, i, ax):
					_over[i] = ax
	_scan_t -= delta
	if _scan_t <= 0.0 and sim.st["events"]:
		_scan_t = 0.5
		_blocked.clear()
		for i in sim.NCELLS:
			if sim.blocked[i] > sim.time:
				_blocked.append(i)
	queue_redraw()


## What stands on poles along the tram tracks and roads (their places only change with the network).
func _find_posts() -> void:
	_posts.clear()
	_stands.clear()
	for i in sim.NCELLS:
		var c: Vector2 = sim.center(i)
		if sim.stop[i] > 0:
			_stands.append([i, TramArt.SIDE[sim.stop[i] - 1]])
		if sim.rail[i] > 0:
			var ax: int = sim.rail_axis(i)
			if sim.road[i] == 0:
				if (i % COLS + i / COLS) % 3 == 0 and (ax == 0 or ax == 1):
					_posts.append([c, S.MAST + ax, -1, -1])
				continue
			for d in 4:                       # a light on the right-hand side of every road that comes to the crossing
				var n: int = sim.step_cell(i, d)
				if n >= 0 and sim.road[n] > 0:
					var at: Vector2 = [Vector2(-12, -17), Vector2(12, 17), Vector2(17, -12), Vector2(-17, 12)][d]
					_posts.append([sim.center(n) + at, S.LIGHT, i, -1])
		if sim.radar[i] > 0:
			var spot: Array = TramArt.camera_spot(sim, i)
			_posts.append([c + spot[0], S.CAMERA + int(spot[1]), -1, i])
	_posts.sort_custom(func(a, b): return a[0].y < b[0].y)


## Trams, the people waiting for them and everything on poles, from back to front.
func _draw_trams() -> void:
	var list: Array = []
	for t in sim.tram.trams:
		if not t.shown:
			list.append([t.middle().y + 6.0, t])
	for st in _stands:
		var i: int = st[0]
		for l in sim.tram.lines:
			for s in l.stations:
				if s["cells"].has(i):
					var cells: int = s["cells"].size()
					var n: int = mini(int(sim.tram.waiting.get(s["key"], 0)), 5 * cells)
					var mine: int = (n + cells - 1 - s["cells"].find(i)) / cells
					var v: Vector2 = TramArt.DV[st[1]]
					for k in mine:
						var foot: Vector2 = sim.center(i) + v * (9.0 if st[1] == 2 else 11.0) + v.orthogonal() * (-13.0 + k * 6.0) + Vector2(0, 3.0)
						list.append([foot.y, i * 7 + k * 5, foot])
	for p in _posts:
		list.append([p[0].y, p])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for e in list:
		if e[1] is int:
			S.person(self, e[1], e[2])
		elif e[1] is Array:
			var p: Array = e[1]
			var pic: int = p[1]
			if p[2] >= 0 and sim.tram.closed.has(p[2]):
				pic += 1 + int(anim_t * 2.6) % 2
				S.pole(self, pic, p[0])
				S.glow(self, p[0] + Vector2(-1.9 if pic == S.LIGHT + 1 else 1.9, -15.1), 7.0, Color(1, 0.2, 0.12, 0.7))
				continue
			S.pole(self, pic, p[0])
			if p[3] >= 0 and sim.time - float(sim.radar_flash.get(p[3], -9.0)) < 0.35:
				var lens: Vector2 = p[0] + Vector2(3.0 if pic == S.CAMERA else -3.0, -24.0)
				S.glow(self, lens, 40.0, Color(1, 1, 1, 0.9))
				S.dot(self, lens, 3.4, Color.WHITE)
		else:
			TramArt.tram(self, e[1].at)


## The cells a station serves.
func _draw_coverage(cell: int, a: float) -> void:
	var r := int(Tram.RANGE)
	var cx: int = cell % COLS
	var cy: int = cell / COLS
	for y in range(maxi(0, cy - r), mini(ROWS, cy + r + 1)):
		var half := 0
		while Tram.covers(cell, cx + half + 1, y):
			half += 1
		var x0: int = maxi(0, cx - half)
		var x1: int = mini(COLS, cx + half + 1)
		S.fill(self, Rect2(x0 * CELL, y * CELL, (x1 - x0) * CELL, CELL), Color(0.35, 0.78, 1.0, 0.26 * a))
		if a < 1.0:
			continue                    # (outlines only around the one that is being placed)
		for x in range(x0, x1):
			for d in 4:
				var q := Vector2i(x + sim.DX[d], y + sim.DY[d])
				if not Tram.covers(cell, q.x, q.y):
					var o := Vector2(x, y) * CELL
					var edge: Rect2 = [Rect2(o.x + CELL - 1.0, o.y, 2, CELL), Rect2(o.x - 1.0, o.y, 2, CELL), Rect2(o.x, o.y + CELL - 1.0, CELL, 2), Rect2(o.x, o.y - 1.0, CELL, 2)][d]
					S.fill(self, edge, Color(0.75, 0.95, 1.0, 0.95 * a))


## While a station, tram or camera is in the hand: where it can go, and what is served already.
func _draw_extra_spots(t: String, at: Vector2i) -> void:
	var pulse := 0.55 + 0.25 * sin(anim_t * 4.0)
	if t == "stop":
		for st in _stands:
			_draw_coverage(st[0], 0.55)
		if sim.inb(at.x, at.y) and game.build.extra_problem("stop", at.x, at.y) == "":
			_draw_coverage(sim.idx(at.x, at.y), 1.0)
			for b in sim.buildings:
				if b.kind == "house" and not b.removed and Tram.covers(sim.idx(at.x, at.y), b.x, b.y):
					S.fill(self, Rect2(b.x * CELL + 1, b.y * CELL + 1, CELL - 2, CELL - 2), Color(1, 1, 1, 0.95), false, 2.0)
		if anim_t - _spot_t > 0.3 or _spot_ver != sim.net_ver:
			_spot_t = anim_t
			_spot_ver = sim.net_ver
			_spots.clear()
			for l in sim.tram.lines:
				for c in l.cells:
					for d in 4:
						var q: int = sim.step_cell(c, d)
						if q >= 0 and not _spots.has(q) and game.build.extra_problem("stop", q % COLS, q / COLS) == "":
							_spots.append(q)
		for q in _spots:
			S.rr(self, Rect2((q % COLS) * CELL + 5, (q / COLS) * CELL + 5, CELL - 10, CELL - 10), Color(0.4, 0.95, 0.6, pulse * 0.6), 5)
	elif t == "tram":
		for l in sim.tram.lines:
			var ok: bool = game.build.extra_problem("tram", l.cells[0] % COLS, l.cells[0] / COLS) == ""
			for c in l.cells:
				S.fill(self, Rect2((c % COLS) * CELL + 2, (c / COLS) * CELL + 2, CELL - 4, CELL - 4), Color(0.4, 0.95, 0.6, pulse * 0.6) if ok else Color(1.0, 0.4, 0.3, pulse * 0.35))


## Text on the map. The letters are made larger and drawn smaller, so they stay sharp when the map is zoomed in.
func _txt(pos: Vector2, text: String, size: float, color: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_set_transform(pos, 0.0, Vector2(1.0, 1.0) / SHARP)
	draw_string(_font, Vector2.ZERO, text, align as HorizontalAlignment, width * SHARP if width > 0.0 else -1.0, int(size * SHARP), color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	_fx_on = Save.get_setting("fx")
	_symbols = bool(Save.get_setting("symbols"))
	# (water waves are drawn by WaterLayer)
	if not film:
		_draw_roadworks()
		if heat_on:
			Town.heat(self, sim, anim_t)
		game.build.draw_ground(self, anim_t)
	_draw_signals()
	if not film:
		_draw_junction_warnings()
	_draw_buildings()
	if _fx_on:
		life.draw_ground_life(self, game.night, game.rain)
	_draw_cars()
	_draw_trams()
	if not film:
		_draw_ambulance()
		game.build.draw_vehicles(self, anim_t)
		game.build.draw_sites(self, anim_t, _font)
		game.build.draw_fixtures(self, anim_t)
		_draw_closing()
	if _fx_on:
		life.draw_sky_life(self, game.night, game.rain)
	if game.night:
		S.fill(self, Rect2(0, 0, MAP_W, MAP_H), Color(0.02, 0.04, 0.16, 0.56))
		_draw_night_lights()
	elif _fx_on:
		_draw_daylight_tint()
	_draw_fx()
	if game.fog:
		_draw_fog()
	if game.rain:
		_draw_rain()
	if game.snow:
		_draw_snow()
	if game.sand:
		_draw_sand()
	if sim.is_blackout():
		S.fill(self, Rect2(0, 0, MAP_W, MAP_H), Color(0.0, 0.02, 0.1, 0.22))
	if not film:
		_draw_ghost()
		_draw_popups()


func _draw_daylight_tint() -> void:
	var h: float = sim.hour()
	var a := 0.0
	var col := Color(1.0, 0.72, 0.42)
	if h < 9.0:
		a = clampf((9.0 - h) / 4.0, 0.0, 1.0) * 0.14
	elif h > 16.0:
		a = clampf((h - 16.0) / 4.0, 0.0, 1.0) * 0.2
		col = Color(1.0, 0.55, 0.3)
	if a > 0.005:
		S.fill(self, Rect2(0, 0, MAP_W, MAP_H), Color(col.r, col.g, col.b, a))


## Glows drawn after the night overlay: lit windows, signal halos, headlight pools and garage signs.
func _draw_night_lights() -> void:
	for b in sim.buildings:
		if b.removed:
			continue
		if b.kind == "house" and b.build_t > 0.0:
			continue
		if b.kind == "house":
			var x0: float = b.x * CELL
			var y0: float = b.y * CELL
			S.fill(self, Rect2(x0 + 8, y0 + 21, 7, 6), Color(1.0, 0.82, 0.4, 0.95))
			S.fill(self, Rect2(x0 + 23, y0 + 21, 7, 6), Color(1.0, 0.82, 0.4, 0.95))
			S.glow(self, Vector2(x0 + CELL * 0.5, y0 + CELL * 0.5), 34.0, Color(1.0, 0.8, 0.4, 0.32))
			if Art.hash2(b.x, b.y, 520) > 0.6:   # a television flickering in one of the windows
				var fl: float = 0.5 + 0.5 * sin(anim_t * 7.0 + float(b.x))
				S.fill(self, Rect2(x0 + 23, y0 + 21, 7, 6), Color(0.45, 0.65, 1.0, 0.35 + 0.4 * fl))
		else:
			var gc: Color = D.TYPES[b.type]["color"]
			var w: float = b.w * CELL
			S.glow(self, Vector2(b.x * CELL + w * 0.5, b.y * CELL + w * 0.5), w * 1.0, Color(gc.r, gc.g, gc.b, 0.42))
			S.rr(self, Rect2(b.x * CELL + 4, b.y * CELL + 15, w - 10, 21), Color(gc.r, gc.g, gc.b, 0.35), 3)
	for lp in game.map.lamps:
		S.glow(self, lp, 46.0, Color(1.0, 0.85, 0.5, 0.34))
		S.glow(self, lp, 16.0, Color(1.0, 0.95, 0.75, 0.55))
	for i in _signals:
		var c: Vector2 = sim.center(i)
		var st: int = sim.signal_state(i)
		if sim.is_blackout():
			continue
		S.glow(self, c, 30.0, Color(0.4, 0.9, 0.5, 0.28) if st == 0 else Color(0.95, 0.3, 0.25, 0.28))
	for st in _stands:
		S.glow(self, sim.center(st[0]), 40.0, Color(0.75, 0.9, 1.0, 0.4))
	for t in sim.tram.trams:
		var nose: Vector2 = t.at(0.0)
		S.glow(self, nose + (nose - t.at(6.0)).normalized() * 16.0, 34.0, Color(1.0, 0.95, 0.7, 0.45))
		for k in 5:
			S.glow(self, t.at(8.0 + k * 15.75) + Vector2(0, -2), 17.0, Color(1.0, 0.86, 0.5, 0.42))
	for c in sim.cars:
		if c.crash_until >= 0.0:
			continue
		var fwd := Vector2.from_angle(c.angle)
		var o: Vector2 = c.pos
		S.glow(self, o + fwd * 20.0, 26.0, Color(1.0, 0.95, 0.65, 0.42))
		S.glow(self, o + fwd * 7.0, 13.0, Color(1.0, 0.95, 0.7, 0.4))
		S.glow(self, o - fwd * 11.0, 9.0, Color(1.0, 0.15, 0.1, 0.45))


func _draw_roadworks() -> void:
	for i in _blocked:
		if sim.blocked[i] > sim.time and sim.road[i] > 0:
			var r := Rect2((i % COLS) * CELL, (i / COLS) * CELL, CELL, CELL)
			S.fill(self, r, Color(1.0, 0.6, 0.1, 0.35))
			for k in range(-2, 3):
				S.line(self, r.position + Vector2(k * 10, CELL), r.position + Vector2(k * 10 + CELL, 0), Color(1, 1, 1, 0.7), 4.0)
			for corner in [Vector2(6, 6), Vector2(CELL - 6, CELL - 6)]:
				draw_colored_polygon(PackedVector2Array([r.position + corner + Vector2(0, -6), r.position + corner + Vector2(-5, 5), r.position + corner + Vector2(5, 5)]), Color(1.0, 0.45, 0.05))


func _draw_signals() -> void:
	var dark: bool = sim.is_blackout()
	for i in _signals:
		var c: Vector2 = sim.center(i)
		var st: int = sim.signal_state(i)
		if dark:
			# power cut: unlit heads with a slow amber blink
			S.dot(self, c, 5.0, Color(0.1, 0.12, 0.16))
			var on: bool = int(anim_t * 2.0) % 2 == 0
			for s in [-1.0, 1.0]:
				for off in [Vector2(s * 15.0, 0), Vector2(0, s * 15.0)]:
					S.dot(self, c + (off as Vector2), 5.0, Color(0.08, 0.09, 0.12))
					S.dot(self, c + (off as Vector2), 3.6, Color(1.0, 0.7, 0.15) if on else Color(0.2, 0.18, 0.12))
			continue
		var gc := Color(0.35, 0.95, 0.45)
		var rc := Color(0.95, 0.25, 0.2)
		var h_col := gc if st == 0 else rc
		var v_col := gc if st == 1 else rc
		S.dot(self, c + Vector2(1.5, 2.0), 5.5, Color(0, 0, 0, 0.3))
		S.dot(self, c, 5.0, Color(0.1, 0.12, 0.16))
		S.dot(self, c, 2.4, Color(0.3, 0.33, 0.4))
		for s in [-1.0, 1.0]:
			for pair in [[Vector2(s * 15.0, 0), h_col], [Vector2(0, s * 15.0), v_col]]:
				var p: Vector2 = c + (pair[0] as Vector2)
				var lc: Color = pair[1]
				S.dot(self, p, 5.0, Color(0.08, 0.09, 0.12))
				S.dot(self, p, 3.6, lc)
				S.dot(self, p + Vector2(-0.8, -0.9), 1.1, Color(1, 1, 1, 0.55))


## A crossing that carries so much traffic from two sides that it needs a signal, a roundabout or a bridge (sim.busy_cells):
## a small amber traffic-light badge over the corner. Quiet junctions sort themselves out and show nothing.
func _draw_junction_warnings() -> void:
	for i in sim.busy_cells:
		var bob := sin(anim_t * 3.0) * 1.2
		var p := Vector2((i % COLS) * CELL + CELL - 3.0, (i / COLS) * CELL + 1.0 + bob)
		S.ring(self, p, 10.5 + 2.5 * fposmod(anim_t * 0.8, 1.0) * 2.0, 1.4, Color(1.0, 0.72, 0.15, 0.8 * (1.0 - fposmod(anim_t * 0.8, 1.0))))
		S.dot(self, p + Vector2(0.8, 1.4), 9.6, Color(0, 0, 0, 0.35))
		S.dot(self, p, 9.4, Color(1.0, 0.72, 0.15))
		S.dot(self, p, 8.0, Color(0.13, 0.15, 0.2))
		S.icon(self, "signal", p, 5.6)


func _draw_buildings() -> void:
	for b in sim.buildings:
		if b.removed:
			continue
		if b.kind == "house":
			_draw_house(b)
		elif b.kind == "landmark":
			_draw_landmark(b)
		else:
			_draw_garage(b)


## Is this building joined to the road network? (looked up once per network change)
func _joined(b) -> bool:
	return bool(_doors.get(b, true))


func _draw_pending(b, cx: float, top: float) -> void:
	var n: int = mini(b.pending.size(), 6)
	for k in n:
		var r = b.pending[k]
		var c := Vector2(cx + (k - (n - 1) * 0.5) * 17.0, top)
		var tc: Color = D.TYPES[r.type]["color"]
		draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 7), c + Vector2(3, 7), c + Vector2(0, 12)]), Color(1, 1, 1, 0.92))
		S.dot(self, c, 8.8, Color(0, 0, 0, 0.35))
		S.dot(self, c, 8.0, Color(1, 1, 1, 0.95))
		S.dot(self, c, 6.0, tc)
		S.icon(self, "t%d" % r.type, c, 3.8)
		var frac: float = clampf(r.p / r.pm, 0.0, 1.0)
		var rc := Color(0.4, 0.95, 0.5).lerp(Color(1.0, 0.25, 0.2), 1.0 - frac)
		S.arc(self, c, 11.6, frac, rc)
		if r.vip:
			S.icon(self, "vip", c + Vector2(0, -15), 6.5)
			S.ring(self, c, 12.6, 1.6, Color(1.0, 0.82, 0.25))
		if r.then >= 0:
			var sc: Color = D.TYPES[r.then]["color"]
			S.dot(self, c + Vector2(8, -8), 5.2, Color(1, 1, 1, 0.95))
			S.dot(self, c + Vector2(8, -8), 3.8, sc)
		if r.em:
			S.dot(self, c + Vector2(7, -7), 4.0, Color(0.9, 0.1, 0.1))
			S.fill(self, Rect2(c.x + 6.5, c.y - 9.5, 1, 5), Color.WHITE)
			S.fill(self, Rect2(c.x + 4.5, c.y - 7.5, 5, 1), Color.WHITE)


func _draw_house(b) -> void:
	var x0: float = b.x * CELL
	var y0: float = b.y * CELL
	if b.build_t > 0.0:
		_draw_house_site(b, x0, y0)
		return
	if film:
		return
	_draw_pending(b, x0 + CELL * 0.5, y0 - 9)
	if b.ask_t > 0.0 or b.ask_ok > sim.time:
		var bob: float = sin(anim_t * 2.4 + b.x) * 1.2
		TramArt.bubble(self, Vector2(x0 + CELL * 0.5, y0 - (8.0 if b.pending.is_empty() else 34.0) - (6.0 if not _joined(b) else 0.0) + bob), b.ask_t / b.ask_max, b.ask_t < Tram.ASK_RED, b.ask_ok > sim.time)
	if not _joined(b):
		var a := 0.6 + 0.4 * sin(anim_t * 5.0)
		var c2 := Vector2(x0 + CELL - 4, y0 + 4)
		S.dot(self, c2, 7.5, Color(0.95, 0.25, 0.2, a))
		_txt(c2 + Vector2(-5, 5), "!", 14, Color.WHITE, 10.0, HORIZONTAL_ALIGNMENT_CENTER)


## A new house under construction: foundation, walls rising behind scaffolding, a small crane and a worker's pickup.
func _draw_house_site(b, x0: float, y0: float) -> void:
	var p: float = clampf(1.0 - float(b.build_t) / float(b.build_dur), 0.0, 1.0)
	var r := Rect2(x0 + 1, y0 + 1, CELL - 2, CELL - 2)
	S.fill(self, r, Color(0.47, 0.36, 0.24))
	var fp: float = clampf(p / 0.25, 0.0, 1.0)
	S.fill(self, Rect2(r.position + Vector2(3, 3), (r.size - Vector2(6, 6)) * Vector2(fp, 1.0)), Color(0.66, 0.67, 0.7))
	if p > 0.2:
		var g: float = clampf((p - 0.2) / 0.8, 0.0, 1.0)
		var hgt: float = lerpf(0.2, 1.0, g)
		var sd: int = (b.x * 7 + b.y * 13) % 5 + 5 * int(Art.hash2(b.x, b.y, 301) * 8.0) + 40 * int(Art.hash2(b.x, b.y, 302) * 6.0)
		Pics.house(self, Vector2(x0, y0 + CELL), sd, str(sim.st.get("theme", "meadow")), hgt)
		if g < 0.9:
			var top: float = y0 + CELL - 3.0 - (CELL - 6.0) * hgt
			for k in 3:
				var sx: float = x0 + 3.0 + float(k) * (CELL - 8.0) / 2.0
				S.line(self, Vector2(sx, y0 + CELL - 3.0), Vector2(sx, top), Color(0.55, 0.45, 0.3, 0.9), 1.6)
			for k in 2:
				var sy: float = y0 + CELL - 7.0 - float(k) * (CELL - 10.0) / 1.5 * hgt
				S.line(self, Vector2(x0 + 3, sy), Vector2(x0 + CELL - 3, sy), Color(0.62, 0.5, 0.32, 0.9), 2.0)
	var fc := Color(1.0, 0.55, 0.1, 0.95)
	S.dashes(self, Vector2(x0 - 1, y0 - 1), Vector2(x0 + CELL, y0 - 1), fc, 1.6, 6.0)
	S.dashes(self, Vector2(x0 - 1, y0 + CELL), Vector2(x0 + CELL, y0 + CELL), fc, 1.6, 6.0)
	S.dashes(self, Vector2(x0 - 1, y0 - 1), Vector2(x0 - 1, y0 + CELL), fc, 1.6, 6.0)
	S.dashes(self, Vector2(x0 + CELL, y0 - 1), Vector2(x0 + CELL, y0 + CELL), fc, 1.6, 6.0)
	CArt.cone(self, Vector2(x0 - 3, y0 + CELL + 2))
	CArt.cone(self, Vector2(x0 + CELL + 2, y0 - 3))
	# little crane arm swinging over the plot
	var base := Vector2(x0 + CELL - 4.0, y0 + 4.0)
	var jib: float = PI * 0.75 + sin(anim_t * 0.8 + float(b.x)) * 0.5
	var tip: Vector2 = base + Vector2.from_angle(jib) * 26.0
	S.line(self, base, tip, Color(0.3, 0.24, 0.06), 3.0)
	S.line(self, base, tip, Color(0.98, 0.78, 0.1), 1.8)
	S.dot(self, base, 2.4, Color(0.2, 0.2, 0.24))
	S.line(self, tip, tip + Vector2(0, 5), Color(0.1, 0.1, 0.12), 1.0)
	# progress bar
	var bar := Rect2(x0 + 2, y0 - 9.0, CELL - 4, 5.0)
	S.fill(self, bar, Color(0, 0, 0, 0.55))
	S.fill(self, Rect2(bar.position + Vector2(1, 1), Vector2((bar.size.x - 2.0) * p, bar.size.y - 2.0)), Color(0.4, 0.9, 0.5))
	S.fill(self, bar, Color(1, 1, 1, 0.8), false, 1.0)
	if _fx_on and fmod(anim_t * 3.0 + float(b.x), 1.0) < 0.35:        # dust puffs
		S.dot(self, Vector2(x0 + 8.0 + fmod(anim_t * 20.0, 20.0), y0 + CELL - 6.0), 2.6, Color(0.78, 0.7, 0.6, 0.45))


func _draw_landmark(b) -> void:
	var x0: float = b.x * CELL
	var y0: float = b.y * CELL
	var w: float = b.w * CELL
	var pulse: float = 0.5 + 0.5 * sin(anim_t * 4.0)
	if b.flash > 0.0:
		b.flash = maxf(0.0, b.flash - get_process_delta_time())
		S.ring(self, Vector2(x0 + w * 0.5, y0 + w * 0.5), 30.0 + (1.0 - b.flash) * 40.0, 3.0, Color(1.0, 0.9, 0.4, b.flash))
	var vrule := ""
	if b.lm == "venue":
		vrule = str(Venues.def(b.vid)["rule"])
		_venue_plate(b, x0 + w * 0.5, y0 + w + 4.0)
	if vrule == "served" and not b.unlocked:
		S.fill(self, Rect2(x0 + 2, y0 + 2, w - 4, w - 4), Color(0.1, 0.12, 0.18, 0.5))
		_lm_badge(Vector2(x0 + w * 0.5, y0 - 12), "", Color(0.45, 0.8, 1.0), "car", true, Tr.t("lm.served", [maxi(0, b.need - sim.served)]))
		S.icon(self, "lock", Vector2(x0 + w * 0.5, y0 + w * 0.55), 12.0)
		return
	if not b.unlocked and (b.lm == "clinic" or vrule == "garage"):
		# locked: dim the building, show the padlock, the requirement badge and the allowed zone for the garage
		S.fill(self, Rect2(x0 + 2, y0 + 2, w - 4, w - 4), Color(0.1, 0.12, 0.18, 0.5))
		var zr := Rect2((b.x - sim.LM_RANGE) * CELL, (b.y - sim.LM_RANGE) * CELL, (sim.LM_RANGE * 2 + 2) * CELL, (sim.LM_RANGE * 2 + 2) * CELL).intersection(Rect2(0, 0, MAP_W, MAP_H))
		var zc := Color(1.0, 0.85, 0.3, 0.35 + 0.3 * pulse)
		var dash := 14.0
		var tcol: Color = D.TYPES[b.need]["color"]
		S.fill(self, zr, Color(tcol.r, tcol.g, tcol.b, 0.07))
		for k in int(zr.size.x / dash) + 1:
			if k % 2 == 0:
				var px: float = zr.position.x + k * dash
				var ww: float = minf(dash, zr.end.x - px)
				if ww > 0.0:
					S.line(self, Vector2(px, zr.position.y), Vector2(px + ww, zr.position.y), zc, 2.0)
					S.line(self, Vector2(px, zr.end.y), Vector2(px + ww, zr.end.y), zc, 2.0)
		for k in int(zr.size.y / dash) + 1:
			if k % 2 == 0:
				var py: float = zr.position.y + k * dash
				var hh: float = minf(dash, zr.end.y - py)
				if hh > 0.0:
					S.line(self, Vector2(zr.position.x, py), Vector2(zr.position.x, py + hh), zc, 2.0)
					S.line(self, Vector2(zr.end.x, py), Vector2(zr.end.x, py + hh), zc, 2.0)
		_lm_badge(Vector2(x0 + w * 0.5, y0 - 12), "lm.needs", tcol, "t%d" % b.need, true)
		S.icon(self, "lock", Vector2(x0 + w * 0.5, y0 + w * 0.55), 12.0)
		return
	if (b.lm == "depot" or vrule == "avenue") and not _joined(b):
		_lm_badge(Vector2(x0 + w * 0.5, y0 - 12), "lm.avenue", Color(1.0, 0.72, 0.2), "avenue", true)
	elif vrule == "road" and not _joined(b):
		_lm_badge(Vector2(x0 + w * 0.5, y0 - 12), "lm.road", Color(0.5, 0.85, 0.6), "road", true)
	_draw_pending(b, x0 + w * 0.5, y0 - 10 - (22 if not _joined(b) else 0))


## Name plate under a featured venue.
func _venue_plate(b, cx: float, y: float) -> void:
	var nm: String = Venues.name_of(b.vid, Tr.is_ar())
	var tw: float = _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var r := Rect2(cx - tw * 0.5 - 7.0, y - 2.0, tw + 14.0, 19.0)
	S.rr(self, Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.3), 7)
	S.rr(self, r, Color(0.09, 0.11, 0.17, 0.9), 7)
	_txt(Vector2(r.position.x + 7.0, r.position.y + 14.0), nm, 14, Color(1, 0.93, 0.7), tw + 4.0)


## A small signboard floating over a landmark that states its road requirement.
func _lm_badge(c: Vector2, key: String, col: Color, icon: String, show_icon: bool, text_override: String = "") -> void:
	var txt: String = text_override if text_override != "" else Tr.t(key)
	var tw: float = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var wd: float = 42.0 + tw
	var r := Rect2(c.x - wd * 0.5, c.y - 11, wd, 22)
	var bob: float = sin(anim_t * 3.0) * 1.5
	r.position.y += bob
	S.rr(self, Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.35), 8)
	S.rr(self, r, Color(0.09, 0.11, 0.17, 0.95), 8)
	S.rr(self, r.grow(-1.5), Color(0.14, 0.17, 0.25, 1.0), 7)
	S.dot(self, Vector2(r.position.x + 13, c.y + bob), 8.5, col)
	if show_icon:
		S.icon(self, icon, Vector2(r.position.x + 13, c.y + bob), 5.0)
	_txt(Vector2(r.position.x + 26, c.y + 5 + bob), txt, 15, Color(1, 0.95, 0.8), tw + 4.0)


func _draw_garage(b) -> void:
	var x0: float = b.x * CELL
	var y0: float = b.y * CELL
	var w: float = b.w * CELL
	var tcol: Color = D.TYPES[b.type]["color"]
	for i in b.active.size():
		var bx: float = x0 + 8 + i * 16.5
		var a: Dictionary = b.active[i]
		var frac: float = clampf(a["t"] / a["tot"], 0.0, 1.0)
		var hh: float = maxf(26.0 * frac, 2.0)
		S.box(self, Rect2(bx + 1, y0 + 65 - hh, 12, hh), tcol.lightened(0.1))
		S.car(self, Vector2(bx + 7, y0 + 52), PI / 2.0, false, anim_t, false, b.type)
		_bay_fx(b.type, Vector2(bx + 7, y0 + 52), tcol, float(i))
	Town.bunting(self, x0, y0 + 37.0, w, Save.paint("garage"), anim_t)
	for k in b.parked.size():
		S.dot(self, Vector2(x0 + w - 12 - k * 9, y0 + 36), 3.2, Color(1, 1, 1, 0.9))
	if film:
		return
	var load: int = b.used() + b.incoming
	if load >= b.cap():
		var a2 := 0.55 + 0.4 * sin(anim_t * 6.0)
		S.fill(self, Rect2(x0 + 1, y0 + 1, w - 4, w - 4), Color(1.0, 0.3, 0.25, a2), false, 3.0)
	if b.flash > 0.0:
		S.fill(self, Rect2(x0 + 1, y0 + 1, w - 4, w - 4), Color(1, 1, 1, b.flash * 0.8), false, 3.0)


## Work in progress inside a bay: a mechanic plus sparks / bubbles / lightning depending on the service.
func _bay_fx(type: int, c: Vector2, tcol: Color, seed_f: float) -> void:
	var ph: float = anim_t * 6.0 + seed_f * 1.7
	# mechanic standing at the side of the car, swinging an arm
	var m := c + Vector2(13.5, 6.0)
	draw_set_transform(m + Vector2(1.5, 1.0), 0.0, Vector2(1.3, 0.5))
	S.dot(self, Vector2.ZERO, 2.6, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	S.fill(self, Rect2(m + Vector2(-1.8, -4.4), Vector2(3.6, 5.0)), tcol.darkened(0.25))
	S.fill(self, Rect2(m + Vector2(-1.8, -0.6), Vector2(3.6, 1.4)), Color(0.2, 0.22, 0.3))
	S.dot(self, m + Vector2(0, -6.2), 1.8, Color(0.92, 0.75, 0.6))
	S.fill(self, Rect2(m + Vector2(-2.0, -8.4), Vector2(4.0, 1.7)), Color(1.0, 0.85, 0.2))       # hard hat
	var arm := Vector2(-4.0, -2.0 + sin(ph) * 2.0)
	S.line(self, m + Vector2(-1.5, -3.0), m + Vector2(-1.5, -3.0) + arm, Color(0.92, 0.75, 0.6), 1.1)
	match type:
		D.T_REPAIR, D.T_BODY:
			for k in 4:
				var a: float = hash(int(ph * 2.0) * 4 + k + int(seed_f)) % 628 / 100.0
				var sp: float = fposmod(ph * 0.9 + float(k) * 0.25, 1.0)
				var o := c + Vector2(-8.0, -4.0)
				S.line(self, o + Vector2(cos(a), sin(a) - 0.5) * sp * 7.0, o + Vector2(cos(a), sin(a) - 0.5) * (sp * 7.0 + 2.0), Color(1.0, 0.85, 0.3, 1.0 - sp), 1.1)
			S.glow(self, c + Vector2(-8.0, -4.0), 9.0, Color(1.0, 0.9, 0.5, 0.35 + 0.25 * sin(ph * 3.0)))
		D.T_WASH:
			for k in 6:
				var sp2: float = fposmod(anim_t * 0.7 + float(k) * 0.17 + seed_f, 1.0)
				S.dot(self, c + Vector2(-6.0 + float(k % 3) * 6.0 + sin(sp2 * 9.0 + float(k)) * 1.5, 7.0 - sp2 * 18.0), 1.2 + float(k % 2), Color(0.85, 0.95, 1.0, 0.8 * (1.0 - sp2)))
		D.T_CHARGE:
			var o2 := c + Vector2(-11.0, -2.0)
			draw_polyline(PackedVector2Array([o2, o2 + Vector2(-3, 3), o2 + Vector2(-2, 6), o2 + Vector2(-5, 9)]), Color(0.1, 0.1, 0.12), 1.3)
			var arcs: float = 0.5 + 0.5 * sin(ph * 4.0)
			draw_polyline(PackedVector2Array([c + Vector2(-5, -6), c + Vector2(-1, -2), c + Vector2(-4, 1), c + Vector2(1, 6)]), Color(0.5, 1.0, 0.8, 0.4 + 0.5 * arcs), 1.2)
			S.glow(self, c, 16.0, Color(0.3, 1.0, 0.7, 0.2 + 0.2 * arcs))
		D.T_FUEL:
			for k in 2:
				var sp3: float = fposmod(anim_t * 1.1 + float(k) * 0.5, 1.0)
				S.dot(self, c + Vector2(-10.0, -3.0 + sp3 * 12.0), 1.1, Color(1.0, 0.7, 0.2, 1.0 - sp3))


## Is this car on a road that passes under a bridge right here? Those are drawn by the LowCars node, below the deck.
func under_bridge(c) -> bool:
	if _over.is_empty() or c.crash_until >= 0.0:
		return false
	var fwd := Vector2.from_angle(c.angle)
	var axis := 0 if absf(fwd.x) > absf(fwd.y) else 1
	for q in [0.0, 15.0, -15.0]:
		var p: Vector2 = c.pos + fwd * float(q)
		var k: int = int(p.y / CELL) * COLS + int(p.x / CELL)
		if _over.has(k) and int(_over[k]) != axis:
			return true
	return false


## Cars on the lower road of an overpass.
class LowCars extends Node2D:
	var view

	func _process(_d: float) -> void:
		visible = not view._over.is_empty()
		if visible:
			queue_redraw()

	func _draw() -> void:
		for c in view.sim.cars:
			if view.under_bridge(c):
				if c.goal != null:
					Town.private_car(self, c.pos, c.angle, c.type)
				else:
					S.car(self, c.pos, c.angle, c.em, view.anim_t, false, c.type)


## The ambulance, and the patient it drives to.
func _draw_ambulance() -> void:
	var a = sim.amb
	if not a.on:
		return
	Town.ambulance(self, a.pos, a.angle, anim_t, a.state != "care" and not a.late)
	if a.state == "go" and a.house != null:
		var h = a.house
		var at := Vector2(h.x * CELL + CELL * 0.5, h.y * CELL - (16.0 if h.pending.is_empty() else 42.0))
		var top: Vector2 = Town.patient(self, at, a.left / a.most, anim_t)
		_txt(top + Vector2(-20, 0), str(ceili(a.left)), 15, Color.WHITE if a.left > 8.0 else Color(1.0, 0.75, 0.7), 40.0, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_cars() -> void:
	var stripe: int = Save.paint("car")
	for c in sim.cars:
		if under_bridge(c):
			continue
		if c.goal != null:
			Town.private_car(self, c.pos, c.angle, c.type)
			continue
		var crashed: bool = c.crash_until >= 0.0
		if c.vip and not crashed:
			S.glow(self, c.pos, 22.0, Color(1.0, 0.85, 0.25, 0.4 + 0.15 * sin(anim_t * 6.0)))
		S.car(self, c.pos, c.angle, c.em, anim_t, crashed, c.type)
		if not crashed:
			Town.stripe(self, c.pos, c.angle, stripe)
		if _symbols and not crashed:
			S.icon(self, "t%d" % c.type, c.pos, 4.2)
		if c.vip and not crashed:
			S.icon(self, "vip", c.pos + Vector2(0, -19), 6.5)
		if c.then >= 0 and not crashed:
			var sc: Color = D.TYPES[c.then]["color"]
			S.dot(self, c.pos + Vector2(8, -9), 5.2, Color(1, 1, 1, 0.95))
			S.dot(self, c.pos + Vector2(8, -9), 3.8, sc)
		elif c.stage2 and not crashed:
			S.dot(self, c.pos + Vector2(8, -9), 5.2, Color(1.0, 0.85, 0.3, 0.95))
			_txt(c.pos + Vector2(4.5, -5.5), "2", 10, Color(0.2, 0.15, 0.0), 8.0, HORIZONTAL_ALIGNMENT_CENTER)
		if crashed:
			for k in 3:
				var ph := fmod(anim_t * 0.8 + k * 0.33, 1.0)
				S.dot(self, c.pos + Vector2(sin(ph * 6.0 + k) * 4.0, -8.0 - ph * 18.0), 4.0 + ph * 4.0, Color(0.25, 0.25, 0.28, 0.5 * (1.0 - ph)))
			if int(anim_t * 4.0) % 2 == 0:
				S.icon(self, "warn", c.pos + Vector2(0, -16), 7.0)
		else:
			var frac: float = clampf(c.p / c.pm, 0.0, 1.0)
			if frac < 0.6:
				var bw := 18.0
				S.rr(self, Rect2(c.pos.x - 9, c.pos.y - 15, bw, 4), Color(0, 0, 0, 0.6), 2)
				var rc := Color(1.0, 0.8, 0.2).lerp(Color(1.0, 0.2, 0.15), 1.0 - frac / 0.6)
				S.rr(self, Rect2(c.pos.x - 9, c.pos.y - 15, maxf(bw * (frac / 0.6), 2.0), 4), rc, 2)


func _draw_fx() -> void:
	for f in game.fx:
		var t: float = f["age"] / 0.7
		S.ring(self, f["pos"], 8.0 + t * 40.0, 4.0, Color(1.0, 0.6, 0.15, 1.0 - t))
		S.dot(self, f["pos"], 14.0 * (1.0 - t), Color(1.0, 0.95, 0.7, 0.8 * (1.0 - t)))


func _draw_popups() -> void:
	for p in game.popups:
		var t: float = p["age"] / 1.3
		var col: Color = p["color"]
		col.a = 1.0 - t * t
		var pos: Vector2 = p["pos"] + Vector2(-70, -18 - t * 26.0)
		var txt: String = Tr.t(p["text"])
		draw_set_transform(pos, 0.0, Vector2(1.0, 1.0) / SHARP)
		draw_string_outline(_font, Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_CENTER, 140.0 * SHARP, int(20 * SHARP), int(5 * SHARP), Color(0, 0, 0, col.a * 0.75))
		draw_string(_font, Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_CENTER, 140.0 * SHARP, int(20 * SHARP), col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fog() -> void:
	var fc := Color(0.85, 0.88, 0.93, 0.13)
	var fb := Color(0.9, 0.92, 0.96, 0.22)
	if game.night:
		fc = Color(0.42, 0.48, 0.65, 0.1)
		fb = Color(0.5, 0.56, 0.72, 0.16)
	S.fill(self, Rect2(0, 0, MAP_W, MAP_H), fc)
	for i in 9:
		var cx := fmod(float(i) * 233.0 + anim_t * (6.0 + float(i % 3) * 3.0), MAP_W + 400.0) - 200.0
		var cy := 70.0 + fmod(float(i) * 97.0, MAP_H - 100.0)
		S.glow(self, Vector2(cx, cy), 150.0 + float(i % 4) * 30.0, fb)


func _draw_rain() -> void:
	S.fill(self, Rect2(0, 0, MAP_W, MAP_H), Color(0.1, 0.15, 0.3, 0.10))
	for i in 140:
		var x := fmod(float(i) * 97.3 + anim_t * 50.0, MAP_W)
		var y := fmod(float(i) * 53.7 + anim_t * (520.0 + float(i % 5) * 60.0), MAP_H)
		S.line(self, Vector2(x, y), Vector2(x - 4, y + 13), Color(0.8, 0.9, 1.0, 0.35), 1.5)


func _draw_snow() -> void:
	S.fill(self, Rect2(0, 0, MAP_W, MAP_H), Color(0.85, 0.92, 1.0, 0.07))
	for i in 110:
		var sway := sin(anim_t * 1.3 + float(i)) * 14.0
		var x := fmod(float(i) * 83.7 + sway + anim_t * 9.0, MAP_W)
		var y := fmod(float(i) * 47.3 + anim_t * (60.0 + float(i % 4) * 22.0), MAP_H)
		S.dot(self, Vector2(x, y), 1.6 + float(i % 3) * 0.7, Color(1, 1, 1, 0.8))


func _draw_sand() -> void:
	S.fill(self, Rect2(0, 0, MAP_W, MAP_H), Color(0.9, 0.65, 0.3, 0.14))
	for i in 60:
		var x := fmod(float(i) * 131.0 + anim_t * (180.0 + float(i % 5) * 40.0), MAP_W + 200.0) - 100.0
		var y := fmod(float(i) * 61.7, MAP_H)
		S.line(self, Vector2(x, y), Vector2(x - 26.0, y + 3.0), Color(0.95, 0.8, 0.5, 0.32), 1.6)


## Small sign with a coloured background, centred on `c`.
func _tag(c: Vector2, text: String, bg: Color, big: int = 15, icon: String = "", fg: Color = Color.WHITE) -> void:
	var size: float = float(big) * clampf(1.5 / game.zoom, 0.6, 1.1)      # about the same size on the screen at every zoom
	var tw: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * SHARP)).x / SHARP
	var iw: float = size + 5.0 if icon != "" else 0.0
	var h: float = size + 8.0
	var r := Rect2(c.x - (tw + iw) * 0.5 - 8.0, c.y - h * 0.5, tw + iw + 16.0, h)
	S.rr(self, Rect2(r.position + Vector2(1.0, 2.0), r.size), Color(0, 0, 0, 0.35), h * 0.5)
	S.rr(self, r, Color(1, 1, 1, 0.95), h * 0.5)
	S.rr(self, r.grow(-1.4), bg, h * 0.5 - 1.4)
	var x: float = r.position.x + 8.0
	if icon != "":
		S.icon(self, icon, Vector2(x + size * 0.5, c.y), size * 0.5)
		x += iw
	_txt(Vector2(x, c.y + size * 0.36), text, size, fg, tw + 6.0)


## Garages that will be demolished as soon as the last car has left: hazard frame and a sign.
func _draw_closing() -> void:
	for e in game.build.closing:
		var r := Rect2(int(e["x"]) * CELL, int(e["y"]) * CELL, CELL * 2, CELL * 2).grow(-1.0)
		S.rr(self, r, Color(1.0, 0.3, 0.15, 0.16 + 0.06 * sin(anim_t * 4.0)), 8)
		var col := Color(1.0, 0.45, 0.15)
		for q in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
			S.dashes(self, q[0], q[1], col, 3.0, 7.0)
		_tag(Vector2(r.get_center().x, r.position.y - 8.0), Tr.t("map.closing"), Color(0.8, 0.25, 0.1), 13, "erase")


## The price of the next bay / turbo level on every garage while that tool is in the hand ("max" when there is none left).
func _draw_upgrade_tags(t: String) -> void:
	var spots: Array = []
	for g in sim.garages:
		if not game.build.is_closing(g.x, g.y):
			spots.append([g.x, g.y, g.bays if t == "bay" else g.turbo])
	for st in game.build.sites:
		if not bool(st.get("demo", false)):
			spots.append([int(st["x"]), int(st["y"]), int(st["bays"]) if t == "bay" else int(st["turbo"])])
	for q in spots:
		var r := Rect2(q[0] * CELL, q[1] * CELL, CELL * 2, CELL * 2)
		var cost: int = game.build.upgrade_cost(t, q[0], q[1])
		var picked: bool = game.pending_tool == t and r.has_point((Vector2(game.pending_cell) + Vector2(0.5, 0.5)) * CELL)
		var steps: int = (D.BAY_COST if t == "bay" else D.TURBO_COST).size()
		var total: int = steps + (1 if t == "bay" else 0)
		if picked and cost >= 0:
			S.rr(self, r, Color(0.3, 0.9, 0.5, 0.3), 8)
		S.fill(self, r.grow(-1.0), Color(1, 1, 1, 0.95 if picked else 0.45), false, 3.0 if picked else 2.0)
		var c := Vector2(r.get_center().x, r.position.y - 9.0)
		if cost < 0:
			_tag(c, Tr.t("map.max"), Color(0.35, 0.38, 0.45), 14)
		else:
			var txt: String = Tr.t("tool.free") if cost == 0 else "$%d" % cost
			_tag(c, "%s  %d/%d" % [txt, int(q[2]) + 1, total], Color(0.12, 0.5, 0.28) if sim.money >= cost else Color(0.72, 0.2, 0.16), 15, "bay" if t == "bay" else "turbo")


## Buildings that the drawn plan would connect to the road network get a green tick.
func _draw_joins() -> void:
	var key := "%d/%d" % [game.build.plan_ver, sim.net_ver]
	if key != _joins_key:
		_joins_key = key
		_joins = game.planner.joins()
	for b in _joins:
		var r := Rect2(b.x * CELL, b.y * CELL, b.w * CELL, b.h * CELL)
		S.fill(self, r.grow(1.0 + sin(anim_t * 5.0)), Color(0.35, 1.0, 0.5, 0.95), false, 2.6)
		var c := Vector2(r.end.x - 3.0, r.position.y + 3.0)
		S.dot(self, c, 9.0, Color(1, 1, 1))
		S.dot(self, c, 7.6, Color(0.15, 0.7, 0.32))
		S.icon(self, "check", c, 5.2)


## A garage in the hand (or marked): the building, whether the spot is fine, its price and where it touches a road.
func _draw_garage_plan(type: int, tl: Vector2i, held: bool) -> void:
	var fits: bool = game.garage_fits(tl)
	var cost: int = game.garage_cost(type, tl)
	var rich: bool = sim.money >= cost
	var col := Color(0.3, 0.95, 0.5) if fits and rich else (Color(1.0, 0.7, 0.2) if fits else Color(1.0, 0.3, 0.25))
	var r := Rect2(tl.x * CELL, tl.y * CELL, CELL * 2, CELL * 2)
	Pics.garage(self, Vector2(r.position.x, r.end.y), type, 1.0, Color(1, 1, 1, 0.85 if fits else 0.55))
	S.rr(self, r, Color(col.r, col.g, col.b, 0.16 if fits else 0.4), 8)
	S.fill(self, r.grow(1.0), Color(col.r, col.g, col.b, 0.75 + 0.25 * sin(anim_t * 5.0)), false, 3.0)
	if not fits:
		_tag(Vector2(r.get_center().x, r.position.y - 10.0), Tr.t("map.nospace"), Color(0.75, 0.2, 0.16), 14)
		return
	var joined := false
	for q in Planner.around(tl.x, tl.y, 2, 2):
		if not sim.inb(q.x, q.y):
			continue
		var i: int = sim.idx(q.x, q.y)
		if (sim.road[i] > 0 and sim.ctrl[i] != 3) or (game.build.plan_has(q.x, q.y) and not game.build.plan_is_demo(q.x, q.y)) or game.build.reserved.has(i):
			joined = true
			var qc := (Vector2(q) + Vector2(0.5, 0.5)) * CELL
			var e := Vector2(clampf(qc.x, r.position.x, r.end.x), clampf(qc.y, r.position.y, r.end.y))
			S.dot(self, e, 6.5, Color(1, 1, 1))
			S.dot(self, e, 5.0, Color(0.15, 0.7, 0.32))
	_tag(Vector2(r.get_center().x, r.position.y - 10.0), Tr.t("tool.free") if cost == 0 else "$%d" % cost, Color(0.12, 0.5, 0.28) if rich else Color(0.72, 0.2, 0.16), 16)
	if not joined and held:
		_tag(Vector2(r.get_center().x, r.end.y + 11.0), Tr.t("map.noroad"), Color(0.62, 0.42, 0.08), 13, "road")


func _draw_place_preview() -> void:
	var t: String = game.pending_tool
	var c: Vector2i = game.pending_cell
	var pulse := 0.75 + 0.25 * sin(anim_t * 5.0)
	if t == "cancel":
		var wi: Dictionary = game.build.work_at(c.x, c.y)
		if not wi.is_empty():
			var cr := Rect2(int(wi["x"]) * CELL, int(wi["y"]) * CELL, int(wi["w"]) * CELL, int(wi["w"]) * CELL)
			S.rr(self, cr, Color(1.0, 0.55, 0.15, 0.4), 6)
			S.fill(self, cr.grow(-1.0), Color(1, 1, 1, 0.9 * pulse), false, 3.0)
			var cc := cr.get_center()
			var xr: float = CELL * 0.3
			S.line(self, cc + Vector2(-xr, -xr), cc + Vector2(xr, xr), Color(1, 1, 1, 0.95), 4.0)
			S.line(self, cc + Vector2(-xr, xr), cc + Vector2(xr, -xr), Color(1, 1, 1, 0.95), 4.0)
		return
	if t.begins_with("g"):
		_draw_garage_plan(int(t.substr(1)), c, true)
	elif t != "bay" and t != "turbo":              # signal, roundabout, camera, station or tram
		var ok: bool = game.pending_valid()
		var rich: bool = sim.money >= game.pending_cost()
		var hr := Rect2(c.x * CELL, c.y * CELL, CELL, CELL)
		S.rr(self, hr, Color(0.3, 0.9, 0.5, 0.45) if ok and rich else Color(1.0, 0.3, 0.3, 0.45), 6)
		S.fill(self, hr.grow(-1.0), Color(1, 1, 1, 0.9 * pulse), false, 3.0)
		S.icon(self, t, hr.get_center(), 11.0)
		if ok:
			_tag(Vector2(hr.get_center().x, hr.position.y - 11.0), Tr.t("tool.free") if game.pending_cost() == 0 else "$%d" % game.pending_cost(), Color(0.12, 0.5, 0.28) if rich else Color(0.72, 0.2, 0.16), 15)


## Where a signal or roundabout can go: every junction without one, while that tool is in the hand.
func _draw_junction_spots() -> void:
	var a: float = 0.55 + 0.25 * sin(anim_t * 4.0)
	for i in sim.NCELLS:
		if sim.road[i] > 0 and sim.ctrl[i] == 0 and sim.nbr_count(i) >= 3:
			var r := Rect2((i % COLS) * CELL, (i / COLS) * CELL, CELL, CELL)
			S.fill(self, r.grow(-2.0), Color(0.4, 1.0, 0.6, a), false, 2.4)


func _draw_ghost() -> void:
	if game.phase != "play":
		return
	if not game.build.plan.is_empty():
		_draw_joins()
	var t: String = game.drag_tool if game.dragging else game.tool
	if t == "bay" or t == "turbo":
		_draw_upgrade_tags(t)
	elif (t == "signal" or t == "round") and game.tool == t:
		_draw_junction_spots()
	elif t == "stop" or t == "tram":
		_draw_extra_spots(t, game.pending_cell if game.pending_tool != "" else game.hover)
	if game.pending_tool != "" and not game.dragging:
		_draw_place_preview()
		return
	if t == "" or t == "bay" or t == "turbo" or not sim.inb(game.hover.x, game.hover.y):
		return
	if t.begins_with("g"):
		_draw_garage_plan(int(t.substr(1)), game.ghost_top_left(), false)
		return
	var hr := Rect2(game.hover.x * CELL, game.hover.y * CELL, CELL, CELL)
	S.rr(self, hr, Color(1, 1, 1, 0.16), 6)
	S.fill(self, hr.grow(-1.0), Color(1, 1, 1, 0.85), false, 2.0)
	if game.planner.active and not game.build.plan.is_empty():       # length and price of the plan beside the pointer
		var total: int = game.build.plan_total()
		_tag(hr.position + Vector2(CELL * 0.5, -16.0), "%d  ·  $%d" % [game.build.plan.size(), total], Color(0.1, 0.36, 0.7) if total <= sim.money else Color(0.75, 0.2, 0.16), 16)
