extends Node3D
## People on the pavements and platforms, dogs, birds, smoke from the chimneys, leaves, butterflies and fireflies.

const W3 = preload("res://scripts/world3d/w3.gd")
const Life = preload("res://scripts/game/life.gd")
const Art = preload("res://scripts/game/art.gd")
const Crowd = preload("res://scripts/world3d/crowd.gd")
const Cars3D = preload("res://scripts/world3d/cars3d.gd")
const Buildings3D = preload("res://scripts/world3d/buildings3d.gd")
const Models = preload("res://scripts/world3d/models.gd")
const Save = preload("res://scripts/systems/save.gd")

var sim
var theme := "meadow"
var roads
var buildings
var life := Life.new()
var crowd := Crowd.new()
var _smokes := {}
var _air: Array = []
var _skey := 0
var _nver := -1
var _pigeons: Array = []
var _ducks: Array = []


func setup(s, theme_name: String, r, b, rainy: bool) -> void:
	sim = s
	theme = theme_name
	roads = r
	buildings = b
	life.setup(s)
	add_child(crowd)
	if not rainy:
		_floating()


## Leaves in the wind, petals, dust; fireflies after dark.
func _floating() -> void:
	var a: Rect2i = sim.area
	var size := Vector3(a.size.x * 4.0, 4.0, a.size.y * 4.0)
	var mid := Vector3((a.position.x + a.size.x * 0.5) * 8.0, 5.0, (a.position.y + a.size.y * 0.5) * 8.0)
	var specs: Array = {"autumn": [[Color(0.9, 0.42, 0.08), 160, false]], "meadow": [[Color(0.95, 0.9, 0.6), 40, false], [Color(1.6, 2.4, 0.5), 60, true]], "oldtown": [[Color(1.0, 0.72, 0.8), 60, false], [Color(1.6, 2.4, 0.5), 40, true]]}.get(theme, [])
	for sp in specs:
		var g := GPUParticles3D.new()
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = size if not sp[2] else Vector3(size.x, 1.2, size.z)
		pm.gravity = Vector3(0.1, -0.35 if not sp[2] else 0.0, 0)
		pm.initial_velocity_max = 0.5
		pm.angle_max = 360.0
		pm.angular_velocity_min = -80.0
		pm.angular_velocity_max = 80.0
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.8
		pm.turbulence_noise_scale = 5.0
		var fade := GradientTexture1D.new()
		fade.gradient = Gradient.new()
		fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
		fade.gradient.offsets = PackedFloat32Array([0.0, 0.1, 0.9, 1.0])
		pm.color_ramp = fade
		g.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.13, 0.10) if not sp[2] else Vector2(0.09, 0.09)
		var m := StandardMaterial3D.new()
		m.albedo_color = sp[0]
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		if sp[2]:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		q.material = m
		g.draw_pass_1 = q
		g.amount = sp[1]
		g.lifetime = 12.0
		g.preprocess = 12.0
		g.position = mid if not sp[2] else Vector3(mid.x, 1.4, mid.z)
		g.visibility_aabb = AABB(-size - Vector3(20, 12, 20), size * 2.0 + Vector3(40, 24, 40))
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		_air.append([g, sp[2]])


func update(delta: float, t: float, night: float) -> void:
	var fx: bool = bool(Save.get_setting("fx"))
	for a in _air:
		a[0].visible = fx and (a[1] == (night > 0.5))
	life.update(delta, night > 0.5)
	for k in life.walkers:
		if not life.segs.has(k):
			continue
		var w: Dictionary = life.walkers[k]
		var p0: Vector2 = life.segs[k][0]
		var p1: Vector2 = life.segs[k][1]
		var px := p0.lerp(p1, w["u"])
		var along: Vector2 = (p1 - p0).normalized() * float(w["dir"])
		var ax := 0 if absf(along.x) > absf(along.y) else 1
		var y: float = roads.height_at(px, ax) + 0.13
		var far: float = float(w["u"]) * p0.distance_to(p1) * W3.K * float(w["dir"])       # metres it has walked
		crowd.person(str(int(w["shirt"])), W3.p(px, y), W3.yaw(along.angle()), 0.0, 0.0, 1.0, far / (4.0 * Crowd.STEP) + w["ph"])
		if w["dog"]:
			var dp := W3.p(px, y) + W3.p(along.orthogonal()) * 2.6 + W3.p(along) * 5.0
			crowd.dog(dp, W3.yaw(along.angle()), far / (4.0 * 0.13))
	_platforms(t)
	for b in life.birds:
		for k in b["n"]:
			var off := Vector2(-float(k) * 14.0 * signf(b["vx"]), float(k % 2) * 9.0 - float(k) * 3.0)
			var at := W3.p(Vector2(b["x"], b["y"]) + off * 1.4, 17.0 + sin(t * 0.8 + b["ph"]) * 1.5 + k * 0.4)
			var ph: float = t * 7.5 + b["ph"] + float(k) * 1.3
			var beat := smoothstep(-0.35, 0.25, sin(t * 0.7 + b["ph"] + k * 0.9))                 # it beats its wings for a while, then it glides
			var bank := Quaternion(Vector3(1, 0, 0), 0.22 * sin(t * 0.5 + b["ph"] + k)) * Quaternion(Vector3(0, 0, 1), 0.06 * sin(t * 0.8 + b["ph"]))
			_bird(Transform3D(Basis(Quaternion(Vector3.UP, W3.yaw(Vector2(b["vx"], b["vy"]).angle())) * bank).scaled(Vector3.ONE * 2.2), at), ph, beat)
	_flock(t, night)
	crowd.flush()
	_chimneys(fx, night)


## A bird in the air. The arm of the wing and its tip turn about their own joints; the tip lags behind.
func _bird(at: Transform3D, ph: float, beat: float) -> void:
	crowd.add("bird", at * Transform3D(Basis(), Vector3(0, -0.03 * sin(ph) * beat, 0)))
	var up := lerpf(0.10, 0.62 * sin(ph) + 0.08, beat)
	var tip := lerpf(-0.14, 0.55 * sin(ph - 1.1) - 0.10, beat)
	for s in [-1.0, 1.0]:
		var n := "l" if s < 0.0 else "r"
		var arm := at * Transform3D(Basis(Quaternion(Vector3(1, 0, 0), -up * s)), Vector3(0, 0.03, 0.02 * s))
		crowd.add("wing_" + n, arm)
		crowd.add("wing_tip_" + n, arm * Transform3D(Basis(Quaternion(Vector3(1, 0, 0), -tip * s) * Quaternion(Vector3.UP, 0.25 * maxf(0.0, cos(ph)) * beat * s)), Vector3(0.02, 0.0, 0.355 * s)))


## Pigeons on the pavement and ducks on the water.
func _flock(t: float, night: float) -> void:
	if sim.net_ver != _nver:
		_nver = sim.net_ver
		_places()
	for p in _pigeons:
		if night > 0.6 or theme == "snow":
			break
		var ph: float = p["ph"]
		var u := fposmod(t * 0.11 + ph, 1.0)
		var turn: float = p["yaw"] + floorf(t * 0.11 + ph) * 2.4
		var go := smoothstep(0.55, 0.80, u)                                    # it picks for a while, then walks a few steps
		var here: Vector3 = p["at"] + Vector3(cos(floorf(t * 0.11 + ph) * 1.9), 0, sin(floorf(t * 0.11 + ph) * 1.9)) * 0.55
		var next: Vector3 = p["at"] + Vector3(cos((floorf(t * 0.11 + ph) + 1.0) * 1.9), 0, sin((floorf(t * 0.11 + ph) + 1.0) * 1.9)) * 0.55
		var way := next - here
		var face := Quaternion(Vector3.UP, turn).slerp(Quaternion(Vector3.UP, atan2(-way.z, way.x)), smoothstep(0.48, 0.56, u))
		var at := Transform3D(Basis(face).scaled(Vector3.ONE * 1.25), here.lerp(next, go))
		var walks := u > 0.55 and u < 0.80
		crowd.add("pigeon", at * Transform3D(Basis(Quaternion(Vector3(0, 0, 1), 0.0 if walks else -0.12)), Vector3.ZERO))
		# the head stands still in the air while the body walks on, then it is thrown forward
		var nod := (absf(fposmod(go * 9.0, 1.0) - 0.75) * 0.05 - 0.02) if walks else 0.0
		var peck := pow(maxf(0.0, sin(t * 5.0 + ph * 40.0)), 3.0) * (0.0 if walks else smoothstep(-0.2, 0.3, sin(t * 0.9 + ph * 9.0)))
		crowd.add("pigeon_head", at * Transform3D(Basis(Quaternion(Vector3(0, 0, 1), -1.25 * peck)), Vector3(0.118 + nod + 0.035 * peck, 0.245 - 0.115 * peck, 0)))
	for p in _ducks:
		var ph: float = p["ph"]
		var a := t * 0.10 * (1.0 if ph > 3.0 else -1.0) + ph
		var pos := func(q: float) -> Vector3: return (p["at"] as Vector3) + Vector3(cos(q) * 1.9, 0, sin(q * 1.0) * 1.3 + sin(q * 2.0) * 0.4)
		var here: Vector3 = pos.call(a)
		var way: Vector3 = (pos.call(a + 0.05) - here) * (1.0 if ph > 3.0 else -1.0)
		here.y = W3.WATER_Y - 0.02 + 0.02 * sin(t * 1.7 + ph)
		var rock := Quaternion(Vector3(0, 0, 1), 0.04 * sin(t * 1.4 + ph)) * Quaternion(Vector3(1, 0, 0), 0.05 * sin(t * 1.1 + ph * 2.0))
		var at := Transform3D(Basis(Quaternion(Vector3.UP, atan2(-way.z, way.x)) * rock).scaled(Vector3.ONE * 1.5), here)
		crowd.add(p["n"], at)
		var dip := smoothstep(0.86, 0.95, sin(t * 0.45 + ph * 3.0))                # now and then it looks under the water
		crowd.add(p["n"] + "_head", at * Transform3D(Basis(Quaternion(Vector3.UP, 0.5 * sin(t * 0.6 + ph)) * Quaternion(Vector3(0, 0, 1), -1.2 * dip)), Vector3(0.215 + 0.05 * dip, 0.205 - 0.10 * dip, 0)))


func _places() -> void:
	_pigeons.clear()
	_ducks.clear()
	for i in sim.NCELLS:
		var x: int = i % W3.COLS
		var y: int = i / W3.COLS
		if sim.road[i] > 0 and sim.ctrl[i] != 3 and sim.rail[i] == 0 and not roads.is_deck(i) and _pigeons.size() < 26 and Art.hash2(x, y, 640) < 0.13:
			for d in 4:
				var n: int = sim.step_cell(i, d)
				if n >= 0 and (sim.road[n] > 0 or sim.rail[n] > 0):
					continue
				var f := W3.dir3(d)
				for k in 2 + int(Art.hash2(x, y, 641) * 3.0):
					var h := Art.hash2(x * 7 + k, y, 642)
					_pigeons.append({"at": W3.cell(i, W3.WALK_Y) + f * (3.25 + 0.25 * h) + Vector3(-f.z, 0, f.x) * (-1.6 + k * 0.95), "ph": h, "yaw": h * TAU})
				break
		elif sim.terrain[i] == 1 and sim.road[i] == 0 and theme != "snow" and _ducks.size() < 14 and Art.hash2(x, y, 650) < 0.30:
			var open := true
			for d in 4:
				var n: int = sim.step_cell(i, d)
				open = open and n >= 0 and sim.terrain[n] == 1 and sim.road[n] == 0
			if open:
				for k in 2:
					_ducks.append({"at": W3.cell(i) + Vector3(k * 1.3 - 0.6, 0, k * 0.9), "ph": Art.hash2(x, y, 651 + k) * TAU, "n": "duck_a" if k == 0 else "duck_b"})


## Everybody who waits for the tram.
func _platforms(t: float) -> void:
	for l in sim.tram.lines:
		for s in l.stations:
			var cells: Array = s["cells"]
			var n: int = mini(int(sim.tram.waiting.get(s["key"], 0)), 6 * cells.size())
			for k in n:
				var i: int = cells[k % cells.size()]
				var d: int = int(sim.stop[i]) - 1
				if d < 0:
					continue
				var f := W3.dir3(d)
				var r := Vector3(-f.z, 0, f.x)
				var q := k / cells.size()
				var at := W3.cell(i, 0.3) + f * (3.7 + 0.35 * (q % 2)) + r * (-2.9 + q * 1.1)
				crowd.person(str((i * 7 + k * 5) % 6), at, atan2(-f.z, f.x) + 0.5 * sin(t * 0.3 + k * 2.0), 0.0, 0.0)


func _chimneys(fx: bool, night: float) -> void:
	var key := hash([sim.net_ver, sim.buildings.size(), fx, night > 0.5])
	if key == _skey:
		return
	_skey = key
	var want := {}
	if fx and theme != "desert":
		for b in sim.buildings:
			if b.removed or b.kind != "house" or b.build_t > 0.0:
				continue
			var h := Art.hash2(b.x, b.y, 500)
			if h < (0.55 if theme != "snow" else 0.2):
				continue
			want[Vector2i(b.x, b.y)] = b
	for k in _smokes.keys():
		if not want.has(k):
			_smokes[k].queue_free()
			_smokes.erase(k)
	for k in want:
		if _smokes.has(k) or _smokes.size() > 26:
			continue
		var b = want[k]
		var p := Cars3D.smoke(Color(0.86, 0.87, 0.9, 0.24), 0.55)
		p.lifetime = 4.0
		p.amount = 10
		p.position = Buildings3D.middle(b) + Vector3(1.0, 8.4, -0.6).rotated(Vector3.UP, W3.face(buildings.side(b)))
		add_child(p)
		_smokes[k] = p
