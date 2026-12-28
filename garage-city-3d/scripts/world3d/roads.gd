extends Node3D
## Streets, avenues, pavements, markings and bridges. The network is cut into blocks; only blocks that changed are made again.
## A cell is 8 x 8 m: a carriageway of 6 m and a metre of pavement on each side. Every cell is put together from four corners,
## and every corner only looks at the two arms beside it, so bends, junctions and dead ends fit together by themselves.

const W3 = preload("res://scripts/world3d/w3.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const CELL := W3.CELL
const H := 4.0
const BLOCK := 5
const COLS := W3.COLS
const ROWS := W3.ROWS
const HALF := {1: 3.0, 2: 3.45}
const OVER := 3.15               # height of a deck over another road
const THICK := 0.45

enum { TAR, WALK, KERB, LINE, YELLOW, CONC, STEEL, N_SURF }

var sim
var theme := "meadow"
var decks := {}                  # cell -> {run, at (distance of the cell's middle along the run), axis}: cells on or before a bridge
var _blocks := {}                # block -> {mi, hash}
var _ver := -1
var _look := []
var _buf: Array[Buf] = []


class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()


class Run:
	var axis := 0
	var length := 0.0
	var up := 8.0                # metres of ramp at either end
	var down := 8.0
	var top := 1.0
	func h(s: float) -> float:
		if s <= 0.0 or s >= length:
			return 0.0
		return top * smoothstep(0.0, up, s) * smoothstep(0.0, down, length - s)


func setup(s, theme_name: String) -> void:
	sim = s
	theme = theme_name
	var walk: Color = {"meadow": Color(1, 1, 1), "autumn": Color(1.0, 0.96, 0.9), "oldtown": Color(0.95, 0.86, 0.74), "desert": Color(1.02, 0.92, 0.76), "snow": Color(0.92, 0.95, 1.0)}[theme]
	_look = [Mats.surface("asphalt", Color(1, 1, 1)), Mats.surface("paving", walk), Mats.surface("concrete", Color(0.86, 0.85, 0.82)), _line(Color(0.88, 0.88, 0.85)), _line(Color(0.92, 0.62, 0.10)), Mats.surface("concrete", Color(0.80, 0.79, 0.76)), Mats.of("steel")]
	(_look[0] as ShaderMaterial).set_shader_parameter("no_snow", 0.45)


func _line(c: Color) -> Material:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/line.gdshader")
	m.set_shader_parameter("tint", c)
	return m


# ------------------------------------------------------------------ what connects to what
func arm(i: int, d: int) -> bool:
	var n: int = sim.step_cell(i, d)
	if n < 0 or sim.road[n] == 0:
		return false
	return true


func arms(i: int) -> Array:
	return [arm(i, 0), arm(i, 1), arm(i, 2), arm(i, 3)]


func _straight(i: int, axis: int) -> bool:
	if sim.road[i] == 0 or sim.ctrl[i] != 0 or sim.rail[i] != 0:
		return false
	for d in 4:
		if d >> 1 != axis and arm(i, d):
			return false
	return true


## The other road of a cell with a bridge: is there one underneath?
func under(i: int) -> bool:
	return sim.ctrl[i] == 3 and sim.bridge_axis_ok(i, 1 - sim.bridge_axis(i))


func _find_decks() -> void:
	decks.clear()
	for i in sim.NCELLS:
		if sim.road[i] == 0 or sim.ctrl[i] != 3 or decks.has(i):
			continue
		var ax: int = sim.bridge_axis(i)
		var cells: Array = [i]
		for d in [ax * 2, ax * 2 + 1]:                     # the whole bridge
			var n: int = sim.step_cell(i, d)
			while n >= 0 and sim.road[n] > 0 and sim.ctrl[n] == 3 and sim.bridge_axis(n) == ax:
				if d % 2 == 0:
					cells.append(n)
				else:
					cells.push_front(n)
				n = sim.step_cell(n, d)
		var r := Run.new()
		r.axis = ax
		var high := false
		for c in cells:
			high = high or under(c)
		var ends := [0, 0]
		for k in 2:                                        # and the straight road before it that carries the ramp
			var d: int = ax * 2 + (1 - k)
			var n: int = sim.step_cell(cells[0] if k == 0 else cells[-1], d)
			while n >= 0 and ends[k] < (2 if high else 1) and _straight(n, ax) and not decks.has(n):
				if k == 0:
					cells.push_front(n)
				else:
					cells.append(n)
				ends[k] += 1
				n = sim.step_cell(n, d)
		r.length = cells.size() * CELL
		var free: bool = cells.size() - ends[0] - ends[1] >= 2
		r.up = maxf(ends[0] * CELL, 1.0) + (0.6 if high else 3.0) if ends[0] > 0 else (7.0 if free else 3.2)
		r.down = maxf(ends[1] * CELL, 1.0) + (0.6 if high else 3.0) if ends[1] > 0 else (7.0 if free else 3.2)
		r.top = OVER if high else clampf(0.7 + 0.28 * cells.size(), 0.9, 2.3)
		if not high and ends[0] == 0 and ends[1] == 0 and not free:
			r.top = 0.35
		for k in cells.size():
			decks[cells[k]] = {"run": r, "at": (k + 0.5) * CELL, "axis": ax, "bridge": sim.ctrl[cells[k]] == 3}


## Height of the road surface at a place on the map (pixels) for something that moves along `axis`.
func height_at(v: Vector2, axis: int) -> float:
	var i := int(v.y / 38.0) * COLS + int(v.x / 38.0)
	var d = decks.get(i)
	if d == null:
		return W3.ROAD_Y
	if d["axis"] != axis and d["bridge"]:
		return W3.ROAD_Y                  # the road underneath
	var q: float = fposmod(v.x if d["axis"] == 0 else v.y, 38.0) * W3.K - H
	return W3.ROAD_Y + (d["run"] as Run).h(float(d["at"]) + q)


func is_deck(i: int) -> bool:
	return decks.has(i)


# ------------------------------------------------------------------ building the blocks
func update() -> void:
	if sim.net_ver == _ver:
		return
	_ver = sim.net_ver
	_find_decks()
	for by in range(0, ROWS, BLOCK):
		for bx in range(0, COLS, BLOCK):
			var key := by * 100 + bx
			var h := 0
			var any := false
			for y in range(by, mini(by + BLOCK, ROWS)):
				for x in range(bx, mini(bx + BLOCK, COLS)):
					var i := y * COLS + x
					if sim.road[i] == 0:
						continue
					any = true
					var dk = decks.get(i)
					h = hash([h, i, sim.road[i], sim.ctrl[i], sim.oneway[i], sim.rail[i], arms(i), _near(i), [] if dk == null else [dk["at"], dk["run"].top, dk["run"].length, dk["run"].up, dk["run"].down]])
			if not any:
				if _blocks.has(key):
					_blocks[key]["mi"].queue_free()
					_blocks.erase(key)
				continue
			if _blocks.has(key) and _blocks[key]["hash"] == h:
				continue
			if not _blocks.has(key):
				var mi := MeshInstance3D.new()
				add_child(mi)
				_blocks[key] = {"mi": mi}
			_blocks[key]["hash"] = h
			_blocks[key]["mi"].mesh = _block(bx, by)


## What a cell has to know about its neighbours: their kind and whether they are junctions.
func _near(i: int) -> Array:
	var out := []
	for d in 4:
		var n: int = sim.step_cell(i, d)
		out.append(0 if n < 0 or sim.road[n] == 0 else sim.road[n] + 10 * sim.ctrl[n] + 100 * sim.nbr_count(n))
	return out


func _block(bx: int, by: int) -> ArrayMesh:
	_buf.clear()
	for k in N_SURF:
		_buf.append(Buf.new())
	for y in range(by, mini(by + BLOCK, ROWS)):
		for x in range(bx, mini(bx + BLOCK, COLS)):
			var i := y * COLS + x
			if sim.road[i] > 0:
				_cell(i)
	var me := ArrayMesh.new()
	for k in N_SURF:
		if _buf[k].v.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _buf[k].v
		arr[Mesh.ARRAY_NORMAL] = _buf[k].n
		arr[Mesh.ARRAY_TEX_UV] = _buf[k].u
		var tan := PackedFloat32Array()
		tan.resize(_buf[k].v.size() * 4)
		for q in _buf[k].v.size():
			tan[q * 4] = 1.0
			tan[q * 4 + 3] = 1.0
		arr[Mesh.ARRAY_TANGENT] = tan
		me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		me.surface_set_material(me.get_surface_count() - 1, _look[k])
	return me


func _tri(s: int, a: Vector3, b: Vector3, c: Vector3, ua := Vector2.INF, ub := Vector2.INF, uc := Vector2.INF) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-9:
		return
	n = n.normalized()
	_buf[s].v.append_array([a, b, c])
	_buf[s].n.append_array([n, n, n])
	if ua == Vector2.INF:
		if absf(n.y) > 0.6:
			ua = Vector2(a.x, a.z)
			ub = Vector2(b.x, b.z)
			uc = Vector2(c.x, c.z)
		else:
			ua = Vector2(a.x + a.z, -a.y)
			ub = Vector2(b.x + b.z, -b.y)
			uc = Vector2(c.x + c.z, -c.y)
	_buf[s].u.append_array([ua, ub, uc])


func _quad(s: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(s, a, b, c)
	_tri(s, a, c, d)


## A flat quad that always looks up, whatever the order of its corners.
func _top(s: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if (c - a).cross(b - a).y + (d - a).cross(c - a).y < 0.0:
		_quad(s, a, d, c, b)
	else:
		_quad(s, a, b, c, d)


## A standing quad from the line a-b at height y0 up to y1 that looks along `out`.
func _side(s: int, a: Vector3, b: Vector3, y0: float, y1: float, out: Vector3) -> void:
	var p := [Vector3(a.x, y0, a.z), Vector3(b.x, y0, b.z), Vector3(b.x, y1, b.z), Vector3(a.x, y1, a.z)]
	if (p[2] - p[0]).cross(p[1] - p[0]).dot(out) < 0.0:
		_quad(s, p[0], p[3], p[2], p[1])
	else:
		_quad(s, p[0], p[1], p[2], p[3])


func _half(i: int, d: int) -> float:
	var own: float = HALF[sim.road[i]]
	if sim.ctrl[i] == 2:
		own = 3.45
	var n: int = sim.step_cell(i, d)
	if n < 0 or sim.road[n] == 0:
		return own
	return minf(own, HALF[sim.road[n]])


func _cell(i: int) -> void:
	var c := W3.cell(i)
	var a := arms(i)
	if decks.has(i):
		var dk: Dictionary = decks[i]
		_deck(i, c, dk)
		if dk["bridge"] and under(i):
			var ax: int = 1 - dk["axis"]
			var low := [false, false, false, false]
			low[ax * 2] = a[ax * 2]
			low[ax * 2 + 1] = a[ax * 2 + 1]
			if sim.terrain[i] == 1:
				_slab(c, ax)
			_flat(i, c, low, false)
		return
	_flat(i, c, a, true)


## A cell on the ground.
func _flat(i: int, c: Vector3, a: Array, marks: bool) -> void:
	var y := W3.ROAD_Y
	_top(TAR, c + Vector3(-H, y, -H), c + Vector3(H, y, -H), c + Vector3(H, y, H), c + Vector3(-H, y, H))
	for sx in [1, -1]:
		for sz in [1, -1]:
			var dx: int = 0 if sx > 0 else 1
			var dz: int = 2 if sz > 0 else 3
			_corner(i, c, sx, sz, a[dx], a[dz], _half(i, dx), _half(i, dz))
	if marks:
		_marks(i, c, a)
	else:
		for d in 4:
			if a[d]:
				_dashes(c, d, 0.0, H, 0.0)


## One quarter of a cell: the edge of the carriageway from arm to arm, kerb and pavement behind it.
func _corner(i: int, c: Vector3, sx: int, sz: int, ax: bool, az: bool, hx: float, hz: float) -> void:
	var own: float = 3.45 if sim.ctrl[i] == 2 else HALF[sim.road[i]]
	var inner := PackedVector2Array()       # edge of the carriageway, from the x arm to the z arm
	var outer := PackedVector2Array()       # the matching points on the edge of the cell
	if ax and az:
		var r := H - own + (0.9 if _bend(i) else 0.0)
		var cx := own + r
		if cx >= H - 0.02:
			inner.append(Vector2(H, hx))
			outer.append(Vector2(H, H))
			r = H - own
			cx = H
		for k in 7:
			var t := PI * 0.5 * k / 6.0
			var p := Vector2(cx - sin(t) * r, cx - cos(t) * r)
			if r > H - own - 0.001:
				p = Vector2(minf(p.x, H), minf(p.y, H))
			inner.append(p)
			outer.append(Vector2(H, H))
		inner.append(Vector2(hz, H))
		outer.append(Vector2(H, H))
		# the arc begins and ends on the width of the neighbours
		inner[0].y = hx
		inner[inner.size() - 1].x = hz
	elif ax:
		inner = PackedVector2Array([Vector2(H, hx), Vector2(H - 1.6, own), Vector2(0, own)])
		outer = PackedVector2Array([Vector2(H, H), Vector2(H - 1.6, H), Vector2(0, H)])
	elif az:
		inner = PackedVector2Array([Vector2(0, own), Vector2(0, own)])
		outer = inner.duplicate()
		inner = PackedVector2Array([Vector2(own, 0), Vector2(own, H - 1.6), Vector2(hz, H)])
		outer = PackedVector2Array([Vector2(H, 0), Vector2(H, H - 1.6), Vector2(H, H)])
	else:
		for k in 9:
			var t := PI * 0.5 * k / 8.0
			var d := Vector2(cos(t), sin(t))
			inner.append(d * own)
			outer.append(d * (H / maxf(d.x, d.y)))
	var y0 := W3.ROAD_Y
	var y1 := W3.WALK_Y
	var s := Vector3(sx, 0, sz)
	for k in inner.size() - 1:
		var a := c + Vector3(inner[k].x, y1, inner[k].y) * s + Vector3(0, y1, 0) * 0.0
		var b := c + Vector3(inner[k + 1].x, y1, inner[k + 1].y) * s
		a.y = y1
		b.y = y1
		var oa := c + Vector3(outer[k].x, 0, outer[k].y) * s
		var ob := c + Vector3(outer[k + 1].x, 0, outer[k + 1].y) * s
		oa.y = y1
		ob.y = y1
		if a.distance_squared_to(b) < 1e-6:
			continue
		var mid := (a + b) * 0.5
		var inw := Vector3(c.x - mid.x, 0, c.z - mid.z)
		_side(KERB, a, b, y0 - 0.02, y1, inw)
		var ka := a.move_toward(oa, minf(0.2, a.distance_to(oa) * 0.6))
		var kb := b.move_toward(ob, minf(0.2, b.distance_to(ob) * 0.6))
		_top(KERB, a, b, kb, ka)
		_top(WALK, ka, kb, ob, oa)
	# the outer edge down to the ground, where nothing joins
	for q in [[0 if sx > 0 else 1, Vector2(H, 0), Vector2(H, H), Vector3(sx, 0, 0)], [2 if sz > 0 else 3, Vector2(0, H), Vector2(H, H), Vector3(0, 0, sz)]]:
		var n: int = sim.step_cell(i, q[0])
		if n >= 0 and sim.road[n] > 0 and not decks.has(n):
			continue
		var p0 := c + Vector3(q[1].x, 0, q[1].y) * s
		var p1 := c + Vector3(q[2].x, 0, q[2].y) * s
		_side(KERB, p0, p1, -0.5, y1, q[3])


func _bend(i: int) -> bool:
	var a := arms(i)
	return int(a[0]) + int(a[1]) == 1 and int(a[2]) + int(a[3]) == 1


# ------------------------------------------------------------------ paint on the road
func _rect(s: int, c: Vector3, d: int, from: float, to: float, side0: float, side1: float, y := W3.ROAD_Y + 0.006) -> void:
	var f := W3.dir3(d)
	var r := Vector3(-f.z, 0, f.x)
	var o := Vector3(c.x, y, c.z)
	_top(s, o + f * from + r * side0, o + f * to + r * side0, o + f * to + r * side1, o + f * from + r * side1)


func _dashes(c: Vector3, d: int, from: float, to: float, off: float) -> void:
	var s := ceilf((from - 0.5) / 2.0) * 2.0 + 0.5
	while s < to:
		_rect(LINE, c, d, maxf(s, from), minf(s + 1.0, to), off - 0.06, off + 0.06)
		s += 2.0


func _marks(i: int, c: Vector3, a: Array) -> void:
	var n := 0
	for q in a:
		n += int(q)
	var ow: int = sim.oneway[i]
	var cross: bool = n >= 3
	var wide: bool = sim.road[i] == 2
	if sim.rail[i] > 0:
		for d in 4:
			if a[d]:
				_rect(LINE, c, d, 3.55, 3.85, 0.1, HALF[sim.road[i]] - 0.15) if false else null
		return
	if ow > 0 and not cross:
		_arrow(c, ow - 1)
	for d in 4:
		if not a[d]:
			continue
		var m: int = sim.step_cell(i, d)
		var hw: float = _half(i, d)
		var next_cross: bool = not cross and sim.nbr_count(m) >= 3 and sim.ctrl[m] != 3
		if cross or _bend(i):
			if cross and sim.ctrl[i] == 0 and n == 4:
				continue
			if _bend(i):
				continue
			continue
		var end := H
		if next_cross:
			end = 0.2
			if sim.ctrl[m] == 1:                       # zebra crossing and stop line before a signal
				var x := -hw + 0.35
				while x < hw - 0.3:
					_rect(LINE, c, d, 2.1, 3.7, x, x + 0.42)
					x += 0.84
				_rect(LINE, c, d, 1.35, 1.65, 0.12, hw - 0.12)
			elif sim.ctrl[m] == 2:
				var x := 0.15
				while x < hw - 0.3:
					_rect(LINE, c, d, 3.55, 3.85, x, x + 0.4)
					x += 0.75
			else:
				_rect(LINE, c, d, 3.45, 3.75, 0.12, hw - 0.12)
			end = 1.2 if sim.ctrl[m] == 1 else 3.3
		if ow == 0:
			if wide:
				_rect(YELLOW, c, d, 0.0, end, 0.08, 0.18)
				_rect(YELLOW, c, d, 0.0, end, -0.18, -0.08)
			else:
				_dashes(c, d, 0.0, end, 0.0)
		if wide:
			for s in [-1.0, 1.0]:
				_rect(LINE, c, d, 0.0, end, s * (hw - 0.28), s * (hw - 0.16))


func _arrow(c: Vector3, d: int) -> void:
	for off in [-1.35, 1.35]:
		_rect(LINE, c, d, -1.6, 0.4, off - 0.11, off + 0.11)
		var f := W3.dir3(d)
		var r := Vector3(-f.z, 0, f.x)
		var o: Vector3 = Vector3(c.x, W3.ROAD_Y + 0.006, c.z) + r * off
		_top(LINE, o + f * 0.4 - r * 0.48, o + f * 1.7, o + f * 1.7, o + f * 0.4 + r * 0.48)


# ------------------------------------------------------------------ bridges
## One cell of a bridge or of the ramp in front of it.
func _deck(i: int, c: Vector3, dk: Dictionary) -> void:
	var run: Run = dk["run"]
	var ax: int = dk["axis"]
	var at: float = dk["at"]
	var f := Vector3(1, 0, 0) if ax == 0 else Vector3(0, 0, 1)
	var r := Vector3(-f.z, 0, f.x)
	var water: bool = sim.terrain[i] == 1
	var bridge: bool = dk["bridge"]
	var wide: bool = sim.road[i] == 2
	var hw: float = HALF[2 if wide else 1]
	var n := 8
	var on_top: bool = bridge
	for k in n:
		var s0 := -H + CELL * k / n
		var s1 := -H + CELL * (k + 1) / n
		var h0 := run.h(at + s0) + W3.ROAD_Y
		var h1 := run.h(at + s1) + W3.ROAD_Y
		var p := func(s: float, o: float, y: float) -> Vector3: return Vector3(c.x, y, c.z) + f * s + r * o
		_top(TAR, p.call(s0, -hw, h0), p.call(s1, -hw, h1), p.call(s1, hw, h1), p.call(s0, hw, h0))
		for q in [-1.0, 1.0]:
			var w0: float = h0 + 0.13
			var w1: float = h1 + 0.13
			_wall(KERB, p.call(s0, q * hw, h0), p.call(s1, q * hw, h1), p.call(s1, q * hw, w1), p.call(s0, q * hw, w0), r * -q)
			_top(WALK, p.call(s0, q * hw, w0), p.call(s1, q * hw, w1), p.call(s1, q * 3.86, w1), p.call(s0, q * 3.86, w0))
			# the edge beam with the railing, and what holds the deck
			var e0: float = h0 + 0.22
			var e1: float = h1 + 0.22
			_top(CONC, p.call(s0, q * 3.82, e0), p.call(s1, q * 3.82, e1), p.call(s1, q * 4.04, e1), p.call(s0, q * 4.04, e0))
			_wall(CONC, p.call(s0, q * 3.82, w0), p.call(s1, q * 3.82, w1), p.call(s1, q * 3.82, e1), p.call(s0, q * 3.82, e0), r * -q)
			var b0: float = h0 - THICK if on_top else -0.4
			var b1: float = h1 - THICK if on_top else -0.4
			_wall(CONC, p.call(s0, q * 4.04, b0), p.call(s1, q * 4.04, b1), p.call(s1, q * 4.04, e1), p.call(s0, q * 4.04, e0), r * q)
			if bridge or (h0 + h1) * 0.5 > 0.55:
				for hh in [0.38, 0.86]:
					_beam(p.call(s0, q * 3.93, e0 + hh), p.call(s1, q * 3.93, e1 + hh), 0.07 if hh > 0.5 else 0.045)
				if k % 2 == 0:
					_post(p.call(s0, q * 3.93, e0), 0.88, 0.08)
		if on_top:
			_quad(CONC, p.call(s0, -4.04, h0 - THICK), p.call(s0, 4.04, h0 - THICK), p.call(s1, 4.04, h1 - THICK), p.call(s1, -4.04, h1 - THICK))
			_quad(CONC, p.call(s1, -4.04, h1 - THICK), p.call(s1, 4.04, h1 - THICK), p.call(s0, 4.04, h0 - THICK), p.call(s0, -4.04, h0 - THICK))
		# paint
		var y0 := h0 + 0.008
		var y1 := h1 + 0.008
		if wide:
			for o in [-0.13, 0.13]:
				_top(YELLOW, p.call(s0, o - 0.05, y0), p.call(s1, o - 0.05, y1), p.call(s1, o + 0.05, y1), p.call(s0, o + 0.05, y0))
		elif sim.oneway[i] == 0 and k % 2 == 0:
			_top(LINE, p.call(s0, -0.06, y0), p.call(s1, -0.06, y1), p.call(s1, 0.06, y1), p.call(s0, 0.06, y0))
	if not bridge:
		return
	# piers: in the water under every cell, beside the lower road otherwise
	var low := -3.0 if water else -0.2
	for s in ([0.0] if water and not under(i) else [-3.72, 3.72]):
		var top: float = run.h(at + s) + W3.ROAD_Y - THICK
		var o: Vector3 = Vector3(c.x, 0, c.z) + f * s
		for q in [-2.6, 2.6]:
			_block3(o + r * q, 0.34, 0.34, low, top - 0.3, f, r)
		_block3(o, 0.42, 3.6, top - 0.42, top + 0.02, f, r)


## The low bridge of a water cell where two bridges cross.
func _slab(c: Vector3, ax: int) -> void:
	var f := Vector3(1, 0, 0) if ax == 0 else Vector3(0, 0, 1)
	var r := Vector3(-f.z, 0, f.x)
	_block3(Vector3(c.x, 0, c.z), H, H - 0.02, -0.5, 0.02, f, r)


func _wall(s: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	if (c - a).cross(b - a).dot(out) < 0.0:
		_quad(s, a, d, c, b)
	else:
		_quad(s, a, b, c, d)


func _block3(o: Vector3, sf: float, sr: float, y0: float, y1: float, f: Vector3, r: Vector3) -> void:
	for q in [-1.0, 1.0]:
		_side(CONC, o + f * sf * q - r * sr, o + f * sf * q + r * sr, y0, y1, f * q)
		_side(CONC, o + r * sr * q - f * sf, o + r * sr * q + f * sf, y0, y1, r * q)
	o.y = y1
	_top(CONC, o - f * sf - r * sr, o + f * sf - r * sr, o + f * sf + r * sr, o - f * sf + r * sr)


func _beam(a: Vector3, b: Vector3, w: float) -> void:
	var d := (b - a).normalized()
	var r := d.cross(Vector3.UP).normalized() * w * 0.5
	var u := Vector3.UP * w * 0.5
	_quad(STEEL, a - r + u, b - r + u, b + r + u, a + r + u) if (b - r - a + r).cross(a + r - a + r).y < 0.0 else _quad(STEEL, a + r + u, b + r + u, b - r + u, a - r + u)
	_wall(STEEL, a + r - u, b + r - u, b + r + u, a + r + u, r)
	_wall(STEEL, a - r - u, b - r - u, b - r + u, a - r + u, -r)


func _post(o: Vector3, h: float, w: float) -> void:
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var r := Vector3(-d.z, 0, d.x) * w * 0.5
		var q: Vector3 = o + d * w * 0.5
		_side(STEEL, q - r, q + r, o.y, o.y + h, d)
