extends Node3D
## The land around and under the town: one mesh whose grid is fine in the town and gets coarser towards the hills, and the water.

const W3 = preload("res://scripts/world3d/w3.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const CELL := W3.CELL

## base picture, two tints it varies between, tint of a kept lawn, tile size, shore picture
const LOOK := {
	"meadow": ["grass", Color(1.05, 1.02, 0.9), Color(0.86, 1.02, 0.8), Color(1.12, 1.16, 0.95), 5.0, "sand", Color(0.13, 0.42, 0.42), Color(0.012, 0.10, 0.15)],
	"autumn": ["grass", Color(1.35, 1.02, 0.62), Color(1.02, 0.98, 0.66), Color(0.98, 1.14, 0.95), 5.0, "sand", Color(0.17, 0.38, 0.34), Color(0.02, 0.09, 0.11)],
	"oldtown": ["grass", Color(0.98, 0.98, 0.86), Color(0.86, 0.96, 0.82), Color(1.1, 1.14, 0.95), 5.0, "gravel", Color(0.14, 0.38, 0.36), Color(0.012, 0.085, 0.12)],
	"desert": ["sand", Color(1.05, 0.98, 0.9), Color(0.96, 0.86, 0.76), Color(1.05, 1.02, 0.98), 7.0, "sand", Color(0.10, 0.50, 0.50), Color(0.01, 0.16, 0.22)],
	"snow": ["snow", Color(1.0, 1.0, 1.0), Color(0.93, 0.97, 1.0), Color(1.0, 1.0, 1.0), 8.0, "gravel", Color(0.22, 0.45, 0.52), Color(0.02, 0.12, 0.2)],
}

var sim
var theme := "meadow"
var rect := Rect2()                 # the town in metres
var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
var hs := PackedFloat32Array()
var mat := ShaderMaterial.new()
var water_mat := ShaderMaterial.new()
var _lots: Image
var _lots_tex: ImageTexture
var _n1 := FastNoiseLite.new()
var _wet_cols := false


func setup(s, theme_name: String) -> void:
	sim = s
	theme = theme_name
	var a: Rect2i = s.area
	rect = Rect2(Vector2(a.position) * CELL, Vector2(a.size) * CELL)
	_n1.seed = int(s.st.get("id", 1)) * 7 + 3
	_n1.frequency = 0.011
	_n1.fractal_octaves = 4
	xs = _lines(rect.position.x, rect.end.x)
	zs = _lines(rect.position.y, rect.end.y)
	_build()
	_make_water()


## Grid lines: every metre in the town, wider and wider outside.
func _lines(a: float, b: float) -> PackedFloat32Array:
	var left := PackedFloat32Array()
	var x := a - 1.0
	var step := 1.0
	while x > a - 620.0:
		left.append(x)
		step = minf(step * 1.13, 30.0)
		x -= step
	left.append(x)
	left.reverse()
	var out := left
	x = a
	while x <= b + 0.01:
		out.append(x)
		x += 1.0
	step = 1.0
	x = b + 1.0
	while x < b + 620.0:
		out.append(x)
		step = minf(step * 1.13, 30.0)
		x += step
	out.append(x)
	return out


func _is_water(cx: int, cy: int) -> float:
	var a: Rect2i = sim.area
	cx = clampi(cx, a.position.x, a.end.x - 1)
	cy = clampi(cy, a.position.y, a.end.y - 1)
	return 1.0 if sim.terrain[cy * W3.COLS + cx] == 1 else 0.0


## 0 land .. 1 middle of the water; 0.5 is the edge of a water cell.
func water_at(x: float, z: float) -> float:
	var fx := x / CELL - 0.5
	var fz := z / CELL - 0.5
	var ix := floori(fx)
	var iz := floori(fz)
	fx -= ix
	fz -= iz
	return lerpf(lerpf(_is_water(ix, iz), _is_water(ix + 1, iz), fx), lerpf(_is_water(ix, iz + 1), _is_water(ix + 1, iz + 1), fx), fz)


func height(x: float, z: float) -> float:
	var h := 0.0
	var dx := maxf(maxf(rect.position.x - x, x - rect.end.x), 0.0)
	var dz := maxf(maxf(rect.position.y - z, z - rect.end.y), 0.0)
	var d := sqrt(dx * dx + dz * dz)
	var m := water_at(x, z)
	if d > 0.0:
		var n := _n1.get_noise_2d(x, z)
		var tall: float = {"meadow": 1.0, "autumn": 1.1, "oldtown": 0.8, "desert": 0.75, "snow": 1.7}[theme]
		var south := smoothstep(0.0, 60.0, z - rect.end.y)           # low in front of the camera
		var rise := smoothstep(5.0, 95.0, d)
		h = rise * (5.0 + 22.0 * maxf(0.0, n + 0.25) + smoothstep(120.0, 480.0, d) * (30.0 + 50.0 * (n + 0.3))) * tall * (1.0 - 0.78 * south)
		h += 0.35 * _n1.get_noise_2d(x * 5.0, z * 5.0) * smoothstep(0.0, 6.0, d)
		h *= 1.0 - smoothstep(0.12, 0.5, m) * (1.0 - 0.8 * smoothstep(250.0, 480.0, d))
	if m > 0.45:
		var wob := 0.5 + 0.5 * _n1.get_noise_2d(x * 14.0, z * 14.0)
		h = lerpf(h, -2.5, smoothstep(0.52, 0.93, m - wob * 0.10) * (1.0 - 0.6 * smoothstep(250.0, 480.0, d)))
	return h


func height_at(x: float, z: float) -> float:
	return height(x, z)


func _build() -> void:
	var nx := xs.size()
	var nz := zs.size()
	hs.resize(nx * nz)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	vs.resize(nx * nz)
	ns.resize(nx * nz)
	cs.resize(nx * nz)
	for j in nz:
		var z := zs[j]
		for i in nx:
			var x := xs[i]
			var inside := x > rect.position.x and x < rect.end.x and z > rect.position.y and z < rect.end.y
			var h := 0.0
			if inside:                                   # most of the town is flat: skip the sums there
				var cx := int(x / CELL)
				var cy := int(z / CELL)
				if _near_water(cx, cy):
					h = height(x, z)
			else:
				h = height(x, z)
			hs[j * nx + i] = h
			vs[j * nx + i] = Vector3(x, h, z)
	for j in nz:
		var j0 := maxi(j - 1, 0)
		var j1 := mini(j + 1, nz - 1)
		for i in nx:
			var i0 := maxi(i - 1, 0)
			var i1 := mini(i + 1, nx - 1)
			var k := j * nx + i
			var n := Vector3((hs[j * nx + i0] - hs[j * nx + i1]) / (xs[i1] - xs[i0]), 1.0, (hs[j0 * nx + i] - hs[j1 * nx + i]) / (zs[j1] - zs[j0])).normalized()
			ns[k] = n
			var h := hs[k]
			var out := rect.grow(0.5).has_point(Vector2(xs[i], zs[j]))
			var shore := smoothstep(0.02, -0.35, h) if h < 0.02 else 0.0
			var steep := smoothstep(0.86, 0.62, n.y) if h > 0.5 else 0.0
			if theme == "snow" or theme == "desert":
				steep = smoothstep(0.92, 0.72, n.y) if h > 0.5 else 0.0
			var earth := smoothstep(0.30, 0.55, _n1.get_noise_2d(xs[i] * 3.0 + 90.0, zs[j] * 3.0)) * (0.0 if theme == "desert" else 0.25 if out else 0.45)
			cs[k] = Color(shore, earth, steep, 0.0 if out else 1.0)
	var idx := PackedInt32Array()
	idx.resize((nx - 1) * (nz - 1) * 6)
	var q := 0
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			idx[q] = a
			idx[q + 1] = a + 1
			idx[q + 2] = a + nx
			idx[q + 3] = a + 1
			idx[q + 4] = a + nx + 1
			idx[q + 5] = a + nx
			q += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = idx
	var tan := PackedFloat32Array()
	tan.resize(nx * nz * 4)
	for k in nx * nz:
		tan[k * 4] = 1.0
		tan[k * 4 + 3] = 1.0
	arr[Mesh.ARRAY_TANGENT] = tan
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var look: Array = LOOK[theme]
	mat.shader = load("res://shaders/ground.gdshader")
	for t in [["base_c", look[0], "c"], ["base_n", look[0], "n"], ["base_r", look[0], "r"], ["dirt_c", "dirt", "c"], ["dirt_n", "dirt", "n"], ["shore_c", look[5], "c"], ["rock_c", "rock", "c"], ["rock_n", "rock", "n"]]:
		mat.set_shader_parameter(t[0], Mats.tex(t[1], t[2]))
	mat.set_shader_parameter("tint_a", look[1])
	mat.set_shader_parameter("tint_b", look[2])
	mat.set_shader_parameter("lawn", look[3])
	mat.set_shader_parameter("size", look[4])
	mat.set_shader_parameter("field", Vector4(rect.position.x, rect.position.y, rect.end.x, rect.end.y))
	mat.set_shader_parameter("lots_size", Vector2(W3.COLS, W3.ROWS) * CELL)
	_lots = Image.create(W3.COLS, W3.ROWS, false, Image.FORMAT_RG8)
	_lots_tex = ImageTexture.create_from_image(_lots)
	mat.set_shader_parameter("lots", _lots_tex)
	me.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = me
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # its size would cost the shadows of the town their precision
	add_child(mi)


func _near_water(cx: int, cy: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if _is_water(cx + dx, cy + dy) > 0.0:
				return true
	return false


func _make_water() -> void:
	var any := false
	for i in sim.NCELLS:
		any = any or sim.terrain[i] == 1
	if not any:
		return
	# a sheet over everything; what lies above it hides it. Finer in the town for the waves
	var look: Array = LOOK[theme]
	water_mat.shader = load("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("waves", load("res://assets/3d/tex/water_n.webp"))
	water_mat.set_shader_parameter("shallow", look[6])
	water_mat.set_shader_parameter("deep", look[7])
	var pm := PlaneMesh.new()
	pm.size = rect.size + Vector2(1200, 1200)
	pm.subdivide_width = 200
	pm.subdivide_depth = 160
	pm.material = water_mat
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(rect.get_center().x, W3.WATER_Y, rect.get_center().y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Lawns under the houses, bare earth on the building sites. `earth`: cells that are being dug.
func paint_lots(earth: Dictionary) -> void:
	_lots.fill(Color(0, 0, 0))
	for b in sim.buildings:
		if b.removed:
			continue
		for y in b.h:
			for x in b.w:
				_lots.set_pixel(b.x + x, b.y + y, Color(1, 0, 0))
	for i in earth:
		_lots.set_pixel(int(i) % W3.COLS, int(i) / W3.COLS, Color(0, float(earth[i]), 0))
	_lots_tex.update(_lots)


func show_edge(on: float) -> void:
	mat.set_shader_parameter("edge", on)
