extends RefCounted
## Seeded procedural map generator.
## Produces water, rocks, houses, garages and optional pre-built roads / one-way streets / bridges.
## The same seed always gives the same map, so campaign levels are hand-tuned but cheap to store.
## Everything is generated inside the town; the margin around it only continues rivers and main roads to the map edge.

const D = preload("res://scripts/core/data.gd")

const FULL_COLS := D.TOWN_COLS
const FULL_ROWS := D.TOWN_ROWS

var COLS := FULL_COLS             # size of the playable area; everything is generated in local coordinates
var ROWS := FULL_ROWS             # and shifted to the area's place in the world at the end
var _ox := 0
var _oy := 0

var rng := RandomNumberGenerator.new()
var occ := PackedByteArray()      # 0 free, 1 water, 2 reserved (rock / building / road)
var rocks: Array = []
var houses: Array = []
var garages: Array = []
var roads: Array = []
var oneways: Array = []
var bridges: Array = []
var _road_cells := {}
var _label := PackedInt32Array()   # land component id per cell (-1 water)
var _big: Array = []               # component ids, largest first


static func generate(seed_val: int, p: Dictionary) -> Dictionary:
	var g = (load("res://scripts/core/mapgen.gd") as GDScript).new()
	return g.build(seed_val, p)


func _i(x: int, y: int) -> int:
	return y * COLS + x


func _free(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < COLS and y < ROWS and occ[_i(x, y)] == 0


func build(seed_val: int, p: Dictionary) -> Dictionary:
	rng.seed = seed_val
	var area: Array = p.get("area", [D.MARGIN, D.MARGIN, FULL_COLS, FULL_ROWS])
	_ox = int(area[0])
	_oy = int(area[1])
	COLS = int(area[2])
	ROWS = int(area[3])
	occ.resize(COLS * ROWS)
	occ.fill(0)
	_make_water(str(p.get("water", "none")), int(p.get("river_w", 2)))
	var layout := str(p.get("layout", "none"))
	if layout == "highway":
		_make_highway()
	elif layout == "oldtown":
		_make_oldtown()
	# garages first (big), then houses, then rocks
	var types: Array = p.get("garages", [0])
	var near := layout != "none"
	_label_land()
	var split := _big.size() >= 2
	var gi := 0
	var sides: Array = []
	for t in types:
		var want := -1
		if split:
			want = _big[gi % 2]
		var spot := _find_spot(2, 4, near and gi < 3, _sx(5), COLS - 3, want)
		if spot.x < 0:
			spot = _find_spot(2, 3, false, 2, COLS - 3, want)
		if spot.x < 0:
			spot = _find_spot(2, 3, false, 2, COLS - 3)
		if spot.x < 0:
			continue
		_reserve(spot.x, spot.y, 2, 2)
		garages.append([int(t), spot.x, spot.y])
		sides.append(_label[_i(spot.x, spot.y)])
		gi += 1
	if split:
		# a second Repair / Fuel garage on the opposite bank so the busiest services never need a bridge
		for k in mini(2, garages.size()):
			var g: Array = garages[k]
			if int(g[0]) > 1:
				continue
			var other: int = _big[1] if sides[k] == _big[0] else _big[0]
			var sp2 := _find_spot(2, 3, false, 2, COLS - 3, other)
			if sp2.x >= 0:
				_reserve(sp2.x, sp2.y, 2, 2)
				garages.append([int(g[0]), sp2.x, sp2.y])
	var nh: int = int(p.get("houses", 4))
	for k in nh:
		var hw := -1
		if split:
			hw = _big[0] if k % 3 != 2 else _big[1]
		var spot := _find_spot(1, 3, near and k < 2, 1, COLS - 2, hw)
		if spot.x < 0:
			spot = _find_spot(1, 2, false, 1, COLS - 2, hw)
		if spot.x < 0:
			spot = _find_spot(1, 2, false, 1, COLS - 2)
		if spot.x < 0:
			continue
		# bias: keep houses mostly in the western two thirds so garages are "across town"
		_reserve(spot.x, spot.y, 1, 1)
		houses.append([spot.x, spot.y])
	var nr: int = int(p.get("rocks", 5))
	var tries := 0
	while rocks.size() < nr and tries < 400:
		tries += 1
		var x := rng.randi_range(1, COLS - 2)
		var y := rng.randi_range(1, ROWS - 2)
		if not _free(x, y) or _near_building(x, y, 1):
			continue
		occ[_i(x, y)] = 2
		rocks.append([x, y])
	var wet := _rects()
	for b in bridges:                 # the river keeps flowing under the city's own bridges
		wet.append([b[0], b[1], 1, 1])
	_extend_edges(wet)
	return _shifted({
		"water": wet, "rocks": rocks, "houses": houses, "garages": garages,
		"roads": roads, "oneways": oneways, "bridges": bridges,
	})


## Continues water and pre-built main roads that touch the edge of the town through the free margin around it.
func _extend_edges(wet: Array) -> void:
	for x in COLS:
		if occ[_i(x, 0)] == 1:
			wet.append([x, -D.MARGIN, 1, D.MARGIN])
		if occ[_i(x, ROWS - 1)] == 1:
			wet.append([x, ROWS, 1, D.MARGIN])
	for y in ROWS:
		for side in 2:
			var ex: int = 0 if side == 0 else COLS - 1
			var i := _i(ex, y)
			var is_bridge := bridges.has([ex, y])
			for k in D.MARGIN:
				var mx: int = -1 - k if side == 0 else COLS + k
				if occ[i] == 1:
					wet.append([mx, y, 1, 1])
				elif is_bridge:
					wet.append([mx, y, 1, 1])
					bridges.append([mx, y])
				elif _road_cells.has(i) and int(_road_cells[i]) == 2:
					roads.append([mx, y, 2])
	# round the corners of the margin where the water leaves the town at a corner
	for cx in 2:
		for cy in 2:
			var ix: int = 0 if cx == 0 else COLS - 1
			var iy: int = 0 if cy == 0 else ROWS - 1
			if occ[_i(ix, iy)] == 1:
				wet.append([-D.MARGIN if cx == 0 else COLS, -D.MARGIN if cy == 0 else ROWS, D.MARGIN, D.MARGIN])


## Moves every generated coordinate (x, y are always the first two numbers) to the area's place in the world.
func _shifted(m: Dictionary) -> Dictionary:
	if _ox == 0 and _oy == 0:
		return m
	for k in m:
		var arr: Array = m[k]
		for j in arr.size():
			var e: Array = arr[j]
			if str(k) == "garages":
				e[1] = int(e[1]) + _ox
				e[2] = int(e[2]) + _oy
			else:
				e[0] = int(e[0]) + _ox
				e[1] = int(e[1]) + _oy
	return m


func _sx(v: float) -> int:      # scale a column constant written for the 32-wide map
	return int(round(v * float(COLS) / 32.0))


func _sy(v: float) -> int:
	return int(round(v * float(ROWS) / 16.0))


# ---------------------------------------------------------------- water
func _make_water(style: String, w: int) -> void:
	match style:
		"v":
			var base := rng.randi_range(_sx(12), _sx(19))
			var amp := rng.randf_range(0.8, 2.2)
			var ph := rng.randf() * TAU
			for y in ROWS:
				var xc := base + int(round(amp * sin(float(y) * 0.5 + ph)))
				for k in w:
					_wet(xc + k, y)
		"h":
			var base := rng.randi_range(_sy(6), _sy(9))
			var amp := rng.randf_range(0.8, 2.0)
			var ph := rng.randf() * TAU
			for x in COLS:
				var yc := base + int(round(amp * sin(float(x) * 0.35 + ph)))
				for k in w:
					_wet(x, yc + k)
		"diag":
			var flip := rng.randf() < 0.5
			var y0 := rng.randf_range(1.0, 4.0)
			for x in COLS:
				var yy := y0 + float(x) * 0.34
				var xx := COLS - 1 - x if flip else x
				for k in w:
					_wet(xx, int(yy) + k)
		"lake":
			_ellipse(rng.randi_range(_sx(12), _sx(20)), rng.randi_range(_sy(5), _sy(10)), rng.randf_range(3.0, 5.0) * float(COLS) / 32.0, rng.randf_range(2.2, 3.6) * float(ROWS) / 16.0)
		"lakes":
			var kx := float(COLS) / 32.0
			var ky := float(ROWS) / 16.0
			_ellipse(rng.randi_range(_sx(9), _sx(13)), rng.randi_range(_sy(3), _sy(5)), rng.randf_range(2.2, 3.2) * kx, rng.randf_range(1.6, 2.4) * ky)
			_ellipse(rng.randi_range(_sx(19), _sx(25)), rng.randi_range(_sy(10), _sy(13)), rng.randf_range(2.6, 3.8) * kx, rng.randf_range(1.8, 2.6) * ky)
		"moat":
			var cx := rng.randi_range(_sx(14), _sx(18))
			var cy := rng.randi_range(_sy(6), _sy(9))
			var mx := float(COLS) / 32.0
			var my := float(ROWS) / 16.0
			_ellipse(cx, cy, 6.5 * mx, 4.5 * my)
			# carve the middle back to land (island)
			for y in ROWS:
				for x in COLS:
					var dx := (float(x) - cx) / (3.8 * mx)
					var dy := (float(y) - cy) / (2.4 * my)
					if dx * dx + dy * dy < 1.0 and occ[_i(x, y)] == 1:
						occ[_i(x, y)] = 0


func _wet(x: int, y: int) -> void:
	if x >= 0 and x < COLS and y >= 0 and y < ROWS:
		occ[_i(x, y)] = 1


func _ellipse(cx: int, cy: int, rx: float, ry: float) -> void:
	for y in ROWS:
		for x in COLS:
			var dx := (float(x) - cx) / rx
			var dy := (float(y) - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_wet(x, y)


func _rects() -> Array:
	var out: Array = []
	for y in ROWS:
		var x := 0
		while x < COLS:
			if occ[_i(x, y)] == 1:
				var x2 := x
				while x2 + 1 < COLS and occ[_i(x2 + 1, y)] == 1:
					x2 += 1
				out.append([x, y, x2 - x + 1, 1])
				x = x2 + 1
			else:
				x += 1
	return out


# ---------------------------------------------------------------- pre-built roads
func _add_road(x: int, y: int, k: int) -> void:
	if not _free(x, y):
		return
	occ[_i(x, y)] = 2
	roads.append([x, y, k])
	_road_cells[_i(x, y)] = k


func _make_highway() -> void:
	var yh := rng.randi_range(_sy(6), _sy(9))
	var x := 0
	while x < COLS:
		if occ[_i(x, yh)] == 1:
			# water on the highway line: add a fixed bridge
			occ[_i(x, yh)] = 2
			bridges.append([x, yh])
			_road_cells[_i(x, yh)] = 1
		else:
			_add_road(x, yh, 2)
		x += 1


func _make_oldtown() -> void:
	var ya := rng.randi_range(maxi(_sy(3), 2), maxi(_sy(5), 3))
	var yb := rng.randi_range(mini(_sy(10), ROWS - 4), mini(_sy(12), ROWS - 3))
	var xa := rng.randi_range(_sx(8), _sx(12))
	var xb := rng.randi_range(_sx(19), _sx(24))
	# a rectangular loop; the horizontals run one way each, the verticals are two-way
	for x in range(xa, xb + 1):
		_add_road(x, ya, 1)
		_add_road(x, yb, 1)
	for y in range(ya, yb + 1):
		_add_road(xa, y, 1)
		_add_road(xb, y, 1)
	# one-way arrows on straight cells only (never on corners / junctions)
	for x in range(xa + 1, xb):
		if _road_cells.has(_i(x, ya)):
			oneways.append([x, ya, 0])
		if _road_cells.has(_i(x, yb)):
			oneways.append([x, yb, 1])
	# a short two-way spur through the middle
	var ym := (ya + yb) / 2
	for x in range(xa, xb + 1):
		if x % 2 == 0 or true:
			_add_road(x, ym, 1)
	# the spur crosses the verticals: remove arrows there (none on verticals) and keep the loop simple


# ---------------------------------------------------------------- placement helpers
func _near_building(x: int, y: int, d: int) -> bool:
	for b in houses:
		if absi(b[0] - x) <= d and absi(b[1] - y) <= d:
			return true
	for b in garages:
		if x >= b[1] - d and x <= b[1] + 1 + d and y >= b[2] - d and y <= b[2] + 1 + d:
			return true
	return false


func _road_adjacent(x: int, y: int, size: int) -> bool:
	for yy in range(y - 1, y + size + 1):
		for xx in range(x - 1, x + size + 1):
			var inside: bool = xx >= x and xx < x + size and yy >= y and yy < y + size
			if inside or (xx < x or xx >= x + size) and (yy < y or yy >= y + size):
				continue
			if _road_cells.has(_i(xx, yy)) and xx >= 0 and yy >= 0 and xx < COLS and yy < ROWS:
				return true
	return false


func _doors_ok(x: int, y: int, size: int) -> bool:
	# at least two land cells around the building that are not blocked
	var n := 0
	for yy in range(y - 1, y + size + 1):
		for xx in range(x - 1, x + size + 1):
			var inside: bool = xx >= x and xx < x + size and yy >= y and yy < y + size
			var corner: bool = (xx < x or xx >= x + size) and (yy < y or yy >= y + size)
			if inside or corner:
				continue
			if xx >= 0 and yy >= 0 and xx < COLS and yy < ROWS and occ[_i(xx, yy)] != 1 and (occ[_i(xx, yy)] == 0 or _road_cells.has(_i(xx, yy))):
				n += 1
	return n >= 2


func _label_land() -> void:
	_label.resize(COLS * ROWS)
	_label.fill(-2)
	var sizes := {}
	var next := 0
	for i0 in COLS * ROWS:
		if _label[i0] != -2:
			continue
		if occ[i0] == 1:
			_label[i0] = -1
			continue
		var stack: Array = [i0]
		_label[i0] = next
		var n := 0
		while not stack.is_empty():
			var c: int = stack.pop_back()
			n += 1
			var cx := c % COLS
			var cy := c / COLS
			for d in 4:
				var nx: int = cx + [1, -1, 0, 0][d]
				var ny: int = cy + [0, 0, 1, -1][d]
				if nx < 0 or ny < 0 or nx >= COLS or ny >= ROWS:
					continue
				var ni := _i(nx, ny)
				if _label[ni] == -2 and occ[ni] != 1:
					_label[ni] = next
					stack.append(ni)
		sizes[next] = n
		next += 1
	var ids: Array = sizes.keys()
	ids.sort_custom(func(a, b): return sizes[a] > sizes[b])
	_big = []
	for id in ids:
		if sizes[id] >= 60 and _big.size() < 2:
			_big.append(id)


func _find_spot(size: int, gap: int, want_road: bool, xmin: int, xmax: int, comp: int = -1) -> Vector2i:
	for _t in 300:
		var x := rng.randi_range(maxi(1, xmin), mini(COLS - 1 - size, xmax))
		var y := rng.randi_range(1, ROWS - 1 - size)
		var ok := true
		for yy in range(y, y + size):
			for xx in range(x, x + size):
				if not _free(xx, yy):
					ok = false
		if not ok:
			continue
		if comp >= 0 and _label[_i(x, y)] != comp:
			continue
		# keep clear of other buildings (room for roads)
		var clear := true
		for b in houses:
			if x - gap < b[0] and b[0] < x + size + gap and y - gap < b[1] and b[1] < y + size + gap:
				clear = false
		for b in garages:
			if x - gap - 1 < b[1] and b[1] < x + size + gap and y - gap - 1 < b[2] and b[2] < y + size + gap:
				clear = false
		if not clear:
			continue
		if not _doors_ok(x, y, size):
			continue
		if want_road and not _road_adjacent(x, y, size):
			continue
		return Vector2i(x, y)
	return Vector2i(-1, -1)


func _reserve(x: int, y: int, w: int, h: int) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			occ[_i(xx, yy)] = 2
