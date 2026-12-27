extends Node2D
## Dynamic world layer, redrawn every frame: buildings, cars, signals, effects, weather and the build ghost.
## The static map underneath lives in terrain_layer.gd.

const D = preload("res://scripts/core/data.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const CArt = preload("res://scripts/game/construction_art.gd")
const Art = preload("res://scripts/game/art.gd")
const S = preload("res://scripts/game/sprites.gd")
const BridgeArt = preload("res://scripts/game/bridge_art.gd")
const Life = preload("res://scripts/game/life.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Venues = preload("res://scripts/core/venues.gd")
const Save = preload("res://scripts/systems/save.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL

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
var _over := {}                 # overpass cell -> direction of its deck (another road runs underneath)
var _fx_on := true
var life: Life


func setup(g) -> void:
	game = g
	sim = g.sim
	life = Life.new()
	life.setup(sim)
	_font = Tr.font()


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


func _txt(pos: Vector2, text: String, size: int, color: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font, pos, text, align as HorizontalAlignment, width, size, color)


func _draw() -> void:
	_fx_on = Save.get_setting("fx")
	_symbols = bool(Save.get_setting("symbols"))
	# (water waves are drawn by WaterLayer)
	_draw_roadworks()
	game.build.draw_ground(self, anim_t)
	_draw_signals()
	_draw_junction_warnings()
	_draw_buildings()
	if _fx_on:
		life.draw_ground_life(self, game.night, game.rain)
	_draw_cars()
	game.build.draw_vehicles(self, anim_t)
	game.build.draw_sites(self, anim_t, _font)
	game.build.draw_fixtures(self, anim_t)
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
	_draw_pending(b, x0 + CELL * 0.5, y0 - 9)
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
		draw_set_transform(Vector2(x0, y0 + CELL), 0.0, Vector2(1.0, hgt))
		Art.house(self, 0.0, -CELL, CELL, sd, false, str(sim.st.get("theme", "meadow")))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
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
	for k in b.parked.size():
		S.dot(self, Vector2(x0 + w - 12 - k * 9, y0 + 36), 3.2, Color(1, 1, 1, 0.9))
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
				S.car(self, c.pos, c.angle, c.em, view.anim_t, false, c.type)


func _draw_cars() -> void:
	for c in sim.cars:
		if under_bridge(c):
			continue
		var crashed: bool = c.crash_until >= 0.0
		if c.vip and not crashed:
			S.glow(self, c.pos, 22.0, Color(1.0, 0.85, 0.25, 0.4 + 0.15 * sin(anim_t * 6.0)))
		S.car(self, c.pos, c.angle, c.em, anim_t, crashed, c.type)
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
		draw_string_outline(_font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 22, 6, Color(0, 0, 0, col.a * 0.8))
		draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 22, col)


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


func _draw_place_preview() -> void:
	var t: String = game.pending_tool
	var c: Vector2i = game.pending_cell
	var ok: bool = game.pending_valid() and sim.money >= game.pending_cost()
	var col := Color(0.3, 0.9, 0.5, 0.45) if ok else Color(1.0, 0.3, 0.3, 0.45)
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
	if t == "bridge":
		for bc in game.pending_cells:
			var br := Rect2(bc.x * CELL, bc.y * CELL, CELL, CELL)
			var bcol := Color(0.3, 0.9, 0.5, 0.45) if sim.bridge_problem(bc.x, bc.y) == "" else Color(1.0, 0.3, 0.3, 0.45)
			S.rr(self, br, bcol, 4)
			S.fill(self, br.grow(-1.0), Color(1, 1, 1, 0.9 * pulse), false, 3.0)
		return
	if t.begins_with("g"):
		var type := int(t.substr(1))
		Art.garage(self, c.x * CELL, c.y * CELL, CELL * 2, D.TYPES[type]["color"], type, _font)
		S.rr(self, Rect2(c.x * CELL, c.y * CELL, CELL * 2, CELL * 2), col, 8)
		S.fill(self, Rect2(c.x * CELL, c.y * CELL, CELL * 2, CELL * 2), Color(1, 1, 1, 0.9 * pulse), false, 3.0)
	elif t == "bay" or t == "turbo":
		var g = sim.garage_at_cell(c.x, c.y)
		if g != null:
			S.rr(self, Rect2(g.x * CELL, g.y * CELL, CELL * 2, CELL * 2), col, 8)
			S.fill(self, Rect2(g.x * CELL, g.y * CELL, CELL * 2, CELL * 2), Color(1, 1, 1, 0.9 * pulse), false, 3.0)
		else:
			S.fill(self, Rect2(c.x * CELL, c.y * CELL, CELL, CELL).grow(-1.0), Color(1, 0.3, 0.3, 0.9), false, 3.0)
	else:
		var hr := Rect2(c.x * CELL, c.y * CELL, CELL, CELL)
		S.rr(self, hr, col, 6)
		S.fill(self, hr.grow(-1.0), Color(1, 1, 1, 0.9 * pulse), false, 3.0)


func _draw_ghost() -> void:
	if game.phase == "play" and game.pending_tool != "" and (not game.dragging or game.pending_tool == "bridge"):
		_draw_place_preview()
		if not game.dragging:
			return
	if game.phase != "play" or not sim.inb(game.hover.x, game.hover.y):
		return
	var t: String = game.drag_tool if game.dragging else game.tool
	if t == "":
		return
	if t.begins_with("g"):
		var tl: Vector2i = game.ghost_top_left()
		var type := int(t.substr(1))
		var ok: bool = sim.can_place_garage(tl.x, tl.y) and sim.money >= game.garage_cost(type, tl)
		var col := Color(0.3, 0.9, 0.5, 0.45) if ok else Color(1.0, 0.3, 0.3, 0.45)
		Art.garage(self, tl.x * CELL, tl.y * CELL, CELL * 2, D.TYPES[type]["color"], type, _font)
		S.rr(self, Rect2(tl.x * CELL, tl.y * CELL, CELL * 2, CELL * 2), col, 8)
		S.fill(self, Rect2(tl.x * CELL, tl.y * CELL, CELL * 2, CELL * 2), Color(1, 1, 1, 0.8), false, 2.0)
	elif t == "bay" or t == "turbo":
		var g = sim.garage_at_cell(game.hover.x, game.hover.y)
		if g != null:
			S.fill(self, Rect2(g.x * CELL, g.y * CELL, CELL * 2, CELL * 2), Color(1, 1, 1, 0.9), false, 3.0)
	else:
		var hr := Rect2(game.hover.x * CELL, game.hover.y * CELL, CELL, CELL)
		S.rr(self, hr, Color(1, 1, 1, 0.16), 6)
		S.fill(self, hr.grow(-1.0), Color(1, 1, 1, 0.85), false, 2.0)

