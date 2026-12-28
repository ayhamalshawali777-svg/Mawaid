extends RefCounted
## A simple automatic player used for QA / balance testing (not shipped in the UI).

const D = preload("res://scripts/core/data.gd")
const COLS := D.COLS
const ROWS := D.ROWS

var sim
var skill := 1.0   # 1.0 = uses signals/roundabouts + upgrades, 0.0 = bare roads only
var log_lines: Array = []


func _init(s, sk: float = 1.0) -> void:
	sim = s
	skill = sk


func _garage_cells(type: int) -> Dictionary:
	var out := {}
	for b in sim.buildings:
		if b.removed or b.kind != "garage" or b.type != type:
			continue
		for yy in range(b.y - 1, b.y + b.h + 1):
			for xx in range(b.x - 1, b.x + b.w + 1):
				if sim.inb(xx, yy):
					var inside: bool = xx >= b.x and xx < b.x + b.w and yy >= b.y and yy < b.y + b.h
					var corner: bool = (xx < b.x or xx >= b.x + b.w) and (yy < b.y or yy >= b.y + b.h)
					if not inside and not corner:
						out[sim.idx(xx, yy)] = true
	return out


func _reachable(h, type: int) -> bool:
	var doors = sim.doors_of(h)
	if doors.is_empty():
		return false
	var targets := {}
	for b in sim.buildings:
		if b.removed or b.kind != "garage" or b.type != type:
			continue
		for dc in sim.doors_of(b):
			targets[dc] = [b]
	if targets.is_empty():
		return false
	var starts: Array = []
	for d in doors:
		for q in 4:
			starts.append(d * 4 + q)
	return sim.find_path(starts, targets) != null


func _free_neighbors(i: int) -> Array:
	var out: Array = []
	var x: int = sim.cell_x(i)
	var y: int = sim.cell_y(i)
	for d in 4:
		var nx: int = x + sim.DX[d]
		var ny: int = y + sim.DY[d]
		if sim.inb(nx, ny):
			out.append(sim.idx(nx, ny))
	return out


## The hospital and the fire station need a road to every house.
func _link(b) -> void:
	var doors = sim.doors_of(b)
	var near = null
	for h in sim.buildings:
		if h.removed or h.kind != "house" or h.build_t > 0.0 or sim.doors_of(h).is_empty():
			continue
		if not doors.is_empty():
			var goal := {}
			for c in sim.doors_of(h):
				goal[c] = true
			var starts: Array = []
			for d in doors:
				for q in 4:
					starts.append(d * 4 + q)
			if sim.find_path(starts, goal) != null or goal.keys().any(func(c): return doors.has(c)):
				continue
		if near == null or absi(h.x - b.x) + absi(h.y - b.y) < absi(near.x - b.x) + absi(near.y - b.y):
			near = h
	if near == null:
		return
	var goals := {}
	for k in 2:
		for c in [Vector2i(b.x + k, b.y - 1), Vector2i(b.x + k, b.y + 2), Vector2i(b.x - 1, b.y + k), Vector2i(b.x + 2, b.y + k)]:
			if sim.inb(c.x, c.y):
				goals[sim.idx(c.x, c.y)] = true
	_build_route(near, -1, goals)


func _build_route(h, type: int, goals: Dictionary = {}) -> void:
	if goals.is_empty():
		goals = _garage_cells(type)
	if goals.is_empty():
		return
	var dist := {}
	var prev := {}
	var open: Array = []
	var hx: int = h.x
	var hy: int = h.y
	for n in _free_neighbors(sim.idx(hx, hy)):
		if sim.bld[n] < 0 and (sim.terrain[n] == 0 or sim.ctrl[n] == 3):
			dist[n] = 0.0
			open.append(n)
	var found := -1
	while not open.is_empty():
		var bi := 0
		for k in open.size():
			if dist[open[k]] < dist[open[bi]]:
				bi = k
		var cur: int = open[bi]
		open.remove_at(bi)
		if goals.has(cur):
			found = cur
			break
		for n in _free_neighbors(cur):
			if sim.bld[n] >= 0 or sim.terrain[n] == 2:
				continue
			var dd: int = sim.dir_between(cur, n)
			if sim.oneway[n] > 0 and dd != int(sim.oneway[n]) - 1:
				continue
			if sim.oneway[cur] > 0 and dd != int(sim.oneway[cur]) - 1:
				continue
			var cost := 1.0 if sim.road[n] > 0 else 3.0
			if sim.terrain[n] == 1:
				if not sim.tools.has("bridge"):
					continue
				cost = 24.0
			# discourage creating junctions on roads we cross
			if sim.road[n] > 0 and sim.nbr_count(n) >= 3:
				cost += 2.0
			var nd: float = dist[cur] + cost
			if not dist.has(n) or nd < dist[n]:
				dist[n] = nd
				prev[n] = cur
				if not open.has(n):
					open.append(n)
	if found < 0:
		return
	var path: Array = []
	var c := found
	while true:
		path.append(c)
		if not prev.has(c):
			break
		c = prev[c]
	path.reverse()
	for cell in path:
		var x: int = sim.cell_x(cell)
		var y: int = sim.cell_y(cell)
		if sim.terrain[cell] == 1:
			sim.build("bridge", x, y)
		elif sim.road[cell] == 0:
			var k := "avenue" if (skill > 0.5 and sim.tools.has("avenue") and sim.money > 420) else "road"
			sim.build(k, x, y)


func step() -> void:
	for h in sim.buildings:
		if h.removed or h.kind != "house":
			continue
		for t in sim.types:
			var have := false
			for b in sim.buildings:
				if not b.removed and b.kind == "garage" and b.type == t:
					have = true
			if not have:
				continue
			if not _reachable(h, t):
				_build_route(h, t)
				_control()
	if sim.time > 35.0:
		for b in sim.buildings:
			if b.kind == "service":
				_link(b)
	if skill <= 0.0:
		return
	_control()
	# upgrades
	for b in sim.buildings:
		if b.removed or b.kind != "garage":
			continue
		if b.used() + b.incoming >= b.cap() - 1:
			if sim.tools.has("bay") and b.bays < 4 and sim.money >= 100:
				sim.build("bay", b.x, b.y)
			elif sim.tools.has("turbo") and b.turbo < 3 and sim.money >= 110:
				sim.build("turbo", b.x, b.y)
	# extra garages for crowded types when rich
	if sim.money >= 200:
		for t in sim.types:
			var gs := 0
			var load := 0
			for b in sim.buildings:
				if not b.removed and b.kind == "garage" and b.type == t:
					gs += 1
					load += b.used() + b.incoming
			if gs > 0 and gs < 3 and load >= gs * 4 and sim.money >= int(D.TYPES[t]["cost"]) + 60 and sim.tools.has("g%d" % t):
				_try_new_garage(t)
				break


func _control() -> void:
	if sim.money < 110 and sim.time < 120.0:
		return   # keep the opening budget for roads
	for i in sim.NCELLS:
		if sim.road[i] > 0 and sim.ctrl[i] == 0 and sim.nbr_count(i) >= 3:
			var x: int = sim.cell_x(i)
			var y: int = sim.cell_y(i)
			if sim.tools.has("signal") and sim.money >= 25 and (sim.money < 300 or not sim.tools.has("round")):
				sim.build("signal", x, y)
			elif sim.tools.has("round") and sim.money >= 50:
				sim.build("round", x, y)
			elif sim.tools.has("signal") and sim.money >= 25:
				sim.build("signal", x, y)


func _try_new_garage(t: int) -> void:
	# put the new garage near a random house that needs this type
	for _try in 40:
		var x: int = sim.rng.randi_range(1, COLS - 3)
		var y: int = sim.rng.randi_range(1, ROWS - 3)
		if sim.can_place_garage(x, y):
			# prefer spots adjacent to existing roads
			var near := false
			for yy in range(y - 1, y + 3):
				for xx in range(x - 1, x + 3):
					if sim.inb(xx, yy) and sim.road[sim.idx(xx, yy)] > 0:
						near = true
			if near:
				sim.build("g%d" % t, x, y)
				return
