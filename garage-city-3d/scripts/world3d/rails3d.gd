extends Node3D
## Tram tracks: ballast, sleepers, rails, crossovers, overhead wire, masts, stations and level crossings.

const W3 = preload("res://scripts/world3d/w3.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const Models = preload("res://scripts/world3d/models.gd")
const Tram = preload("res://scripts/core/tram.gd")
const OFF := Tram.OFF * W3.K
const GAUGE := 0.72
const TOP := 0.075
const WIRE := 5.12
const H := 4.0

var sim
var _ver := -1
var _key := 0
var _mesh := MeshInstance3D.new()
var _more: Array = []
var lights: Array = []              # crossing lights: [crossing cell, position, left lamp, right lamp]
var _st: Array = []
var _on: Material
var _off: Material


func setup(s) -> void:
	sim = s
	add_child(_mesh)
	_on = Mats.glow(Color(1.0, 0.08, 0.04), 5.0)
	_off = Mats.plain(Color(0.16, 0.02, 0.02), 0.3)


func update(t: float) -> void:
	if sim.net_ver != _ver:
		_ver = sim.net_ver
		var k := hash([sim.rail, sim.stop, sim.radar]) ^ (hash(sim.road) if sim.rail.count(1) > 0 or sim.radar.count(1) > 0 else 0)
		if k != _key:
			_key = k
			_build()
	for l in lights:
		var on: bool = sim.tram.closed.has(l[0])
		var ph := int(t * 2.6) % 2
		l[1].material_override = _on if on and ph == 0 else _off
		l[2].material_override = _on if on and ph == 1 else _off


func _tool(m: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	return st


func _build() -> void:
	for n in _more:
		n.queue_free()
	_more.clear()
	lights.clear()
	_mesh.mesh = null
	var rail_st := _tool(Mats.of("rail"))
	var bed := _tool(Mats.surface("gravel", Color(0.82, 0.8, 0.78)))
	var wire := _tool(Mats.of("trim"))
	var sleepers: Array = []
	var masts: Array = []
	var any := false
	for i in sim.NCELLS:
		if sim.rail[i] == 0:
			continue
		any = true
		var c := W3.cell(i)
		var arms: Array = sim._arms(i, true, null)
		var road: bool = sim.road[i] > 0
		var ax: int = sim.rail_axis(i)
		if arms.size() == 2 and arms[0] >> 1 != arms[1] >> 1:           # a bend: arcs around the inner corner
			var k0 := c + (W3.dir3(arms[0]) + W3.dir3(arms[1])) * H
			var va := -W3.dir3(arms[1]) * H
			var vb := -W3.dir3(arms[0]) * H
			var ang := signf(va.cross(vb).y) * PI * 0.5
			for o in [-OFF, OFF]:
				_arc(bed, rail_st, wire, sleepers, k0, va.normalized(), H + o, ang)
		else:
			if ax < 0 or ax > 1:
				ax = 0
			var f := Vector3(1, 0, 0) if ax == 0 else Vector3(0, 0, 1)
			var r := Vector3(-f.z, 0, f.x)
			for o in [-OFF, OFF]:
				var m: Vector3 = c + r * o
				if not road:
					_strip(bed, m - f * H, m + f * H, r, 1.45, 0.025)
					for k in 11:
						sleepers.append(Transform3D(Basis(Vector3.UP, atan2(-f.z, f.x)), m + f * (-H + 0.36 + k * 0.727) - Vector3(0, 0.09, 0)))
				for g in [-GAUGE, GAUGE]:
					_rail(rail_st, m - f * H + r * g, m + f * H + r * g, r)
				_wire(wire, m - f * H, m + f * H, r)
			if arms.size() == 1 and not road:              # buffer stop at the end of the line
				var e: int = arms[0] ^ 1
				for o in [-OFF, OFF]:
					var b := Models.node("barrier")
					b.position = c + W3.dir3(e) * 3.7 + r * o
					b.rotation.y = atan2(-r.z, r.x)
					_keep(b)
			if not road and (i % W3.COLS + i / W3.COLS) % 3 == 0:
				masts.append(Transform3D(Basis(Vector3.UP, atan2(r.x, r.z)), c))
				masts.append(Transform3D(Basis(Vector3.UP, atan2(r.x, r.z) + PI), c))
		if road:
			for d in 4:
				var n: int = sim.step_cell(i, d)
				if n < 0 or sim.road[n] == 0:
					continue
				# on the right-hand side of the road that comes from there
				var to := W3.dir3(d)
				var right := Vector3(to.z, 0, -to.x)
				var at := W3.cell(n) - to * 3.4 + right * 3.5
				_light(i, at + Vector3(0, W3.WALK_Y, 0), to)
	if any:
		for l in sim.tram.lines:
			for pl in l.switches:
				for g in [-GAUGE, GAUGE]:
					for k in pl.size() - 1:
						var a := W3.p(pl[k])
						var b := W3.p(pl[k + 1])
						var s := (b - a).normalized()
						var r := Vector3(-s.z, 0, s.x)
						_rail(rail_st, a + r * g, b + r * g, r, 0.004)
		var me := ArrayMesh.new()
		for st in [bed, rail_st, wire]:
			st.generate_tangents()
			st.commit(me)
		_mesh.mesh = me
		_keep(Models.many("sleeper", sleepers, false))
		_keep(Models.many("tram_mast", masts))
	_stations()
	_cameras()


func _keep(n: Node3D) -> void:
	add_child(n)
	_more.append(n)


func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	var q := [a, b, c, d]
	if (c - a).cross(b - a).dot(n) < 0.0:
		q = [a, d, c, b]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_uv(Vector2(q[k].x, q[k].z))
		st.add_vertex(q[k])


func _strip(st: SurfaceTool, a: Vector3, b: Vector3, r: Vector3, w: float, y: float) -> void:
	var u := Vector3(0, y, 0)
	_face(st, a - r * w + u, b - r * w + u, b + r * w + u, a + r * w + u, Vector3.UP)


func _rail(st: SurfaceTool, a: Vector3, b: Vector3, r: Vector3, more := 0.0) -> void:
	var u := Vector3(0, TOP + more, 0)
	var w := r * 0.05
	_face(st, a - w + u, b - w + u, b + w + u, a + w + u, Vector3.UP)
	for s in [-1.0, 1.0]:
		_face(st, a + w * s, b + w * s, b + w * s + u, a + w * s + u, r * s)


func _wire(st: SurfaceTool, a: Vector3, b: Vector3, r: Vector3) -> void:
	var u := Vector3(0, WIRE, 0)
	var w := r * 0.014
	_face(st, a - w + u, b - w + u, b + w + u, a + w + u, Vector3.UP)
	_face(st, a - w + u, b - w + u, b + w + u, a + w + u, Vector3.DOWN)
	_face(st, a + u, b + u, b + u + Vector3(0, 0.028, 0), a + u + Vector3(0, 0.028, 0), r)
	_face(st, a + u, b + u, b + u + Vector3(0, 0.028, 0), a + u + Vector3(0, 0.028, 0), -r)


func _arc(bed: SurfaceTool, rail_st: SurfaceTool, wire: SurfaceTool, sleepers: Array, k0: Vector3, v0: Vector3, rad: float, ang: float) -> void:
	var n := 12
	for k in n:
		var a := v0.rotated(Vector3.UP, ang * k / n)
		var b := v0.rotated(Vector3.UP, ang * (k + 1) / n)
		var u := Vector3(0, 0.025, 0)
		_face(bed, k0 + a * maxf(rad - 1.45, 0.05) + u, k0 + b * maxf(rad - 1.45, 0.05) + u, k0 + b * (rad + 1.45) + u, k0 + a * (rad + 1.45) + u, Vector3.UP)
		var m := (a + b).normalized()
		for g in [-GAUGE, GAUGE]:
			_rail(rail_st, k0 + a * (rad + g), k0 + b * (rad + g), m)
		_wire(wire, k0 + a * rad, k0 + b * rad, m)
	var cnt := int(rad * PI * 0.5 / 0.75)
	for k in cnt:
		var a := v0.rotated(Vector3.UP, ang * (k + 0.5) / cnt)
		sleepers.append(Transform3D(Basis(Vector3.UP, atan2(-a.z, a.x) + PI * 0.5), k0 + a * rad - Vector3(0, 0.09, 0)))


func _light(crossing: int, at: Vector3, to: Vector3) -> void:
	var g := Models.node("crossing_light")
	g.position = at
	g.rotation.y = atan2(to.x, to.z)          # it looks at the cars that come
	_keep(g)
	var pair: Array = [crossing]
	for s in [-1.0, 1.0]:
		var b := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.085
		sp.height = 0.17
		sp.radial_segments = 10
		sp.rings = 5
		b.mesh = sp
		b.position = Vector3(0.0, 2.36 + s * 0.15, 0.07)
		g.add_child(b)
		pair.append(b)
	lights.append(pair)


## Platforms along the track; where several lie side by side only every second one has a shelter.
func _stations() -> void:
	for i in sim.NCELLS:
		if sim.stop[i] == 0:
			continue
		var g := station(int(sim.stop[i]) - 1, i % 2 == 0)
		g.position = W3.cell(i)
		_keep(g)


## `d`: the direction in which the track lies.
static func station(d: int, shelter: bool) -> Node3D:
	var g := Node3D.new()
	g.rotation.y = W3.face(d)
	var pave := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(7.9, 0.2, 5.6)
	pave.mesh = bm
	pave.material_override = Mats.surface("paving", Color(1, 1, 1))
	pave.position = Vector3(0, 0.02, -1.1)
	g.add_child(pave)
	var pf := Models.node("platform")
	pf.scale = Vector3(1.03, 1.0, 2.1)
	pf.position = Vector3(0, 0, 3.2)
	g.add_child(pf)
	var sh := Models.node("shelter")
	sh.position = Vector3(-0.6 if shelter else 0.8, 0.29, 2.5)
	g.add_child(sh)
	var sg := Models.node("stop_sign")
	sg.position = Vector3(3.2, 0.28, 3.0)
	g.add_child(sg)
	var be := Models.node("bench")
	be.position = Vector3(2.4, 0.12, -0.6)
	g.add_child(be)
	var bi := Models.node("bin")
	bi.position = Vector3(3.6, 0.12, -0.6)
	g.add_child(bi)
	for x in [-3.2, 0.0, 3.2]:
		var bu := Models.node("bush_0")
		bu.position = Vector3(x, 0.05, -3.2)
		g.add_child(bu)
	return g


func _cameras() -> void:
	for i in sim.NCELLS:
		if sim.radar[i] == 0:
			continue
		var g := Models.node("speedcam")
		var s: Array = camera_place(sim, i)
		g.position = s[0]
		g.rotation.y = s[1]
		_keep(g)


## Where the mast of a speed camera stands: beside the road, looking along it.
static func camera_place(sim, i: int) -> Array:
	var up: int = sim.step_cell(i, 3)
	var down: int = sim.step_cell(i, 2)
	var c := W3.cell(i, W3.WALK_Y)
	if (up >= 0 and sim.road[up] > 0) or (down >= 0 and sim.road[down] > 0):
		return [c + Vector3(3.5, 0, 2.6), PI * 0.5]
	return [c + Vector3(-2.6, 0, 3.5), 0.0]
