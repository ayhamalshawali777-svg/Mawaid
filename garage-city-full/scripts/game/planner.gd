extends RefCounted
## Turns a finger or mouse stroke into a road plan.
## The stroke follows the pointer, finds its own way around buildings, crosses water with bridges (straight, never bending),
## becomes shorter again when the pointer goes back along it, and leads right up to a building it is pulled onto.
## Every finished stroke can be undone.

const D = preload("res://scripts/core/data.gd")
const CELL := float(D.CELL)
const DEEP := 5.0                  # map px the pointer must be inside a neighbouring cell before the stroke follows (no jitter)
const UNDO_MAX := 40
const TURN := 7                    # path costs, in twentieths of a tile
const STEP := 20

var sim
var build
var bridges := false               # may this stage build bridges?
var tool := ""
var stroke: Array = []             # the cells of the current stroke (Vector2i), in order
var active := false
var error := ""                    # why the last cell could not be planned ("" = fine)
var _before: Array = []            # the plan when the stroke began
var _ver0 := 0
var _tapped := false               # the stroke began on a tile that was already planned like this
var _undo: Array = []
var _aim := Vector2i(-1, -1)       # last cell the stroke was led to


func setup(s, construction) -> void:
	sim = s
	build = construction
	bridges = (s.st["tools"] as Array).has("bridge")


# ------------------------------------------------------------------ undo
func can_undo() -> bool:
	return not _undo.is_empty()


func undo() -> void:
	if not _undo.is_empty():
		build.plan_set(_undo.pop_back())


## Call before anything changes the plan (strokes do it themselves).
func remember() -> void:
	_undo.append(build.plan_copy())
	if _undo.size() > UNDO_MAX:
		_undo.pop_front()


## Drops the last remembered state again when nothing was changed since.
func forget_if_same(ver: int) -> void:
	if build.plan_ver == ver and not _undo.is_empty():
		_undo.pop_back()


func reset() -> void:
	_undo.clear()
	active = false
	stroke.clear()


# ------------------------------------------------------------------ the stroke
func begin(t: String, c: Vector2i) -> void:
	tool = t
	active = true
	error = ""
	stroke.clear()
	_aim = c
	remember()
	_before = _undo[_undo.size() - 1]
	_ver0 = build.plan_ver
	_tapped = _planned_same(c)
	if open_cell(c):
		_push(c)
	elif tool == "rail":
		error = build.rail_problem(c.x, c.y)


## `p` is the pointer in map pixels.
func move(p: Vector2) -> void:
	if not active:
		return
	# a neighbouring column or row counts only once the pointer is clearly inside it
	var c := Vector2i(_settle(p.x, _aim.x), _settle(p.y, _aim.y))
	if c == _aim or not sim.inb(c.x, c.y):
		return
	if stroke.is_empty():                       # it began on a building: the road starts where the pointer leaves it
		if open_cell(c):
			_aim = c
			_push(c)
		return
	var last: Vector2i = stroke[stroke.size() - 1]
	if c == last:
		_aim = c
		return
	_aim = c
	if _retract(c):
		return
	var way: Array = []
	if open_cell(c):
		way = _straight(last, c)
		if way.is_empty() and _wet(last):
			if _wet(c):
				_glide(last, c)
			else:
				_cross_again(c)
			return
		if way.is_empty():
			way = route(last, [c])
			if way.size() > _far(last, c) + 6:
				way = []                         # that would be a long way round: not what the pointer is showing
		if way.is_empty() and sim.terrain[sim.idx(c.x, c.y)] == 1:
			error = "err.water" if not bridges and tool != "bridge" else ""
	else:
		if tool != "rail" and sim.bld[sim.idx(c.x, c.y)] >= 0:     # pulled onto a building: lead the road to its door
			way = _to_building(last, c)
		elif tool != "rail" and sim.terrain[sim.idx(c.x, c.y)] == 1:
			error = "err.water"
	if way.is_empty() and tool == "rail" and error == "":
		error = build.rail_problem(c.x, c.y)
		if error == "":
			error = "err.rail_way"
	for q in way:
		_push(q)


func _settle(v: float, was: int) -> int:
	var c := int(floor(v / CELL))
	if absi(c - was) == 1 and (v - float(c) * CELL if c > was else float(was) * CELL - v) < DEEP:
		return was
	return c


func _far(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Over water the bridge keeps its direction while the pointer drifts sideways: it follows only along its own line.
func _glide(last: Vector2i, c: Vector2i) -> void:
	var d := _last_dir()
	if d == Vector2i.ZERO:
		d = Vector2i(signi(c.x - last.x), 0) if absi(c.x - last.x) >= absi(c.y - last.y) else Vector2i(0, signi(c.y - last.y))
	var q := Vector2i(c.x, last.y) if d.x != 0 else Vector2i(last.x, c.y)
	if q == last or _retract(q):
		return
	for w in _straight(last, q):
		if not _wet(w):
			break
		_push(w)


## The pointer reached land somewhere the bridge does not lead to: find the crossing anew from the last piece of land.
func _cross_again(c: Vector2i) -> void:
	var k: int = stroke.size() - 1
	while k > 0 and _wet(stroke[k]):
		k -= 1
	if _wet(stroke[k]):
		return
	var old: Array = stroke
	stroke = old.slice(0, k + 1)
	var way := route(old[k], [c])
	if way.is_empty() or way.size() > _far(old[k], c) * 2 + 10:
		stroke = old
		return
	var cells: Array = []
	for q in stroke + way:               # where the new way comes back over the old one the loop is cut off
		var at: int = cells.find(q)
		if at >= 0:
			cells.resize(at)
		cells.append(q)
	_redraw(cells)


## Starts the stroke over with these cells.
func _redraw(cells: Array) -> void:
	build.plan_set(_before)
	stroke = []
	for q in cells:
		_push(q)


## Returns true when the stroke changed the plan.
func end() -> bool:
	if not active:
		return false
	active = false
	if _tapped and stroke.size() == 1:          # a plain tap on a planned tile takes it out again
		build.plan_remove(stroke[0].x, stroke[0].y)
	var changed: bool = build.plan_ver != _ver0 and build.plan.hash() != _before.hash()
	if not changed:
		_undo.pop_back()
	stroke.clear()
	return changed


## The pointer was taken over by something else (a second finger): the plan goes back to what it was.
func cancel() -> void:
	if active:
		active = false
		stroke.clear()
		build.plan_set(_undo.pop_back())


func _planned_same(c: Vector2i) -> bool:
	if not sim.inb(c.x, c.y) or not build.plan_has(c.x, c.y) or build.plan_is_demo(c.x, c.y):
		return false
	var e: Dictionary = build.plan[build.plan_idx[build.key_of(c.x, c.y)]]
	if bool(e.get("rail", false)) != (tool == "rail"):
		return false
	match tool:
		"bridge":
			return bool(e.get("bridge", false))
		"avenue":
			return int(e["k"]) == 2 or bool(e.get("bridge", false))
	return true


func _push(c: Vector2i) -> void:
	stroke.append(c)
	var r := _plan(c)
	if r != "" and r != "skip":
		error = r


## Plans one tile with the current tool; water takes a bridge.
func _plan(c: Vector2i) -> String:
	var i: int = sim.idx(c.x, c.y)
	if build.plan_is_demo(c.x, c.y):
		return "skip"
	if tool == "rail":
		return build.plan_add_rail(c.x, c.y)
	if tool == "bridge":
		if sim.terrain[i] != 1 and sim.road[i] == 0:
			return "skip"                       # on the way to the water: nothing to bridge here
		var r: String = build.plan_add_bridge(c.x, c.y)
		return r if stroke.size() <= 1 or r == "err.money" else ("" if r == "" else "skip")
	if sim.terrain[i] == 1 and sim.ctrl[i] != 3:
		return build.plan_add_bridge(c.x, c.y)
	return build.plan_add(c.x, c.y, 1 if tool == "road" else 2)


## Going back along the stroke shortens it. (Closing a loop is not going back: that way is longer than the direct one.)
func _retract(c: Vector2i) -> bool:
	var k: int = stroke.rfind(c)
	if k < 0:
		return false
	var n: int = stroke.size() - 1
	var last: Vector2i = stroke[n]
	if n - k != absi(last.x - c.x) + absi(last.y - c.y):
		return false
	_redraw(stroke.slice(0, k + 1))
	return true


## May a road (or a bridge) pass here?
func open_cell(c: Vector2i) -> bool:
	if not sim.inb(c.x, c.y):
		return false
	var i: int = sim.idx(c.x, c.y)
	if tool == "rail":
		var err: String = build.rail_problem(c.x, c.y)
		return err == "" or err == "skip" and sim.terrain[i] != 3
	if sim.bld[i] >= 0 or sim.terrain[i] == 3 or build.site_cells.has(i):
		return false
	if sim.road[i] == 0 and sim.stop[i] > 0:
		return false
	if sim.terrain[i] == 1 and sim.ctrl[i] != 3:
		return bridges or tool == "bridge"
	return true


## Cells that are crossed straight: water and bridges; for a tram track the roads.
func _wet(c: Vector2i) -> bool:
	var i: int = sim.idx(c.x, c.y)
	if tool == "rail":
		return sim.road[i] > 0
	if sim.rail[i] > 0 and sim.road[i] == 0:
		return true                              # (and a road crosses a tram track straight)
	return sim.terrain[i] == 1 or sim.ctrl[i] == 3


func _last_dir() -> Vector2i:
	var n := stroke.size()
	return stroke[n - 1] - stroke[n - 2] if n >= 2 else Vector2i.ZERO


## A straight run from a to b (without a), or [] when something is in the way.
func _straight(a: Vector2i, b: Vector2i) -> Array:
	if a.x != b.x and a.y != b.y:
		return []
	var d := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	if _wet(a) and _last_dir() != Vector2i.ZERO and _last_dir() != d:
		return []                                # bridges do not bend
	var out: Array = []
	var q := a
	while q != b:
		q += d
		if not open_cell(q) or not _straight_over(q, d):
			return []
		out.append(q)
	return out


## A road crosses a tram track (and a track a road) at a right angle only.
func _straight_over(q: Vector2i, d: Vector2i) -> bool:
	var i: int = sim.idx(q.x, q.y)
	var ax := -1
	if tool == "rail":
		if sim.road[i] > 0 and sim.rail[i] == 0:
			ax = sim._axis(sim._arms(i, false, build))
	elif sim.rail[i] > 0 and sim.road[i] == 0:
		ax = sim.rail_axis(i, build)
	return ax != (0 if d.x != 0 else 1)


## The shortest sensible way from a (the end of the stroke) to any of `goals`, without a: few turns, around buildings, straight
## over water, clear of trees and rocks where that is not a detour. [] when there is none.
func route(a: Vector2i, goals: Array) -> Array:
	var box := Rect2i(a, Vector2i.ONE)
	for g in goals:
		box = box.expand(g).expand(g + Vector2i.ONE)
	box = box.grow(7)
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var best := {}                               # cell * 5 + direction -> cost
	var prev := {}
	var buckets := {}
	var d0: int = dirs.find(_last_dir()) if stroke.size() >= 2 else 4
	var s0: int = sim.idx(a.x, a.y) * 5 + d0
	best[s0] = 0
	buckets[0] = [s0]
	var cost := 0
	var top := 0
	var found := -1
	var step_cost := {}
	while cost <= top and found < 0:
		if not buckets.has(cost):
			cost += 1
			continue
		var list: Array = buckets[cost]
		var li := 0
		while li < list.size():
			var s: int = list[li]
			li += 1
			if int(best[s]) != cost:
				continue
			var ci: int = s / 5
			var cd: int = s % 5
			var c := Vector2i(ci % D.COLS, ci / D.COLS)
			if goals.has(c) and s != s0:
				found = s
				break
			var wet: bool = _wet(c)
			for d in 4:
				if cd < 4 and (d != cd) and (wet or d == (cd ^ 1)):
					continue                     # no U-turns, no bends on a bridge
				var n: Vector2i = c + dirs[d]
				if not box.has_point(n):
					continue
				var ni: int = n.y * D.COLS + n.x
				if not step_cost.has(ni):
					step_cost[ni] = _cost(n) if open_cell(n) else -1
				var sc: int = step_cost[ni]
				if sc < 0 or not _straight_over(n, dirs[d]):
					continue
				var nc: int = cost + sc + (TURN if cd < 4 and d != cd else 0)
				var ns: int = ni * 5 + d
				if not best.has(ns) or nc < int(best[ns]):
					best[ns] = nc
					prev[ns] = s
					if buckets.has(nc):
						buckets[nc].append(ns)
					else:
						buckets[nc] = [ns]
					top = maxi(top, nc)
		cost += 1
	if found < 0:
		return []
	var out: Array = []
	var cur := found
	while cur != s0:
		out.append(Vector2i((cur / 5) % D.COLS, (cur / 5) / D.COLS))
		cur = prev[cur]
	out.reverse()
	return out


func _cost(c: Vector2i) -> int:
	var i: int = sim.idx(c.x, c.y)
	if tool == "rail":
		if sim.road[i] > 0:
			return STEP * 2
	elif sim.road[i] > 0 or build.plan_has(c.x, c.y):
		return STEP - 2
	if sim.rail[i] > 0 and tool != "rail":
		return STEP * 2
	if sim.terrain[i] == 1:
		return STEP * 4
	match build.obstacle(c.x, c.y):
		"rock":
			return STEP + 14
		"tree":
			return STEP + 7
	return STEP


## The way to the nearest side of the building in cell c ([] when the stroke already ends beside it).
func _to_building(last: Vector2i, c: Vector2i) -> Array:
	var b = sim.buildings[sim.bld[sim.idx(c.x, c.y)]]
	var goals: Array = []
	for q in around(b.x, b.y, b.w, b.h):
		if q == last:
			return []
		if open_cell(q) and not _wet(q):
			goals.append(q)
	var way: Array = route(last, goals) if not goals.is_empty() else []
	return way if way.size() <= _far(last, c) + 8 else []


## The cells beside a building (no corners).
static func around(x: int, y: int, w: int, h: int) -> Array:
	var out: Array = []
	for k in w:
		out.append(Vector2i(x + k, y - 1))
		out.append(Vector2i(x + k, y + h))
	for k in h:
		out.append(Vector2i(x - 1, y + k))
		out.append(Vector2i(x + w, y + k))
	return out


## Buildings without a road that the plan would connect.
func joins() -> Array:
	var out: Array = []
	for e in build.plan:
		if bool(e.get("demo", false)) or bool(e.get("bridge", false)) or bool(e.get("rail", false)):
			continue
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = Vector2i(int(e["x"]), int(e["y"])) + d
			if not sim.inb(q.x, q.y):
				continue
			var bi: int = sim.bld[sim.idx(q.x, q.y)]
			if bi < 0:
				continue
			var b = sim.buildings[bi]
			var need: int = sim.access_kind(b)
			if not out.has(b) and (need == 0 or need == int(e["k"])) and sim.doors_of(b).is_empty():
				out.append(b)
	return out
