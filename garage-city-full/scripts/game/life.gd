extends RefCounted
## Ambient life drawn on top of the map: chimney smoke, pedestrians and dogs, birds, butterflies / fireflies,
## drifting leaves, tumbleweeds and cloud shadows. Everything is cosmetic and deterministic per level.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const S = preload("res://scripts/game/sprites.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL

var sim
var theme := "meadow"
var rng := RandomNumberGenerator.new()
var t := 0.0
var walkers: Dictionary = {}       # segment key -> walker dict
var segs: Dictionary = {}          # segment key -> [p0, p1]
var birds: Array = []
var bird_timer := 6.0
var flies: Array = []              # butterflies (day) / fireflies (night)
var leaves: Array = []
var weed := {"x": -60.0, "y": 300.0, "on": false, "wait": 14.0}
var _ver := -1

const SKIN := [Color(0.95, 0.8, 0.65), Color(0.85, 0.65, 0.5), Color(0.65, 0.45, 0.32), Color(0.45, 0.3, 0.22)]
const SHIRT := [Color(0.85, 0.25, 0.25), Color(0.25, 0.5, 0.85), Color(0.95, 0.75, 0.2), Color(0.3, 0.65, 0.4), Color(0.7, 0.4, 0.8), Color(0.95, 0.95, 0.95)]


func setup(s) -> void:
	sim = s
	theme = str(s.st.get("theme", "meadow"))
	rng.seed = 1234 + int(s.st.get("id", 0)) * 31
	for k in 7:
		flies.append({"ax": rng.randf_range(80, MAP_W - 80), "ay": rng.randf_range(80, MAP_H - 80), "ph": rng.randf() * 10.0, "sp": rng.randf_range(0.6, 1.3), "col": [Color(1, 0.6, 0.2), Color(1, 0.9, 0.3), Color(0.95, 0.95, 1.0), Color(0.9, 0.45, 0.8)][k % 4]})
	for k in 16:
		leaves.append({"x": rng.randf() * MAP_W, "y": rng.randf() * MAP_H, "sp": rng.randf_range(14, 26), "ph": rng.randf() * 10.0, "col": Art.AUTUMN_LEAVES[k % 5], "rot": rng.randf() * TAU})


func update(delta: float, night: bool) -> void:
	t += delta
	if sim.net_ver != _ver:
		_ver = sim.net_ver
		_rebuild_segments()
	for k in walkers.keys():
		var w: Dictionary = walkers[k]
		w["u"] += w["dir"] * w["sp"] * delta / maxf(w["len"], 1.0)
		if w["u"] > 1.0:
			w["u"] = 1.0
			w["dir"] = -1.0
		elif w["u"] < 0.0:
			w["u"] = 0.0
			w["dir"] = 1.0
	# birds
	bird_timer -= delta
	if bird_timer <= 0.0 and not night and theme != "desert":
		bird_timer = rng.randf_range(22.0, 45.0)
		var from_left: bool = rng.randf() < 0.5
		var y0: float = rng.randf_range(80, MAP_H - 80)
		var n: int = rng.randi_range(3, 5)
		birds.append({"x": -40.0 if from_left else MAP_W + 40.0, "y": y0, "vx": (1.0 if from_left else -1.0) * rng.randf_range(60, 90), "vy": rng.randf_range(-14, 14), "n": n, "ph": rng.randf() * 6.0})
	for b in birds:
		b["x"] += b["vx"] * delta
		b["y"] += b["vy"] * delta
	birds = birds.filter(func(b): return b["x"] > -80.0 and b["x"] < MAP_W + 80.0)
	# tumbleweed
	if theme == "desert":
		if weed["on"]:
			weed["x"] += 55.0 * delta
			weed["y"] += sin(t * 2.0) * 10.0 * delta
			if weed["x"] > MAP_W + 40.0:
				weed["on"] = false
				weed["wait"] = rng.randf_range(10.0, 25.0)
		else:
			weed["wait"] -= delta
			if weed["wait"] <= 0.0:
				weed["on"] = true
				weed["x"] = -30.0
				weed["y"] = rng.randf_range(100, MAP_H - 100)
	for lf in leaves:
		lf["y"] += lf["sp"] * delta
		lf["x"] += 9.0 * delta
		if lf["y"] > MAP_H + 10.0:
			lf["y"] = -10.0
			lf["x"] = rng.randf() * MAP_W
		if lf["x"] > MAP_W + 10.0:
			lf["x"] = -10.0


func _rebuild_segments() -> void:
	segs.clear()
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.road[i] == 0 or sim.ctrl[i] != 0 or sim.terrain[i] != 0 or sim.rail[i] != 0:
				continue
			# horizontal sidewalk runs on the north / south edge, vertical runs on the east / west edge
			if x + 1 < COLS and sim.road[i + 1] != 0 and sim.ctrl[i + 1] == 0 and sim.terrain[i + 1] == 0:
				if y > 0 and sim.road[i - COLS] == 0 and sim.terrain[i - COLS] == 0 and sim.rail[i - COLS] == 0:
					segs["h%d_%d_n" % [x, y]] = [Vector2(x * CELL + 4, y * CELL + 1.8), Vector2((x + 1) * CELL - 4, y * CELL + 1.8)]
				if y + 1 < ROWS and sim.road[i + COLS] == 0 and sim.terrain[i + COLS] == 0 and sim.rail[i + COLS] == 0:
					segs["h%d_%d_s" % [x, y]] = [Vector2(x * CELL + 4, (y + 1) * CELL - 1.8), Vector2((x + 1) * CELL - 4, (y + 1) * CELL - 1.8)]
			if y + 1 < ROWS and sim.road[i + COLS] != 0 and sim.ctrl[i + COLS] == 0 and sim.terrain[i + COLS] == 0:
				if x + 1 < COLS and sim.road[i + 1] == 0 and sim.terrain[i + 1] == 0 and sim.rail[i + 1] == 0:
					segs["v%d_%d_e" % [x, y]] = [Vector2((x + 1) * CELL - 1.8, y * CELL + 4), Vector2((x + 1) * CELL - 1.8, (y + 1) * CELL - 4)]
				if x > 0 and sim.road[i - 1] == 0 and sim.terrain[i - 1] == 0 and sim.rail[i - 1] == 0:
					segs["v%d_%d_w" % [x, y]] = [Vector2(x * CELL + 1.8, y * CELL + 4), Vector2(x * CELL + 1.8, (y + 1) * CELL - 4)]
	# drop walkers whose pavement disappeared, add new ones up to a budget that grows with the network
	for k in walkers.keys():
		if not segs.has(k):
			walkers.erase(k)
	var want: int = clampi(segs.size() / 5, 0, 14)
	var keys: Array = segs.keys()
	var tries := 0
	while walkers.size() < want and tries < 40:
		tries += 1
		var k: String = keys[rng.randi() % keys.size()]
		if walkers.has(k):
			continue
		var p0: Vector2 = segs[k][0]
		var p1: Vector2 = segs[k][1]
		walkers[k] = {"u": rng.randf(), "dir": 1.0 if rng.randf() < 0.5 else -1.0, "sp": rng.randf_range(7.0, 12.0), "len": p0.distance_to(p1),
			"skin": rng.randi() % 4, "shirt": rng.randi() % 6, "dog": rng.randf() < 0.22, "ph": rng.randf() * 6.0}


# ------------------------------------------------------------------ drawing
func draw_ground_life(ci: CanvasItem, night: bool, rainy: bool) -> void:
	# chimney smoke
	for b in sim.buildings:
		if b.removed or b.kind != "house" or theme == "desert":
			continue
		var hh: float = Art.hash2(b.x, b.y, 500)
		if hh < 0.35 and theme == "meadow" and not night:
			continue
		var o := Vector2(b.x * CELL + 27.5, b.y * CELL - 3.0)
		for k in 4:
			var ph: float = fposmod(t * 0.32 + hh * 3.0 + float(k) * 0.25, 1.0)
			var wind: float = 9.0 + sin(t * 0.5) * 3.0
			var p := o + Vector2(ph * wind + sin(ph * 6.0 + hh * 9.0) * 1.5, -ph * 20.0)
			var a: float = (1.0 - ph) * 0.4
			var col := Color(0.88, 0.88, 0.9, a) if not night else Color(0.5, 0.55, 0.7, a * 0.8)
			S.dot(ci, p, 1.6 + ph * 4.2, col)
	# pedestrians
	for k in walkers.keys():
		if not segs.has(k):
			continue
		var w: Dictionary = walkers[k]
		var p0: Vector2 = segs[k][0]
		var p1: Vector2 = segs[k][1]
		var pos: Vector2 = p0.lerp(p1, w["u"])
		var horiz: bool = absf(p1.x - p0.x) > absf(p1.y - p0.y)
		_walker(ci, pos, w, horiz, night)
	# butterflies in the day, fireflies at night (green-ish themes only)
	if (theme == "meadow" or theme == "autumn" or theme == "oldtown") and not rainy:
		for f in flies:
			var ph2: float = t * f["sp"] + f["ph"]
			var p := Vector2(f["ax"] + sin(ph2 * 0.7) * 38.0 + sin(ph2 * 1.9) * 9.0, f["ay"] + cos(ph2 * 0.5) * 24.0 + sin(ph2 * 2.3) * 6.0)
			if night:
				var a2: float = 0.5 + 0.5 * sin(ph2 * 3.0)
				S.glow(ci, p, 11.0, Color(0.95, 1.0, 0.4, 0.5 * a2))
				S.dot(ci, p, 1.2, Color(1.0, 1.0, 0.6, 0.5 + 0.5 * a2))
			else:
				var flap: float = absf(sin(t * 14.0 + f["ph"]))
				var c: Color = f["col"]
				ci.draw_set_transform(p, 0.0, Vector2(0.3 + 0.7 * flap, 1.0))
				S.dot(ci, Vector2(-2.2, -0.6), 2.2, c)
				S.dot(ci, Vector2(2.2, -0.6), 2.2, c)
				S.dot(ci, Vector2(-1.6, 1.4), 1.5, c.darkened(0.15))
				S.dot(ci, Vector2(1.6, 1.4), 1.5, c.darkened(0.15))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				S.line(ci, p + Vector2(0, -2), p + Vector2(0, 2), Color(0.15, 0.1, 0.1), 1.0)
	if theme == "desert" and weed["on"]:
		Art.tumbleweed(ci, Vector2(weed["x"], weed["y"]), t * 6.0)


func _walker(ci: CanvasItem, pos: Vector2, w: Dictionary, horiz: bool, night: bool) -> void:
	var step: float = sin(t * 9.0 + w["ph"])
	var bob: float = absf(step) * 0.7
	var skin: Color = SKIN[w["skin"]]
	var shirt: Color = SHIRT[w["shirt"]]
	var dirx: float = w["dir"] if horiz else 0.0
	# shadow
	ci.draw_set_transform(pos + Vector2(1.6, 1.0), 0.0, Vector2(1.3, 0.5))
	S.dot(ci, Vector2.ZERO, 2.4, Color(0, 0, 0, 0.28))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# legs
	S.line(ci, pos + Vector2(-0.8, 0), pos + Vector2(-0.8 + step * 1.0, 2.0), Color(0.2, 0.22, 0.3), 1.2)
	S.line(ci, pos + Vector2(0.8, 0), pos + Vector2(0.8 - step * 1.0, 2.0), Color(0.2, 0.22, 0.3), 1.2)
	# body + head (the person is seen from the front/side in the tilted view)
	S.fill(ci, Rect2(pos + Vector2(-1.7, -4.6 - bob), Vector2(3.4, 4.8)), shirt)
	S.fill(ci, Rect2(pos + Vector2(-1.7 + (1.7 if dirx < 0 else 0.0), -4.6 - bob), Vector2(1.7, 4.8)), shirt.darkened(0.2))
	S.dot(ci, pos + Vector2(0, -6.4 - bob), 1.7, skin)
	ci.draw_arc(pos + Vector2(0, -6.7 - bob), 1.8, PI, TAU, 6, Color(0.2, 0.14, 0.1) if w["shirt"] % 2 == 0 else Color(0.8, 0.6, 0.2), 1.3)
	if w["dog"]:
		var dp: Vector2 = pos + Vector2(-w["dir"] * 5.0 if horiz else 0.0, 1.5 if horiz else -w["dir"] * 5.0)
		ci.draw_set_transform(dp + Vector2(0.8, 1.2), 0.0, Vector2(1.3, 0.5))
		S.dot(ci, Vector2.ZERO, 1.8, Color(0, 0, 0, 0.25))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		S.fill(ci, Rect2(dp + Vector2(-2.2, -2.6), Vector2(4.4, 2.2)), Color(0.55, 0.38, 0.22))
		S.dot(ci, dp + Vector2(2.4 * (1.0 if w["dir"] > 0 else -1.0) * (1.0 if horiz else 0.0), -2.6), 1.3, Color(0.5, 0.34, 0.2))
		S.line(ci, dp + Vector2(-2.0, 0), dp + Vector2(-2.0 + step * 0.8, 1.2), Color(0.4, 0.28, 0.16), 0.9)
		S.line(ci, dp + Vector2(1.8, 0), dp + Vector2(1.8 - step * 0.8, 1.2), Color(0.4, 0.28, 0.16), 0.9)
		S.line(ci, pos + Vector2(0, -2.6 - bob), dp + Vector2(0, -2.0), Color(0.8, 0.2, 0.2), 0.6)


func draw_sky_life(ci: CanvasItem, night: bool, rainy: bool) -> void:
	# drifting leaves
	if theme == "autumn":
		for lf in leaves:
			var sway: float = sin(t * 1.6 + lf["ph"]) * 9.0
			ci.draw_set_transform(Vector2(lf["x"] + sway, lf["y"]), lf["rot"] + t * 2.0 + lf["ph"], Vector2(1.0, 0.55))
			S.dot(ci, Vector2.ZERO, 3.0, lf["col"])
			S.line(ci, Vector2(-3, 0), Vector2(3, 0), lf["col"].darkened(0.35), 0.7)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif theme == "meadow" or theme == "oldtown":
		for k in 5:
			var lf: Dictionary = leaves[k]
			var sway2: float = sin(t * 1.4 + lf["ph"]) * 10.0
			ci.draw_set_transform(Vector2(lf["x"] + sway2, lf["y"]), lf["rot"] + t * 2.0, Vector2(1.0, 0.55))
			S.dot(ci, Vector2.ZERO, 2.4, Color(0.4, 0.62, 0.25, 0.9))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# birds with their shadows on the ground
	for b in birds:
		for k in b["n"]:
			var off := Vector2(-float(k) * 14.0 * signf(b["vx"]), float(k % 2) * 9.0 - float(k) * 3.0)
			var p := Vector2(b["x"], b["y"]) + off
			var flap: float = sin(t * 11.0 + b["ph"] + float(k)) * 3.2
			ci.draw_polyline(PackedVector2Array([p + Vector2(-5, -flap + 18.0), p + Vector2(0, 19.0), p + Vector2(5, -flap + 18.0)]), Color(0, 0, 0, 0.14), 1.6)
			ci.draw_polyline(PackedVector2Array([p + Vector2(-5, -flap), p, p + Vector2(5, -flap)]), Color(0.1, 0.1, 0.12, 0.95), 1.6)
	# slow cloud shadows crossing the land (daytime only)
	if not night and not rainy:
		for k in 3:
			var cx: float = fposmod(t * (7.0 + float(k) * 2.0) + float(k) * 420.0, MAP_W + 600.0) - 300.0
			var cy: float = 120.0 + float(k) * 190.0 + sin(t * 0.07 + float(k)) * 30.0
			ci.draw_set_transform(Vector2(cx, cy), 0.0, Vector2(1.9, 1.0))
			S.glow(ci, Vector2.ZERO, 130.0, Color(0.0, 0.05, 0.12, 0.085))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
