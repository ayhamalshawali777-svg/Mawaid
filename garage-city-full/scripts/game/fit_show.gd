extends RefCounted
## The small jobs with a crew of their own: putting up and taking down speed cameras and stations, delivering a tram and
## taking one away. The vehicles drive in from the edge of the map, do the work step by step and drive off again.
## Construction keeps the list and the money; this file knows how it looks. Everything here is drawn every frame.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const CArt = preload("res://scripts/game/construction_art.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const S = preload("res://scripts/game/sprites.gd")
const CELL := D.CELL

const SPEED := 190.0               # px a second on the way
const RADAR := 4
const STOP := 5
const TRAM := 6
const RADAR_OFF := 14
const STOP_OFF := 15
const TRAM_OFF := 16
const BED := [8.5, -17.0, -43.0]      # where the three sections lie on the lorry
const WORK := {4: 3.0, 5: 4.6, 6: 6.0, 14: 3.4, 15: 5.6, 16: 6.0}      # seconds of work once the crew is there
## the vehicles of a job and how far before the site each of them parks
const CREW := {4: [["pickup", 24.0]], 5: [["crane", 36.0], ["flat_steel", 90.0]], 6: [["crane", 66.0], ["loader", 150.0]],
	14: [["pickup", 24.0]], 15: [["crane", 36.0], ["flat", 90.0]], 16: [["crane", 66.0], ["loader", 150.0]]}


## Gives a job its way in. `route` = cells from the edge of the map to the site.
static func prepare(f: Dictionary, entry: Vector2, route: Array) -> void:
	var pts: Array = [entry]
	var cum: Array = [0.0]
	for c in route:
		var p := (Vector2(c) + Vector2(0.5, 0.5)) * CELL
		var step: float = p.distance_to(pts[pts.size() - 1])
		if step < 1.0:
			continue
		cum.append(float(cum[cum.size() - 1]) + step)
		pts.append(p)
	f["pts"] = pts
	f["cum"] = cum
	f["len"] = cum[cum.size() - 1]
	f["in"] = (float(f["len"]) + 30.0) / SPEED
	f["dur"] = float(f["in"]) + float(WORK[int(f["c"])])


## How far the work itself is (0..1); below 0 the crew is still on its way.
static func progress(f: Dictionary) -> float:
	if float(f["t"]) < float(f["in"]):
		return -1.0
	return clampf((float(f["t"]) - float(f["in"])) / (float(f["dur"]) - float(f["in"])), 0.0, 1.0)


## A point of the way, u px from the edge of the map (straight on before its start).
static func _at(f: Dictionary, u: float) -> Vector2:
	var pts: Array = f["pts"]
	var cum: Array = f["cum"]
	if pts.size() < 2:
		return pts[0]
	var k := 0
	while k < cum.size() - 2 and float(cum[k + 1]) < u:
		k += 1
	var seg: float = maxf(float(cum[k + 1]) - float(cum[k]), 0.001)
	return (pts[k] as Vector2).lerp(pts[k + 1], minf((u - float(cum[k])) / seg, 1.0))


static func _angle(f: Dictionary, u: float) -> float:
	return (_at(f, u + 8.0) - _at(f, u - 8.0)).angle() if u < float(f["len"]) - 1.0 else (_at(f, u) - _at(f, u - 8.0)).angle()


## Where a vehicle of the crew is: [position, angle].
static func _vehicle(f: Dictionary, n: int) -> Array:
	var spot: float = float(f["len"]) - float(CREW[int(f["c"])][n][1])
	if f.has("gone"):                    # on the way home: turns round first
		var g: float = float(f["gone"])
		var u2: float = spot - maxf(0.0, g - 0.5) * SPEED
		return [_at(f, u2), _angle(f, u2) + PI * clampf(g / 0.5, 0.0, 1.0)]
	var u: float = minf(spot, spot - (float(f["in"]) - float(f["t"])) * SPEED)
	return [_at(f, u), _angle(f, u)]


static func left_map(f: Dictionary) -> bool:
	return (float(f["gone"]) - 0.5) * SPEED > float(f["len"]) + 40.0


## What lies on the lorry: how many pieces (of three) have been unloaded or loaded.
static func _pieces(f: Dictionary, p: float) -> Array:
	var c := int(f["c"])
	var out: Array = []
	for k in 3:
		var a: float = 0.06 + 0.3 * k                     # every tram section swings through the air in its own time
		var q: float = clampf((p - a) / 0.26, 0.0, 1.0)
		out.append(q if c == TRAM else 1.0 - q)           # 0 = on the lorry, 1 = on the track
	return out


static func draw(ci: CanvasItem, sim, f: Dictionary, at: float) -> void:
	var p := 1.0 if f.has("gone") else progress(f)
	var c := int(f["c"])
	var cell := Vector2i(int(f["x"]), int(f["y"]))
	var mid := TramArt.ctr(cell)
	var hook = null
	if not f.has("gone"):
		if p < 0.0:
			_mark(ci, mid, at, c >= RADAR_OFF)
		else:
			match c:
				RADAR, RADAR_OFF:
					_radar(ci, sim, f, p if c == RADAR else 1.0 - p, at)
				STOP:
					hook = _stop_on(ci, sim, f, p)
				STOP_OFF:
					hook = _stop_off(ci, sim, f, p, at)
	if c == TRAM or c == TRAM_OFF:
		_tram(ci, f, p, at)
		return
	for n in range((CREW[c] as Array).size() - 1, -1, -1):
		var v := _vehicle(f, n)
		match str(CREW[c][n][0]):
			"pickup":
				CArt.pickup(ci, v[0], v[1], at)
			"crane":
				CArt.crane(ci, v[0], v[1], at, hook)
			"flat_steel":
				CArt.flatbed(ci, v[0], v[1], at, 1 if p < 0.35 else 3)
			_:
				CArt.flatbed(ci, v[0], v[1], at, 3)
				if c == STOP_OFF and p > 0.3:
					_roof_on(ci, v, p)


static func _mark(ci: CanvasItem, mid: Vector2, at: float, off: bool) -> void:
	var r := Rect2(mid - Vector2(CELL, CELL) * 0.5, Vector2(CELL, CELL)).grow(-1.0)
	var col := Color(1.0, 0.36, 0.22) if off else Color(1.0, 0.72, 0.2)
	S.fill(ci, r, Color(col, 0.13 + 0.07 * sin(at * 6.0)))
	S.fill(ci, r, Color(col, 0.9), false, 2.0)
	CArt.cone(ci, r.position + Vector2(1, CELL - 3))
	CArt.cone(ci, r.position + Vector2(CELL - 3, 1))


# ------------------------------------------------------------------ speed camera
## h = 1: complete, 0: nothing there. First the footing and the pole, then the box is screwed on (backwards when it goes).
static func _radar(ci: CanvasItem, sim, f: Dictionary, h: float, at: float) -> void:
	var spot: Array = TramArt.camera_spot(sim, sim.idx(int(f["x"]), int(f["y"])))
	var foot: Vector2 = TramArt.ctr(Vector2i(int(f["x"]), int(f["y"]))) + spot[0]
	var side: float = 1.0 if int(spot[1]) == 0 else -1.0
	var car: Array = _vehicle(f, 0)
	S.fill(ci, Rect2(foot + Vector2(-3.4, -1.8), Vector2(6.8, 3.6)), Color(0.5, 0.5, 0.53))
	var up: float = clampf((h - 0.1) / 0.4, 0.0, 1.0)            # the pole is raised out of a lying position
	var lean: float = (1.0 - smoothstep(0.0, 1.0, up)) * PI * 0.47 * side
	var top := foot + Vector2(0, -19.0).rotated(lean)
	if up > 0.0:
		S.seg(ci, foot + Vector2(3, 1.5), top + Vector2(5, 14), Color(0, 0, 0, 0.18), 2.4)
		S.seg(ci, foot, top, Color(0.28, 0.3, 0.35), 2.6)
		S.seg(ci, foot + Vector2(-0.5, 0), top + Vector2(-0.5, 0), Color(0.62, 0.65, 0.7), 0.9)
	var fly: float = smoothstep(0.0, 1.0, clampf((h - 0.52) / 0.3, 0.0, 1.0))      # the box travels between pickup and pole
	if h > 0.05:
		var from: Vector2 = car[0] + Vector2(-6, -4).rotated(car[1])
		var box: Vector2 = from.lerp(top + Vector2(side * 1.5, -2.5), fly) + Vector2(0, -12.0 * sin(fly * PI))
		TramArt.camera_box(ci, box, side)
	if fly >= 1.0 and h < 0.98:                                  # screws
		for k in 3:
			var q: float = fposmod(at * 3.0 + k * 0.33, 1.0)
			S.dot(ci, top + Vector2(cos(k * 2.1 + at * 9.0), -1.0 + q * 2.0) * (2.0 + q * 5.0), 1.0, Color(1, 0.88, 0.4, 1.0 - q))
	for k in 2:                                                  # two technicians
		S.person(ci, 3 + k * 4, foot + Vector2(-side * (7.0 + k * 6.5), 3.0 + k * 2.0 + sin(at * 5.0 + k * 2.0) * 0.5))


# ------------------------------------------------------------------ station
static func _dir(sim, f: Dictionary) -> int:
	return TramArt.SIDE[int(f["side"])] if int(f.get("side", -1)) >= 0 else 0


static func _stop_on(ci: CanvasItem, sim, f: Dictionary, p: float):
	var cell := Vector2i(int(f["x"]), int(f["y"]))
	var c := TramArt.ctr(cell)
	var d := _dir(sim, f)
	var g: float = clampf(p / 0.28, 0.0, 1.0)
	S.fill(ci, Rect2(c - Vector2(19, 19), Vector2(38, 38)), Color(0.5, 0.42, 0.32))
	S.fill(ci, Rect2(c - Vector2(18, 18), Vector2(36.0 * g, 36)), Color(0.8, 0.77, 0.72))
	for k in 4:
		if g >= (k + 1) * 0.25:
			S.fill(ci, Rect2(c + Vector2(-18.0 + k * 9.0, -18), Vector2(0.8, 36)), Color(0, 0, 0, 0.14))
	if p > 0.28:
		TramArt.shelter(ci, cell, d, false, clampf((p - 0.28) / 0.27, 0.0, 1.0), -1.0)
	if p > 0.5:
		var q: float = smoothstep(0.0, 1.0, clampf((p - 0.5) / 0.36, 0.0, 1.0))
		var to: Vector2 = c - TramArt.DV[d] * 9.5
		var from: Vector2 = _vehicle(f, 1)[0]
		var off: Vector2 = (from - to) * (1.0 - q) + Vector2(0, -16.0 * sin(q * PI))
		TramArt.shelter(ci, cell, d, q >= 1.0, -1.0, 1.0, off)
		return to + off + Vector2(0, -14.0) if q < 1.0 else null
	return null


## The roof goes first, then glass and posts, then the breaker works on the platform until only fresh soil is left.
static func _stop_off(ci: CanvasItem, sim, f: Dictionary, p: float, at: float):
	var cell := Vector2i(int(f["x"]), int(f["y"]))
	var c := TramArt.ctr(cell)
	var d := _dir(sim, f)
	var broken: float = clampf((p - 0.55) / 0.3, 0.0, 1.0)
	var soil := Color(0.45, 0.37, 0.25)
	var fade: float = 1.0 - clampf((p - 0.92) / 0.08, 0.0, 1.0)
	S.fill(ci, Rect2(c - Vector2(19, 19), Vector2(38, 38)), Color(soil, fade))
	if broken < 1.0:                       # slab by slab
		for k in 16:
			if Art.hash2(cell.x + k, cell.y, 910) >= broken:
				S.fill(ci, Rect2(c + Vector2(-18.0 + (k % 4) * 9.0, -18.0 + (k / 4) * 9.0), Vector2(8.4, 8.4)), Color(0.8, 0.77, 0.72) if (k + k / 4) % 2 == 0 else Color(0.75, 0.72, 0.67))
	if broken > 0.0 and p < 0.96:           # rubble, carried off at the end
		var n: int = int(14.0 * broken * (1.0 - clampf((p - 0.84) / 0.12, 0.0, 1.0)))
		for k in n:
			var o := Vector2(Art.hash2(cell.x, k, 920) - 0.5, Art.hash2(cell.y, k, 930) - 0.5) * 32.0
			S.fill(ci, Rect2(c + o, Vector2(4.0 + k % 3, 3.0 + k % 2)), Color(0.66, 0.64, 0.6) if k % 2 == 0 else Color(0.5, 0.49, 0.48))
	var walls: float = 1.0 - clampf((p - 0.32) / 0.2, 0.0, 1.0)
	if walls > 0.0:
		TramArt.shelter(ci, cell, d, p < 0.04, walls, -1.0)
	if p > 0.52 and p < 0.94:
		var q: float = smoothstep(0.0, 1.0, clampf((p - 0.52) / 0.06, 0.0, 1.0)) - smoothstep(0.0, 1.0, clampf((p - 0.88) / 0.06, 0.0, 1.0))
		var from: Vector2 = _vehicle(f, 0)[0]
		var pos := from.lerp(c + (from - c).normalized() * 22.0, q)
		CArt.breaker(ci, pos, (c - from).angle(), at, broken < 1.0 and broken > 0.0)
	var lift: float = smoothstep(0.0, 1.0, clampf(p / 0.3, 0.0, 1.0))
	if lift < 1.0:
		var base: Vector2 = c - TramArt.DV[d] * 9.5
		var off: Vector2 = ((_vehicle(f, 1)[0] as Vector2) - base) * lift + Vector2(0, -20.0 * sin(lift * PI))
		TramArt.shelter(ci, cell, d, false, -1.0, 1.0, off)
		return base + off + Vector2(0, -14.0)
	return null


static func _roof_on(ci: CanvasItem, v: Array, p: float) -> void:
	ci.draw_set_transform(v[0], v[1], Vector2.ONE)
	S.rr(ci, Rect2(-22, -6, 29, 12), Color(0.2, 0.42, 0.55), 2.4)
	S.rr(ci, Rect2(-21, -5, 27, 10), Color(0.42, 0.68, 0.8), 1.6)
	if p > 0.5:
		for k in 3:
			S.fill(ci, Rect2(-21, -4.0 + k * 3.4, 26, 1.2), Color(0.2, 0.23, 0.27))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ------------------------------------------------------------------ tram
static func _tram(ci: CanvasItem, f: Dictionary, p: float, at: float) -> void:
	var lorry := _vehicle(f, 1)
	var crane := _vehicle(f, 0)
	CArt.lowloader(ci, lorry[0], lorry[1], at)
	var gone: bool = f.has("gone")
	var on_lorry: bool = int(f["c"]) == TRAM
	var air := -1
	var parts: Array = _pieces(f, p)
	if p < 0.0:
		parts = [0.0, 0.0, 0.0] if on_lorry else [1.0, 1.0, 1.0]
	elif gone:
		parts = [1.0, 1.0, 1.0] if on_lorry else [0.0, 0.0, 0.0]
	var secs: Array = f.get("secs", [])
	var hook = null
	var ax := Vector2.from_angle(lorry[1])
	for k in 3:
		var q: float = parts[k]
		var bed: Vector2 = lorry[0] + ax * BED[k] + Vector2(0, -4.0)
		if q <= 0.0:                        # stowed: the sections stand close together, one behind the other
			TramArt.section(ci, k, lorry[0] + ax * BED[k] + Vector2(0, -4.0), lorry[1])
		elif secs.size() == 3:
			if q >= 1.0:
				if p >= 0.0 and not gone:
					TramArt.section(ci, k, secs[k][0], secs[k][1])
			else:
				air = k
				var e := smoothstep(0.0, 1.0, q)
				var pos := bed.lerp(secs[k][0], e)
				hook = [k, pos, lerp_angle(lorry[1], secs[k][1], e), 30.0 * sin(e * PI)]
	if hook != null:
		TramArt.section(ci, air, hook[1], hook[2], hook[3])
		CArt.crane(ci, crane[0], crane[1], at, hook[1] + Vector2(0, -hook[3] - 12.0))
	else:
		CArt.crane(ci, crane[0], crane[1], at)
	if p >= 0.0 and not gone and secs.size() == 3:      # two workers guide the load
		for k in 2:
			var w: Vector2 = secs[mini(k * 2, 2)][0]
			S.person(ci, 2 + k * 5, w + Vector2(0, 21.0 + sin(at * 4.0 + k) * 0.6))
