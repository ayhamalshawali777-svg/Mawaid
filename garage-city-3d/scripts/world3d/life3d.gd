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
		q.size = Vector2(0.20, 0.16) if not sp[2] else Vector2(0.09, 0.09)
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
		var step := sin(t * 7.0 + w["ph"])
		crowd.person(str(int(w["shirt"])), W3.p(px, y), W3.yaw(along.angle()), step)
		if w["dog"]:
			var dp := W3.p(px, y) + W3.p(along.orthogonal()) * 2.6 + W3.p(along) * 5.0
			crowd.add("dog", Transform3D(Basis(Vector3.UP, W3.yaw(along.angle())), dp + Vector3(0, absf(step) * 0.03, 0)))
	_platforms(t)
	for b in life.birds:
		for k in b["n"]:
			var off := Vector2(-float(k) * 14.0 * signf(b["vx"]), float(k % 2) * 9.0 - float(k) * 3.0)
			var at := W3.p(Vector2(b["x"], b["y"]) + off * 1.4, 17.0 + sin(t * 0.8 + b["ph"]) * 1.5 + k * 0.4)
			var bs := Basis(Vector3.UP, W3.yaw(Vector2(b["vx"], b["vy"]).angle())).scaled(Vector3(2.2, 2.2, 2.2))
			var flap := sin(t * 9.0 + b["ph"] + float(k)) * 0.7
			crowd.add("bird", Transform3D(bs, at))
			for s in [-1.0, 1.0]:
				crowd.add("wing", Transform3D(bs * Basis(Vector3(1, 0, 0), flap * s) * Basis(Vector3.UP, 0.0 if s < 0.0 else PI), at))
	crowd.flush()
	_chimneys(fx, night)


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
