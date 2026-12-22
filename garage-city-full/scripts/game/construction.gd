extends RefCounted
## Road planning + construction crews.
## The player first *plans* road tiles (blueprint), then confirms. A bulldozer, an asphalt truck and a roller
## then drive in one behind the other and build the planned tiles within a few seconds. Roads become usable
## (they are written into the sim) when the roller has passed over them.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const CArt = preload("res://scripts/game/construction_art.gd")
const COLS := D.COLS
const CELL := D.CELL
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL
const GAP := 50.0              # px between the vehicles of a crew
const TreeLayer = preload("res://scripts/game/tree_layer.gd")
const TREE_FEE := 5            # $ to fell and remove one tree / bush
const ROCK_FEE := 25           # $ to break up and haul away one rock
const TREE_TIME := 1.2         # seconds the excavator needs for a tree
const ROCK_TIME := 2.2         # a rock takes a little longer (hydraulic breaker)
const DIG_SPEED := 230.0

var sim
var plan: Array = []           # [{x, y, k, cost}] in the order they were drawn
var plan_idx: Dictionary = {}  # cell key -> index in plan
var plan_ver := 0              # bumps whenever the plan changes (the UI listens)
var jobs: Array = []
var reserved: Dictionary = {}  # cell key -> true while a crew is working on it
var cleared: Dictionary = {}   # cells the bulldozer already cleared (trees disappear)
var clear_ver := 0
var parts: Array = []
var rng := RandomNumberGenerator.new()
var t := 0.0


func setup(s) -> void:
	sim = s
	rng.seed = 99 + int(s.st.get("id", 0))


func key_of(x: int, y: int) -> int:
	return y * COLS + x


# ------------------------------------------------------------------ planning
func plan_total() -> int:
	var sum := 0
	for e in plan:
		sum += int(e["cost"])
	return sum


func plan_has(x: int, y: int) -> bool:
	return plan_idx.has(key_of(x, y))


func is_cleared(x: int, y: int) -> bool:
	return cleared.has(key_of(x, y))


## What stands in the way of a road on this cell: "rock", "tree" or "".
func obstacle(x: int, y: int) -> String:
	if not sim.inb(x, y):
		return ""
	if sim.terrain[y * COLS + x] == 2:
		return "rock"
	if not TreeLayer.spot(sim, str(sim.st.get("theme", "meadow")), self, x, y).is_empty():
		return "tree"
	return ""


func clear_fee(x: int, y: int) -> int:
	match obstacle(x, y):
		"rock":
			return ROCK_FEE
		"tree":
			return TREE_FEE
	return 0


## Total clearing fees inside the current plan (shown in the plan bar).
func plan_fees() -> int:
	var sum := 0
	for e in plan:
		sum += int(e.get("fee", 0))
	return sum


## Adds one tile to the plan. Returns "" on success, "skip" for a silent no-op, else an error key.
func plan_add(x: int, y: int, k: int) -> String:
	if not sim.inb(x, y):
		return "skip"
	var key := key_of(x, y)
	if reserved.has(key):
		return "skip"
	var r: Array = sim.plan_cell(x, y, k)
	var fee := 0
	if str(r[0]) == "":
		fee = clear_fee(x, y)
		r[1] = int(r[1]) + fee
	if plan_idx.has(key):
		var e: Dictionary = plan[plan_idx[key]]
		if k <= int(e["k"]):
			return "skip"
		if str(r[0]) != "":
			return str(r[0])
		if plan_total() - int(e["cost"]) + int(r[1]) > sim.money:
			return "err.money"
		e["k"] = k
		e["cost"] = int(r[1])
		e["fee"] = fee
		plan_ver += 1
		return ""
	if str(r[0]) != "":
		return str(r[0])
	if plan_total() + int(r[1]) > sim.money:
		return "err.money"
	plan.append({"x": x, "y": y, "k": k, "cost": int(r[1]), "fee": fee})
	plan_idx[key] = plan.size() - 1
	plan_ver += 1
	return ""


func plan_remove(x: int, y: int) -> void:
	var key := key_of(x, y)
	if not plan_idx.has(key):
		return
	plan.remove_at(plan_idx[key])
	_reindex()
	plan_ver += 1


func plan_clear() -> void:
	if plan.is_empty():
		return
	plan.clear()
	plan_idx.clear()
	plan_ver += 1


func _reindex() -> void:
	plan_idx.clear()
	for i in plan.size():
		plan_idx[key_of(int(plan[i]["x"]), int(plan[i]["y"]))] = i


## Approves the plan: pays for it and sends the crew. Returns "" or an error key.
func confirm() -> String:
	if plan.is_empty():
		return "skip"
	var total := plan_total()
	if total > sim.money:
		return "err.money"
	sim.money -= total
	var job := _make_job(plan.duplicate(true))
	jobs.append(job)
	for c in job["cells"]:
		reserved[key_of(int(c["x"]), int(c["y"]))] = true
	plan.clear()
	plan_idx.clear()
	plan_ver += 1
	sim.sfx.emit("place")
	return ""


func busy() -> bool:
	return not jobs.is_empty()


# ------------------------------------------------------------------ crews
func _edge_point(p: Vector2) -> Vector2:
	var dl := p.x
	var dr := MAP_W - p.x
	var dt := p.y
	var db := MAP_H - p.y
	var m := minf(minf(dl, dr), minf(dt, db))
	if m == dl:
		return Vector2(-30.0, p.y)
	if m == dr:
		return Vector2(MAP_W + 30.0, p.y)
	if m == dt:
		return Vector2(p.x, -30.0)
	return Vector2(p.x, MAP_H + 30.0)


func _make_job(entries: Array) -> Dictionary:
	var cells: Array = []
	var pts: Array = []
	var cum: Array = []
	var dig: Array = []          # trees and rocks the excavation crew must clear before the road crew starts
	var d := 0.0
	for i in entries.size():
		var e: Dictionary = entries[i]
		var c := Vector2((int(e["x"]) + 0.5) * CELL, (int(e["y"]) + 0.5) * CELL)
		if i > 0:
			d += (pts[i - 1] as Vector2).distance_to(c)
		pts.append(c)
		cum.append(d)
		cells.append({"x": int(e["x"]), "y": int(e["y"]), "k": int(e["k"]), "cost": int(e["cost"]), "stage": 0, "shown": false, "ok": true})
		var ob := obstacle(int(e["x"]), int(e["y"]))
		if ob != "":
			dig.append({"k": i, "kind": ob})
	var entry := _edge_point(pts[0])
	var exitp := _edge_point(pts[pts.size() - 1])
	var la: float = entry.distance_to(pts[0])
	var lx: float = (pts[pts.size() - 1] as Vector2).distance_to(exitp)
	var total_t: float = clampf(3.2 + float(cells.size()) * 0.14, 3.6, 8.5)
	var v: float = maxf((la + d + lx + 2.0 * GAP) / total_t, 120.0)
	return {"cells": cells, "pts": pts, "cum": cum, "ltot": d, "entry": entry, "exit": exitp, "la": la, "lx": lx, "v": v, "t": 0.0,
		"u": [-9999.0, -9999.0, -9999.0], "bump": 0.0, "pend_road": false, "pend_clear": false,
		"dig": dig, "dig_i": 0, "dstate": 1 if not dig.is_empty() else 3, "dpos": Vector2.ZERO, "dang": 0.0, "dwork": 0.0, "dfx": 0.0}


func update(delta: float) -> void:
	t += delta
	var i := 0
	while i < jobs.size():
		if _step_job(jobs[i], delta):
			for c in jobs[i]["cells"]:
				reserved.erase(key_of(int(c["x"]), int(c["y"])))
			jobs.remove_at(i)
		else:
			i += 1
	var j := 0
	while j < parts.size():
		var p: Dictionary = parts[j]
		p["age"] += delta
		if p["age"] >= p["life"]:
			parts.remove_at(j)
		else:
			p["pos"] += p["vel"] * delta
			j += 1


## Excavation phase: one machine visits every tree (excavator) and rock (hydraulic breaker) on the route.
func _step_dig(job: Dictionary, delta: float) -> void:
	var dig: Array = job["dig"]
	var pts: Array = job["pts"]
	var st: int = int(job["dstate"])
	if st == 2:                                   # finished: drive off the map while the road crew works
		var out: Vector2 = _edge_point(job["dpos"])
		var dir: Vector2 = out - (job["dpos"] as Vector2)
		if dir.length() < DIG_SPEED * delta + 1.0:
			job["dstate"] = 3
		else:
			job["dang"] = dir.angle()
			job["dpos"] += dir.normalized() * DIG_SPEED * delta
		return
	var tgt: Dictionary = dig[int(job["dig_i"])]
	var tp: Vector2 = pts[int(tgt["k"])]
	if float(job["dwork"]) == 0.0 and job["dpos"] == Vector2.ZERO:
		job["dpos"] = _edge_point(tp)
	var pos: Vector2 = job["dpos"]
	var stand := 30.0 if str(tgt["kind"]) == "rock" else 34.0
	var to: Vector2 = tp - pos
	if to.length() > stand + 1.0 and float(job["dwork"]) <= 0.0:
		job["dang"] = to.angle()
		job["dpos"] = pos + to.normalized() * minf(DIG_SPEED * delta, to.length() - stand)
		return
	# working on the target
	job["dang"] = to.angle()
	var total: float = ROCK_TIME if str(tgt["kind"]) == "rock" else TREE_TIME
	job["dwork"] = float(job["dwork"]) + delta
	job["dfx"] = float(job["dfx"]) - delta
	if float(job["dfx"]) <= 0.0:
		job["dfx"] = 0.09
		if str(tgt["kind"]) == "rock":
			_burst(job, int(tgt["k"]), Color(0.62, 0.62, 0.66, 0.8), 3)
			_burst(job, int(tgt["k"]), Color(0.5, 0.45, 0.4, 0.6), 2)
		else:
			_burst(job, int(tgt["k"]), Color(0.3, 0.55, 0.22, 0.8), 2)
			_burst(job, int(tgt["k"]), Color(0.45, 0.34, 0.22, 0.7), 2)
	if float(job["dwork"]) >= total:
		var c: Dictionary = job["cells"][int(tgt["k"])]
		var cx: int = int(c["x"])
		var cy: int = int(c["y"])
		if str(tgt["kind"]) == "rock":
			sim.clear_rock(cx, cy)
		cleared[key_of(cx, cy)] = true
		clear_ver += 1
		_burst(job, int(tgt["k"]), Color(0.55, 0.45, 0.32, 0.7), 8)
		sim.sfx.emit("place")
		job["dwork"] = 0.0
		job["dig_i"] = int(job["dig_i"]) + 1
		if int(job["dig_i"]) >= dig.size():
			job["dstate"] = 2


func _step_job(job: Dictionary, delta: float) -> bool:
	if int(job["dstate"]) == 1:
		_step_dig(job, delta)
		return false
	if int(job["dstate"]) == 2:
		_step_dig(job, delta)
	job["t"] += delta
	var ud: float = float(job["v"]) * float(job["t"]) - float(job["la"])
	var ups: Array = [ud, ud - GAP, ud - 2.0 * GAP]
	job["u"] = ups
	var cum: Array = job["cum"]
	var cells: Array = job["cells"]
	for k in cells.size():
		var c: Dictionary = cells[k]
		if int(c["stage"]) >= 3:
			continue
		var st := 0
		for q in 3:
			if float(ups[q]) >= float(cum[k]):
				st += 1
		if st == int(c["stage"]):
			continue
		if st >= 1 and int(c["stage"]) < 1:
			cleared[key_of(int(c["x"]), int(c["y"]))] = true
			job["pend_clear"] = true
			_burst(job, k, Color(0.55, 0.42, 0.28, 0.7), 6)
		c["stage"] = st
		if st >= 3:
			if sim.place_road_prepaid(int(c["x"]), int(c["y"]), int(c["k"]), false):
				job["pend_road"] = true
				_burst(job, k, Color(0.85, 0.85, 0.85, 0.5), 4)
			else:
				c["ok"] = false
				sim.money += int(c["cost"])        # the tile became unusable (e.g. a house appeared) - refund
				c["shown"] = true
	# batch the expensive map redraws
	job["bump"] = float(job["bump"]) - delta
	var done: bool = float(ups[2]) > float(job["ltot"]) + float(job["lx"])
	if float(job["bump"]) <= 0.0 or done:
		if job["pend_road"]:
			sim.net_ver += 1
			job["pend_road"] = false
			for c in cells:
				if int(c["stage"]) >= 3:
					c["shown"] = true
		if job["pend_clear"]:
			clear_ver += 1
			job["pend_clear"] = false
		job["bump"] = 0.45
	# exhaust, dust and steam from the vehicles
	for q in 3:
		var u: float = float(ups[q])
		if u < -float(job["la"]) or u > float(job["ltot"]) + float(job["lx"]):
			continue
		var pos := _path_pos(job, u)
		var ang := _path_ang(job, u)
		var back := Vector2.from_angle(ang) * -1.0
		if rng.randf() < delta * (22.0 if q == 0 else (14.0 if q == 1 else 9.0)):
			var col := Color(0.6, 0.48, 0.32, 0.55) if q == 0 else (Color(0.95, 0.95, 0.97, 0.4) if q == 1 else Color(0.7, 0.85, 1.0, 0.35))
			parts.append({"pos": pos + back * 14.0 + Vector2(rng.randf_range(-4, 4), rng.randf_range(-3, 3)), "vel": Vector2(rng.randf_range(-6, 6), rng.randf_range(-14, -6)),
				"age": 0.0, "life": rng.randf_range(0.6, 1.2), "r": rng.randf_range(1.8, 3.4), "col": col})
	if parts.size() > 140:
		parts = parts.slice(parts.size() - 140)
	return done


func _burst(job: Dictionary, k: int, col: Color, n: int) -> void:
	var p: Vector2 = job["pts"][k]
	for q in n:
		parts.append({"pos": p + Vector2(rng.randf_range(-12, 12), rng.randf_range(-10, 10)), "vel": Vector2(rng.randf_range(-12, 12), rng.randf_range(-16, -4)),
			"age": 0.0, "life": rng.randf_range(0.5, 1.0), "r": rng.randf_range(2.0, 4.0), "col": col})


func _path_pos(job: Dictionary, u: float) -> Vector2:
	var pts: Array = job["pts"]
	var cum: Array = job["cum"]
	if u <= 0.0:
		var la: float = float(job["la"])
		return (job["entry"] as Vector2).lerp(pts[0], clampf((u + la) / maxf(la, 1.0), 0.0, 1.0))
	var ltot: float = float(job["ltot"])
	if u >= ltot:
		var lx: float = float(job["lx"])
		return (pts[pts.size() - 1] as Vector2).lerp(job["exit"], clampf((u - ltot) / maxf(lx, 1.0), 0.0, 1.0))
	var k := 0
	while k < cum.size() - 2 and float(cum[k + 1]) < u:
		k += 1
	var seg: float = float(cum[k + 1]) - float(cum[k])
	return (pts[k] as Vector2).lerp(pts[k + 1], clampf((u - float(cum[k])) / maxf(seg, 0.001), 0.0, 1.0))


func _path_ang(job: Dictionary, u: float) -> float:
	var a := _path_pos(job, u)
	var b := _path_pos(job, u + 4.0)
	if a.distance_to(b) < 0.05:
		b = a
		a = _path_pos(job, u - 4.0)
	if a.distance_to(b) < 0.05:
		return 0.0
	return (b - a).angle()


# ------------------------------------------------------------------ drawing
func _live(x: int, y: int) -> bool:
	if not sim.inb(x, y):
		return false
	return sim.road[sim.idx(x, y)] > 0 or plan_idx.has(key_of(x, y)) or reserved.has(key_of(x, y))


func _horizontal(x: int, y: int) -> bool:
	var h: int = int(_live(x - 1, y)) + int(_live(x + 1, y))
	var v: int = int(_live(x, y - 1)) + int(_live(x, y + 1))
	return h >= v


func draw_ground(ci: CanvasItem, at: float) -> void:
	for job in jobs:
		for c in job["cells"]:
			if bool(c["shown"]):
				continue
			var o := Vector2(int(c["x"]) * CELL, int(c["y"]) * CELL)
			match int(c["stage"]):
				0:
					_blueprint(ci, o, int(c["k"]), at, false, _horizontal(int(c["x"]), int(c["y"])))
				1:
					if sim.road[sim.idx(int(c["x"]), int(c["y"]))] == 0:
						_dirt(ci, o, int(c["x"]), int(c["y"]))
					else:
						_blueprint(ci, o, int(c["k"]), at, false, _horizontal(int(c["x"]), int(c["y"])))
				_:
					_fresh(ci, o, int(c["x"]), int(c["y"]), int(c["k"]), at)
	for e in plan:
		var o2 := Vector2(int(e["x"]) * CELL, int(e["y"]) * CELL)
		_blueprint(ci, o2, int(e["k"]), at, true, _horizontal(int(e["x"]), int(e["y"])))
		var fee: int = int(e.get("fee", 0))
		if fee > 0:
			var rock: bool = fee >= ROCK_FEE
			var tag := Rect2(o2 + Vector2(CELL - 30.0, 1.0), Vector2(29.0, 15.0))
			ci.draw_rect(tag, Color(0.85, 0.28, 0.12, 0.95) if rock else Color(0.9, 0.55, 0.1, 0.95))
			ci.draw_rect(tag, Color(1, 1, 1, 0.8), false, 1.0)
			ci.draw_string(ThemeDB.fallback_font, tag.position + Vector2(0, 12.0), "$%d" % fee, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 12, Color(1, 1, 1))


func _blueprint(ci: CanvasItem, o: Vector2, k: int, at: float, live: bool, horiz: bool) -> void:
	var pulse: float = 0.5 + 0.5 * sin(at * 4.0)
	var base := Color(0.35, 0.68, 1.0) if k == 1 else Color(1.0, 0.8, 0.3)
	var r := Rect2(o, Vector2(CELL, CELL))
	ci.draw_rect(r, Color(base.r, base.g, base.b, (0.22 + 0.08 * pulse) if live else 0.16))
	var edge := Color(1, 1, 1, 0.85 if live else 0.5)
	ci.draw_dashed_line(o + Vector2(1, 1), o + Vector2(CELL - 1, 1), edge, 1.6, 5.0)
	ci.draw_dashed_line(o + Vector2(1, CELL - 1), o + Vector2(CELL - 1, CELL - 1), edge, 1.6, 5.0)
	ci.draw_dashed_line(o + Vector2(1, 1), o + Vector2(1, CELL - 1), edge, 1.6, 5.0)
	ci.draw_dashed_line(o + Vector2(CELL - 1, 1), o + Vector2(CELL - 1, CELL - 1), edge, 1.6, 5.0)
	var c := o + Vector2(CELL * 0.5, CELL * 0.5)
	var lc := Color(1, 1, 1, 0.55)
	if horiz:
		ci.draw_dashed_line(c - Vector2(CELL * 0.5 - 3, 0), c + Vector2(CELL * 0.5 - 3, 0), lc, 1.4, 4.0)
	else:
		ci.draw_dashed_line(c - Vector2(0, CELL * 0.5 - 3), c + Vector2(0, CELL * 0.5 - 3), lc, 1.4, 4.0)
	if k == 2:
		ci.draw_circle(c, 2.2, Color(1.0, 0.85, 0.3, 0.9))


func _dirt(ci: CanvasItem, o: Vector2, x: int, y: int) -> void:
	var r := Rect2(o, Vector2(CELL, CELL))
	var dirt := Color(0.47, 0.36, 0.24)
	ci.draw_rect(r, dirt)
	var horiz := _horizontal(x, y)
	# raised berms on both sides, compacted tyre tracks in the middle
	for sgn in [0, 1]:
		if horiz:
			ci.draw_rect(Rect2(o.x, o.y + (0.0 if sgn == 0 else CELL - 5.0), CELL, 5.0), dirt.lightened(0.12))
			ci.draw_rect(Rect2(o.x, o.y + (4.0 if sgn == 0 else CELL - 6.0), CELL, 1.6), Color(0, 0, 0, 0.18))
		else:
			ci.draw_rect(Rect2(o.x + (0.0 if sgn == 0 else CELL - 5.0), o.y, 5.0, CELL), dirt.lightened(0.12))
			ci.draw_rect(Rect2(o.x + (4.0 if sgn == 0 else CELL - 6.0), o.y, 1.6, CELL), Color(0, 0, 0, 0.18))
	for k in 2:
		var off: float = 12.0 + float(k) * 14.0
		if horiz:
			ci.draw_line(o + Vector2(0, off), o + Vector2(CELL, off), dirt.darkened(0.25), 2.0)
		else:
			ci.draw_line(o + Vector2(off, 0), o + Vector2(off, CELL), dirt.darkened(0.25), 2.0)
	for k in 9:
		var p := o + Vector2(3.0 + Art.hash2(x, y, 600 + k) * (CELL - 6.0), 3.0 + Art.hash2(x, y, 620 + k) * (CELL - 6.0))
		ci.draw_circle(p, 0.9 + Art.hash2(x, y, 640 + k) * 0.9, dirt.lightened(0.25) if k % 2 == 0 else dirt.darkened(0.35))


func _fresh(ci: CanvasItem, o: Vector2, x: int, y: int, k: int, at: float) -> void:
	var r := Rect2(o, Vector2(CELL, CELL))
	ci.draw_rect(r, Color(0.065, 0.065, 0.08) if k == 1 else Color(0.05, 0.05, 0.065))
	ci.draw_rect(Rect2(o + Vector2(0, 0), Vector2(CELL, CELL * 0.35)), Color(1, 1, 1, 0.04))
	for q in 3:
		var yy: float = o.y + 6.0 + float(q) * 12.0
		ci.draw_line(Vector2(o.x + 2, yy), Vector2(o.x + CELL - 2, yy + 1.5), Color(0.3, 0.3, 0.4, 0.15), 1.0)
	ci.draw_rect(r.grow(-1.0), Color(1.0, 0.4, 0.1, 0.07 + 0.03 * sin(at * 3.0 + float(x))), false, 2.0)   # heat glow
	for q in 2:
		var ph: float = fposmod(at * 0.45 + Art.hash2(x, y, 650 + q) * 3.0, 1.0)
		var p := o + Vector2(10.0 + float(q) * 16.0 + sin(ph * 6.0) * 2.0, CELL - 6.0 - ph * 22.0)
		ci.draw_circle(p, 2.0 + ph * 3.5, Color(1, 1, 1, 0.16 * (1.0 - ph)))


func draw_vehicles(ci: CanvasItem, at: float) -> void:
	for job in jobs:
		var ds: int = int(job["dstate"])
		if ds == 1 or ds == 2:
			var dg: Array = job["dig"]
			var di: int = mini(int(job["dig_i"]), dg.size() - 1)
			var rock: bool = str(dg[di]["kind"]) == "rock"
			var working: bool = ds == 1 and float(job["dwork"]) > 0.0
			if rock:
				CArt.breaker(ci, job["dpos"], float(job["dang"]), at, working)
			else:
				CArt.excavator(ci, job["dpos"], float(job["dang"]), at, working)
			if ds == 1:
				CArt.cone(ci, (job["pts"][int(dg[di]["k"])] as Vector2) + Vector2(-17, 17))
		# cones at both ends while the crew is on site
		var pts: Array = job["pts"]
		var a: Vector2 = pts[0]
		var b: Vector2 = pts[pts.size() - 1]
		CArt.cone(ci, a + Vector2(-15, 15))
		CArt.cone(ci, b + Vector2(15, 15))
		# draw back-to-front: roller, paver, dozer (the dozer leads, so it ends up on top)
		var ups: Array = job["u"]
		for q in [2, 1, 0]:
			var u: float = float(ups[q])
			if u < -float(job["la"]) or u > float(job["ltot"]) + float(job["lx"]):
				continue
			var pos := _path_pos(job, u)
			var ang := _path_ang(job, u)
			match q:
				0:
					CArt.dozer(ci, pos, ang, at)
				1:
					CArt.paver(ci, pos, ang, at)
				_:
					CArt.roller(ci, pos, ang, at)
	for p in parts:
		var f: float = float(p["age"]) / float(p["life"])
		var col: Color = p["col"]
		ci.draw_circle(p["pos"], float(p["r"]) * (0.8 + f * 1.4), Color(col.r, col.g, col.b, col.a * (1.0 - f)))
