extends Node3D
## Cars and trams. Every car model is one crowd, so a full town costs hardly more than an empty one.

const W3 = preload("res://scripts/world3d/w3.gd")
const D = preload("res://scripts/core/data.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const Models = preload("res://scripts/world3d/models.gd")
const Crowd = preload("res://scripts/world3d/crowd.gd")
const Buildings3D = preload("res://scripts/world3d/buildings3d.gd")
const Save = preload("res://scripts/systems/save.gd")
const Ach = preload("res://scripts/core/achievements.gd")
const Town = preload("res://scripts/game/town_art.gd")
const Tram = preload("res://scripts/core/tram.gd")

const LOOKS := ["sedan", "hatch", "suv", "sport", "pickup", "van"]
const RING := 2.25                   # cars drive this far from the middle of a roundabout
## Car colours: the service colours, a little deeper so that they look like lacquer in the sun.
const PAINT := [Color(0.05, 0.19, 0.82), Color(1.0, 0.36, 0.015), Color(0.02, 0.52, 0.12), Color(0.80, 0.03, 0.03), Color(0.02, 0.50, 0.62), Color(0.90, 0.92, 0.95)]

var sim
var roads
var buildings
var crowd := Crowd.new()
var paint_mat: ShaderMaterial
var tram_mat: Material
var seen := {}                       # car -> {pos, yaw, off, look}
var bays := {}                       # entry of a bay -> {b, k, look, col, from, yaw0, u, out}
var gone := {}                       # born -> last place of a car that drove into a garage
var spots := {}                      # car -> place above its roof (for the signs over it)
var night := 0.0
var air := true                       # light cones in front of the cars (medium and high quality)
var _smoke := {}
var _fx := {}
var _stripe := -1


func setup(s, r, b) -> void:
	sim = s
	roads = r
	buildings = b
	add_child(crowd)
	paint_mat = ShaderMaterial.new()
	paint_mat.shader = load("res://shaders/carpaint.gdshader")
	paint_mat.set_shader_parameter("flakes", load("res://assets/3d/tex/flakes_n.webp"))
	for n in LOOKS + ["police"]:
		crowd.have(n, Models.swapped(Models.union([n, n + "_x", n + "_w"]), Mats.of("paint"), paint_mat), true)
	var beam := PlaneMesh.new()
	beam.size = Vector2(9.0, 4.4)
	beam.material = _beam_mat()
	crowd.have("beam", beam, true, false)
	crowd.have("rays", Mats.cone(8.5, 0.21, 0.030, Color.WHITE, false), true, false)
	crowd.have("brake", _brake_mesh(), false, false)


## Two brake lights one metre apart (each copy is stretched to the width of its car): a bright glass and the glow around it.
static func _brake_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-0.5, 0.5]:
		var c := Vector3(0, 0, s)
		var v := [Vector3(0, -0.36, -0.36), Vector3(0, -0.36, 0.36), Vector3(0, 0.36, 0.36), Vector3(0, 0.36, -0.36)]
		var u := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(u[k])
			st.add_vertex(c + v[k])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.albedo_color = Color(5.0, 0.30, 0.14)
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2(x - 31.5, y - 31.5) / 32.0
			var glass := (1.0 - smoothstep(0.24, 0.30, absf(p.x))) * (1.0 - smoothstep(0.11, 0.16, absf(p.y)))
			im.set_pixel(x, y, Color(1, 1, 1, clampf(glass + 0.22 * pow(maxf(1.0 - p.length(), 0.0), 2.5), 0.0, 1.0)))
	im.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(im)
	st.set_material(m)
	return st.commit()


## The cone of light that head lamps throw into the air (`at`: the lamps, `b`: the turn of the vehicle).
static func rays(at: Vector3, b: Basis) -> Transform3D:
	return Transform3D(b * Basis(Vector3(0, 0, 1), PI * 0.5 - 0.075), at)


static var _ends := {}


## Length and width of a model.
static func size_of(me: Mesh, n: String) -> Vector3:
	if not _ends.has(n):
		_ends[n] = me.get_aabb().size
	return _ends[n]


static func _beam_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	var im := Image.create(96, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 96:
			var u := x / 95.0
			var v := absf(y / 47.0 * 2.0 - 1.0)
			var wide := 0.25 + 0.75 * smoothstep(0.0, 0.7, u)
			var a := pow(1.0 - u, 1.6) * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.15, 1.0, v / wide))
			im.set_pixel(x, y, Color(a, a, a, 1.0))
	im.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(im)
	return m


static func look_of(c) -> String:
	if c.em or c.type == D.T_ER:
		return "police"
	return LOOKS[(int(c.id) * 7 + int(c.type) * 3) % LOOKS.size()]


## Transform of a vehicle on the road: it follows ramps and bridges.
func on_road(px: Vector2, angle: float, extra := Vector3.ZERO, length := 2.4) -> Transform3D:
	var f2 := Vector2.from_angle(angle)
	var ax := 0 if absf(f2.x) >= absf(f2.y) else 1
	var y0 := 0.0
	var pitch := 0.0
	if roads.decks.is_empty():
		y0 = W3.ROAD_Y
	else:
		var a: float = roads.height_at(px + f2 * length * 0.5 / W3.K, ax)
		var b: float = roads.height_at(px - f2 * length * 0.5 / W3.K, ax)
		var m: float = roads.height_at(px, ax)
		y0 = maxf((a + b) * 0.5, minf(m, (a + b) * 0.5 + 0.3))
		pitch = atan2(a - b, length)
	return Transform3D(Basis(Vector3.UP, W3.yaw(angle)) * Basis(Vector3(0, 0, 1), pitch), W3.p(px, y0) + extra)


## `dt`: seconds of the game that passed (0 while it is paused).
func update(dt: float, t: float) -> void:
	var n: int = Save.paint("car")
	if n != _stripe:
		_stripe = n
		paint_mat.set_shader_parameter("stripe", Ach.PAINT["car"][n] if n > 0 else Color(0, 0, 0, 0))
	spots.clear()
	air = int(Save.get_setting("quality")) >= 1
	var now := {}
	for c in sim.cars:
		now[c] = true
		_car(c, dt, t)
	for c in seen.keys():
		if not now.has(c):
			gone[c.born] = {"at": seen[c]["at"], "yaw": seen[c]["yaw"], "look": seen[c]["look"], "t": t}
			seen.erase(c)
			if _smoke.has(c):
				_smoke[c].queue_free()
				_smoke.erase(c)
	_bays(dt, t)
	for k in gone.keys():
		if t - float(gone[k]["t"]) > 3.0:
			gone.erase(k)
	_trams()
	crowd.flush()


func _car(c, dt: float, t: float) -> void:
	var look := look_of(c)
	var px: Vector2 = c.pos
	var angle: float = c.angle
	# round a roundabout instead of over its island
	var i := int(px.y / 38.0) * W3.COLS + int(px.x / 38.0)
	if i >= 0 and i < sim.NCELLS and sim.ctrl[i] == 2:
		var mid: Vector2 = sim.center(i)
		var o := (px - mid) * W3.K
		if o.length() < RING and o.length() > 0.05:
			px = mid + o.normalized() * RING / W3.K
			var way := Vector2(o.y, -o.x).normalized()                     # counter-clockwise seen from above
			angle = lerp_angle(angle, way.angle(), clampf((RING - o.length()) / 0.6, 0.0, 0.8))
	var tr := on_road(px, angle)
	var s = seen.get(c)
	if s == null:
		s = {"at": tr.origin, "yaw": W3.yaw(angle), "off": Vector3.ZERO, "look": look, "px": c.pos, "v": 0.0, "red": 0.0,
			"rot": Quaternion(Vector3.UP, W3.yaw(angle)) * Quaternion(Vector3(0, 0, 1), asin(clampf(tr.basis.x.y, -0.7, 0.7)))}
		seen[c] = s
		s["off"] = _start_from(c, tr.origin)
	s["off"] = (s["off"] as Vector3).lerp(Vector3.ZERO, clampf(dt * 2.6, 0.0, 1.0))
	var at: Vector3 = tr.origin + s["off"]
	# the turn of the car as a quaternion: bends and ramps blend into each other on the shortest way (slerp)
	var rot: Quaternion = s["rot"]
	if dt > 0.0:
		var want := Quaternion(Vector3.UP, W3.yaw(angle)) * Quaternion(Vector3(0, 0, 1), asin(clampf(tr.basis.x.y, -0.7, 0.7)))
		rot = rot.slerp(want, clampf(dt * 9.0, 0.0, 1.0)).normalized()
		s["rot"] = rot
		var v: float = (c.pos - s["px"] as Vector2).length() / dt
		s["px"] = c.pos
		if v < s["v"] - 1.5 or v < 1.0:
			s["red"] = 0.25                              # the brake light stays on for a moment
		else:
			s["red"] = maxf(0.0, s["red"] - dt)
		var dive := clampf((s["v"] - v) / dt * 0.00035, -0.022, 0.035)      # the nose dips when it brakes
		s["dip"] = lerpf(s.get("dip", 0.0), dive, clampf(dt * 7.0, 0.0, 1.0))
		s["v"] = v
	var ahead := rot * Vector3(1, 0, 0)
	s["yaw"] = atan2(-ahead.z, ahead.x)
	var b := Basis(rot * Quaternion(Vector3(0, 0, 1), -float(s.get("dip", 0.0))))
	s["at"] = at
	var crashed: bool = c.crash_until >= 0.0
	if crashed:
		b = b * Basis(Vector3.UP, 0.5 * (1.0 if c.id % 2 == 0 else -1.0)) * Basis(Vector3(1, 0, 0), 0.05)
		if not _smoke.has(c):
			_smoke[c] = smoke(Color(0.12, 0.12, 0.13, 0.75))
			add_child(_smoke[c])
		_smoke[c].position = at + b * Vector3(1.4, 1.0, 0)
	elif _smoke.has(c):
		_smoke[c].queue_free()
		_smoke.erase(c)
	var col: Color = Town.PRIVATE[c.type % Town.PRIVATE.size()].darkened(0.25) if c.goal != null else PAINT[c.type]
	crowd.add(look, Transform3D(b, at), col)
	spots[c] = at + Vector3(0, 1.7 if look != "van" else 2.3, 0)
	if night > 0.35 and not crashed:
		crowd.add("beam", Transform3D(b, at + b * Vector3(6.4, 0.0, 0) + Vector3(0, 0.10, 0)), Color(1.0, 0.88, 0.62) * night * 0.5)
		if air:
			crowd.add("rays", rays(at + b * Vector3(1.75, 0.72, 0), b), Color(1.0, 0.90, 0.70) * night)
	if float(s["red"]) > 0.0 or crashed:
		var big := size_of((crowd._mm[look] as MultiMesh).mesh, look)
		crowd.add("brake", Transform3D(b.scaled_local(Vector3(1, 1, big.z * 0.72)), at + b * Vector3(-big.x * 0.5 - 0.03, 0.80, 0)))


## A car that sets off comes out of its drive, or out of the bay it was served in.
func _start_from(c, at: Vector3) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	var bd := 13.0
	for b in sim.buildings:
		if b.removed:
			continue
		var m := Buildings3D.middle(b)
		var d: float = Vector2(m.x - at.x, m.z - at.z).length() - b.w * 2.0
		if d < bd and (c.stage2 and b.kind == "garage" or not c.stage2 and b.kind != "garage"):
			bd = d
			best = (m - at) * (0.42 if b.w == 1 else 0.5)
	best.y = 0.0
	return best


# ------------------------------------------------------------------ cars being served
func _bays(dt: float, t: float) -> void:
	var now := {}
	for b in sim.garages:
		if not buildings.garages.has(b):
			continue
		var g: Node3D = buildings.garages[b]["node"]
		var base := g.transform
		for k in b.active.size():
			var e: Dictionary = b.active[k]
			var id := "%s/%s/%d" % [b.get_instance_id(), e["born"], int(e.get("stage2", false))]
			now[id] = true
			if not bays.has(id):
				var last = gone.get(e["born"])
				bays[id] = {"b": b, "k": k, "look": last["look"] if last != null else LOOKS[k % 6], "from": last["at"] if last != null else null, "yaw": last["yaw"] if last != null else 0.0, "u": 0.0, "col": PAINT[b.type]}
			var r: Dictionary = bays[id]
			r["k"] = k
			r["base"] = base
			r["u"] = minf(1.0, float(r["u"]) + dt / 1.25)
			var goal := base * Transform3D(Basis(Vector3.UP, PI * 0.5), Buildings3D.bay_at(k))
			var frac: float = clampf(e["t"] / maxf(e["tot"], 0.01), 0.0, 1.0)
			if r["from"] != null and r["u"] < 1.0:
				var u: float = smoothstep(0.0, 1.0, r["u"])
				var p0: Vector3 = r["from"]
				var p2 := goal.origin
				var p1 := goal.origin + base.basis * Vector3(0, 0, 4.6)
				var p := p0.lerp(p1, u).lerp(p1.lerp(p2, u), u)
				goal = Transform3D(Basis(Vector3.UP, lerp_angle(r["yaw"], goal.basis.get_euler().y, smoothstep(0.1, 0.75, u))), p)
			elif b.type == D.T_REPAIR:                 # up on the lift
				goal.origin.y += 1.35 * smoothstep(0.0, 0.12, frac) * (1.0 - smoothstep(0.9, 1.0, frac))
			crowd.add(r["look"], goal, r["col"])
			_bay_work(id, b, base, k, t, float(r["u"]) >= 1.0)
		for k in b.parked.size():                      # waiting in the yard
			var e: Dictionary = b.parked[k]
			var last = gone.get(e["born"])
			var look: String = str(e.get("look3", last["look"] if last != null else LOOKS[k % 6]))
			e["look3"] = look
			crowd.add(look, base * Transform3D(Basis(Vector3.UP, 0.0), Vector3(-5.4 + k * 5.2, 0.13, 6.7)), PAINT[b.type])
	for id in bays.keys():
		if now.has(id):
			continue
		var r: Dictionary = bays[id]                    # done: it drives through the hall and is gone
		r["out"] = float(r.get("out", 0.0)) + dt / 0.9
		if _fx.has(id):
			_fx[id].queue_free()
			_fx.erase(id)
		if r["out"] >= 1.0 or r["b"].removed or not r.has("base"):
			bays.erase(id)
			continue
		var at := Buildings3D.bay_at(r["k"]) + Vector3(0, 0, -6.2 * pow(r["out"], 1.5))
		crowd.add(r["look"], (r["base"] as Transform3D) * Transform3D(Basis(Vector3.UP, PI * 0.5), at), r["col"])


## A mechanic, and sparks, water or light, depending on the trade.
func _bay_work(id: String, b, base: Transform3D, k: int, t: float, busy: bool) -> void:
	if not busy:
		return
	var at := Buildings3D.bay_at(k)
	var side := base * (at + Vector3(1.22, 0.0, 0.9))
	crowd.person("w", side, base.basis.get_euler().y + PI, 0.0, 1.3 + 0.35 * sin(t * 6.0 + k * 1.7))
	if not _fx.has(id):
		var p := _bay_fx(b.type)
		add_child(p)
		p.transform = base * Transform3D(Basis(), at + [Vector3(0.0, 1.0, -0.5), Vector3(0.95, 0.75, 0.9), Vector3(0.0, 0.9, 1.2), Vector3(-0.8, 0.9, 0.2), Vector3(0, 1.9, 0), Vector3(0, 1.4, 0)][b.type])
		_fx[id] = p


static func _bay_fx(type: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.size = Vector2(0.07, 0.07)
	q.material = m
	p.mesh = q
	p.amount = 22
	p.lifetime = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.spread = 70.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match type:
		D.T_REPAIR:
			p.color = Color(3.0, 1.9, 0.6)
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 3.0
		D.T_BODY:
			p.color = Color(1.0, 0.45, 0.4, 0.4)
			q.size = Vector2(0.4, 0.4)
			p.gravity = Vector3(0, 0.3, 0)
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 0.9
			p.lifetime = 1.2
			p.emission_sphere_radius = 0.5
		D.T_WASH:
			p.color = Color(0.85, 0.95, 1.0, 0.7)
			p.amount = 46
			q.size = Vector2(0.11, 0.11)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(0.9, 0.1, 1.8)
			p.direction = Vector3.DOWN
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 1.5
		D.T_CHARGE:
			p.color = Color(0.4, 2.6, 1.3)
			p.amount = 12
			p.gravity = Vector3(0, 1.0, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(0.9, 0.3, 1.6)
			p.initial_velocity_max = 0.4
			p.lifetime = 1.1
		D.T_FUEL:
			p.color = Color(1.0, 0.75, 0.3, 0.8)
			p.amount = 5
			p.initial_velocity_max = 0.3
		_:
			p.color = Color(1.0, 0.4, 0.4, 0.8)
			p.amount = 6
			p.gravity = Vector3(0, 0.8, 0)
			p.initial_velocity_max = 0.3
	return p


static func smoke(col: Color, size := 0.9) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = puff()
	m.proximity_fade_enabled = false
	q.material = m
	p.mesh = q
	p.amount = 18
	p.lifetime = 2.2
	p.direction = Vector3(0.2, 1, 0)
	p.spread = 14.0
	p.gravity = Vector3(0.5, 0.5, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.6
	p.angle_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var cv := Curve.new()
	cv.max_value = 3.0
	cv.add_point(Vector2(0, 0.35))
	cv.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = cv
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(col.r, col.g, col.b, 0.0), col, Color(col.r, col.g, col.b, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static var _puff: Texture2D


static func puff() -> Texture2D:
	if _puff == null:
		var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		var n := FastNoiseLite.new()
		n.frequency = 0.05
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
				im.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - d) * 1.5 * (0.65 + 0.6 * n.get_noise_2d(x, y)), 0.0, 1.0)))
		im.generate_mipmaps()
		_puff = ImageTexture.create_from_image(im)
	return _puff


# ------------------------------------------------------------------ trams, ambulance
func tram_parts() -> void:
	var col: Color = Ach.PAINT["tram"][Save.paint("tram")]
	tram_mat = Mats.paint(col.darkened(0.12))
	for n in ["tram_a", "tram_b", "tram_c"]:
		var parts: Array = [n, n + "_w"]
		if n == "tram_b":
			parts.append("pantograph")
		crowd.have(n, Models.swapped(Models.union(parts), Mats.of("tram_paint"), tram_mat))


## The three sections of a tram whose nose is given by `at` (a function: px behind the nose -> place on the map).
static func sections(at: Callable) -> Array:
	var out: Array = []
	var back := 0.0
	for k in 3:
		var a: Vector2 = at.call(back + 4.0)
		var b: Vector2 = at.call(back + Tram.CARS[k] - 4.0)
		out.append(Transform3D(Basis(Vector3.UP, W3.yaw((a - b).angle())), W3.p((a + b) * 0.5, 0.075)))
		back += Tram.CARS[k] + Tram.JOINT
	return out


func _trams() -> void:
	if sim.tram.trams.is_empty():
		return
	if tram_mat == null:
		tram_parts()
	for t in sim.tram.trams:
		if t.shown:
			continue
		var s := sections(t.at)
		for k in 3:
			crowd.add(["tram_a", "tram_b", "tram_c"][k], s[k])
		if night > 0.35:
			var q: Transform3D = s[0]
			crowd.add("beam", q * Transform3D(Basis(), Vector3(7.4, 0.08, 0)), Color(1.0, 0.9, 0.7) * night * 0.6)
			if air:
				crowd.add("rays", rays(q * Vector3(2.6, 0.9, 0), q.basis), Color(1.0, 0.92, 0.75) * night * 1.2)
