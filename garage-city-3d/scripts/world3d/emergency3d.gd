extends Node3D
## The ambulance and the fire engine with their crews, the vehicles that wait in the bays, and the burning house.

const W3 = preload("res://scripts/world3d/w3.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const Models = preload("res://scripts/world3d/models.gd")
const Crowd = preload("res://scripts/world3d/crowd.gd")
const Cars3D = preload("res://scripts/world3d/cars3d.gd")
const Buildings3D = preload("res://scripts/world3d/buildings3d.gd")
const LOT_Y := 0.125                 # the drive in front of the bays
const IN_BAY := Vector3(4.0, LOT_Y, -2.96)
const LOOK := {"amb": "ambulance", "fire": "firetruck"}
const LENGTH := {"amb": 3.4, "fire": 4.8}
const G := 9.8

var sim
var cars                             # knows where the road goes up and down
var buildings
var crowd := Crowd.new()
var night := 0.0
var away := false                    # not during the film
var _yaw := {"amb": 0.0, "fire": 0.0}
var _rot := {"amb": Quaternion(), "fire": Quaternion()}
var _was := {"amb": false, "fire": false}
var _fire := Node3D.new()            # flames, smoke and light over the burning house
var _flames: Array = []
var _smoke: CPUParticles3D
var _glow := OmniLight3D.new()
var _jets: Array = []


func setup(s, c, b) -> void:
	sim = s
	cars = c
	buildings = b
	add_child(crowd)
	crowd.have("ambulance", Models.swapped(Models.union(["ambulance", "ambulance_x", "ambulance_w"]), Mats.of("paint"), Mats.paint(Color(0.95, 0.96, 0.98))))
	crowd.have("firetruck", Models.union(["firetruck", "firetruck_w"]))
	crowd.have("beam", (cars.crowd._mm["beam"] as MultiMesh).mesh, true, false)
	crowd.have("rays", (cars.crowd._mm["rays"] as MultiMesh).mesh, true, false)
	if bool(s.st.get("fire", false)):
		_make_fire()


func update(dt: float, t: float) -> void:
	if away:
		visible = false
		return
	visible = true
	for e in sim.services:
		if bool(sim.st.get(e.kind, false)):
			_vehicle(e, t, dt)
			if e.state == "care" and e.aside > 0.9:
				_crew(e, t)
	for b in sim.buildings:
		if b.kind == "service" and not b.removed:
			_waiting(b)
	_burn(t, dt)
	crowd.flush()


# ------------------------------------------------------------------ the vehicles
func _vehicle(e, t: float, dt: float) -> void:
	var on: bool = e.out()
	if on and not _was[e.kind]:
		_yaw[e.kind] = W3.yaw(e.angle)
		_rot[e.kind] = Quaternion(Vector3.UP, _yaw[e.kind])
	_was[e.kind] = on
	if not on:
		return
	var tr: Transform3D = cars.on_road(e.pos, e.angle, Vector3.ZERO, LENGTH[e.kind])
	var up: float = clampf(e.yard * 4.0, 0.0, 1.0) if e.state != "care" else e.aside * 0.6
	tr.origin.y = lerpf(tr.origin.y, maxf(tr.origin.y, LOT_Y), up)
	if dt > 0.0:
		var want := Quaternion(Vector3.UP, W3.yaw(e.angle)) * Quaternion(Vector3(0, 0, 1), asin(clampf(tr.basis.x.y, -0.7, 0.7)))
		_rot[e.kind] = (_rot[e.kind] as Quaternion).slerp(want, clampf(dt * 9.0, 0.0, 1.0)).normalized()
		var ahead: Vector3 = _rot[e.kind] * Vector3(1, 0, 0)
		_yaw[e.kind] = atan2(-ahead.z, ahead.x)
	var yaw: float = _yaw[e.kind]
	tr.basis = Basis(_rot[e.kind] as Quaternion)
	crowd.add(LOOK[e.kind], tr)
	if e.state == "care" or e.siren():
		var l := int(t * 5.0) % 2 == 0
		var col := Color(0.1, 0.25, 1.0) if l or e.kind == "fire" else Color(1.0, 0.08, 0.05)
		crowd.add("beam", Transform3D(Basis(Vector3.UP, yaw + (PI * 0.5 if l else -PI * 0.5)), tr.origin + Basis(Vector3.UP, yaw) * Vector3(0.8, 0.12, -3.2 if l else 3.2)), col * (1.0 if e.state != "care" else 0.6))
	if night > 0.35:
		crowd.add("beam", Transform3D(tr.basis, tr.origin + tr.basis * Vector3(7.0, 0.1, 0)), Color(1.0, 0.92, 0.75) * night * 0.6)
		if cars.air:
			crowd.add("rays", Cars3D.rays(tr.origin + tr.basis * Vector3(LENGTH[e.kind] * 0.5 + 0.9, 0.9, 0), tr.basis), Color(1.0, 0.92, 0.75) * night * 1.2)


## Both bays hold a vehicle; the one that is out has left its own empty.
func _waiting(b) -> void:
	var e = sim.amb if b.lm == "hospital" else sim.fire
	var base := Transform3D(Basis(Vector3.UP, W3.face(buildings.side(b))), Buildings3D.middle(b))
	for s in [-1.0, 1.0]:
		var at: Vector3 = base * (IN_BAY * Vector3(s, 1, 1))
		if e.out() and e.base == b:
			var home: Vector3 = W3.p(e.bay, LOT_Y)
			var mine := home.distance_to(at) < 4.2
			var other: Vector3 = base * (IN_BAY * Vector3(-s, 1, 1))
			if mine or (home.distance_to(other) >= 4.2 and s < 0.0):
				continue
		crowd.add(LOOK[e.kind], Transform3D(base.basis * Basis(Vector3.UP, -PI * 0.5), at))


# ------------------------------------------------------------------ the crews at the house
func _crew(e, t: float) -> void:
	var yaw: float = _yaw[e.kind]
	var home: Vector3 = Buildings3D.middle(e.house)
	var road: Vector3 = W3.cell(e.cur, 0.0)
	var to := (home - road).normalized()                 # from the road to the house
	var along := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)
	var stand: Vector3 = W3.p(e.pos, 0.0)
	var u: float = e.done()
	if e.kind == "amb":
		var back := stand - along * 3.9 + Vector3(0, 0.16, 0)          # the rear doors
		var door := road + to * 5.4 - along * 1.9 + Vector3(0, 0.16, 0)
		if along.dot(to) > 0.5:                              # it stands with its nose to the house: past its side
			var side := Vector3(-to.z, 0, to.x) * 1.9
			back = stand - along * 2.6 + side + Vector3(0, 0.1, 0)
			door = road + to * 5.6 + side + Vector3(0, 0.16, 0)
		var k := smoothstep(0.0, 0.26, u) - smoothstep(0.62, 0.9, u)
		if u > 0.95:
			return
		var at := back.lerp(door, k)
		var walk: bool = (u > 0.0 and u < 0.26) or (u > 0.62 and u < 0.9)
		var way := (door - back).normalized()
		var hy := atan2(-way.z, way.x)
		crowd.add("stretcher", Transform3D(Basis(Vector3.UP, hy), at))
		for s in [-1.0, 1.0]:
			var side := Vector3(-way.z, 0, way.x)
			var hold: Array = []
			if walk:                                    # both hands on the handles of the stretcher
				hold = [at + way * 0.98 * s - side * 0.27 + Vector3(0, 0.80, 0), at + way * 0.98 * s + side * 0.27 + Vector3(0, 0.80, 0)]
				var going: float = at.distance_to(back) / (4.0 * Crowd.STEP)
				crowd.person("m", at + way * 1.32 * s, hy, 0.0, 0.0, 1.0, going * (1.0 if u < 0.5 else -1.0) + 0.25 * s, hold)
			else:                                       # they care for somebody: hands on the blanket
				for q in [-1.0, 1.0]:
					hold.append(at - way * 0.25 * s + side * 0.14 * q * s + Vector3(0, 0.95 + 0.05 * sin(t * 5.0 + s * 1.7 + q), 0) + way * 0.05 * cos(t * 3.1 + q))
				crowd.person("m", at - way * 0.25 * s + side * 0.62 * s, atan2(side.z * s, -side.x * s), 0.0, 0.0, 1.0, NAN, hold)
		return
	for s in [-1.0, 1.0]:                                     # two with a hose, one gives directions
		var at: Vector3 = _hose(e, float(s)) + Vector3(0, 0.16, 0)
		var look: Vector3 = (home - at) * Vector3(1, 0, 1)
		var f := look.normalized()
		var r := Vector3(-f.z, 0, f.x)
		var tip := at + f * 0.55 + Vector3(0, 1.28 + 0.015 * sin(t * 17.0 + s), 0)       # one hand at the nozzle, one behind it on the hose
		crowd.person("f", at, atan2(-f.z, f.x), 0.55, 0.0, 1.0, NAN, [tip - f * 0.36 - r * 0.02 - Vector3(0, 0.13, 0), tip])
	var chief := _hose(e, 1.0) + along * (1.5 if along.dot(to) < 0.5 else -2.4) - to * 0.9 + Vector3(0, 0.16, 0)
	var point := chief + to * 0.55 + Vector3(0, 1.45 + 0.28 * sin(t * 3.0), 0)              # shows the way with one arm
	crowd.person("f", chief, atan2(-to.z, to.x) + 0.3, 0.0, 0.0, 1.0, NAN, [null, point])


## Where the two with the hoses stand: in front of and behind the engine, or beside it when the street ends at the house.
func _hose(e, s: float) -> Vector3:
	var to: Vector3 = (Buildings3D.middle(e.house) - W3.cell(e.cur, 0.0)).normalized()
	var along: Vector3 = Basis(Vector3.UP, _yaw["fire"]) * Vector3(1, 0, 0)
	if along.dot(to) > 0.5:
		return W3.p(e.pos, 0.0) + to * 2.6 + Vector3(-to.z, 0, to.x) * 2.3 * s
	return W3.p(e.pos, 0.0) + along * 4.9 * s + to * 0.9


# ------------------------------------------------------------------ the fire
func _make_fire() -> void:
	add_child(_fire)
	_fire.visible = false
	for k in 2:                                 # on the roof and around the walls
		var p := Cars3D.smoke(Color.WHITE, 1.5 if k == 0 else 1.0)
		var m := (p.mesh as QuadMesh).material as StandardMaterial3D
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
		p.amount = 46 if k == 0 else 34
		p.lifetime = 0.95
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(1.9, 0.5, 1.9) if k == 0 else Vector3(2.9, 1.2, 2.9)
		p.position.y = 5.6 if k == 0 else 2.7
		p.gravity = Vector3(0.3, 3.6, 0)
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 2.0
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.5))
		cv.add_point(Vector2(0.25, 1.0))
		cv.add_point(Vector2(1, 0.12))
		p.scale_amount_curve = cv
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1.6, 0.95, 0.35, 0.0), Color(1.7, 0.85, 0.22, 0.75), Color(1.5, 0.32, 0.04, 0.6), Color(0.5, 0.04, 0.0, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.14, 0.55, 1.0])
		p.color_ramp = g
		_fire.add_child(p)
		_flames.append(p)
	_smoke = Cars3D.smoke(Color(0.10, 0.10, 0.11, 0.62), 2.2)
	_smoke.amount = 34
	_smoke.lifetime = 4.2
	_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_smoke.emission_box_extents = Vector3(1.6, 0.4, 1.6)
	_smoke.position.y = 7.0
	_smoke.gravity = Vector3(0.8, 0.9, 0)
	_smoke.initial_velocity_min = 1.6
	_smoke.initial_velocity_max = 2.8
	_fire.add_child(_smoke)
	_glow.light_color = Color(1.0, 0.48, 0.14)
	_glow.omni_range = 17.0
	_glow.position.y = 6.5
	_fire.add_child(_glow)
	for k in 2:                                  # the water of the two hoses
		var w := Cars3D.smoke(Color(0.84, 0.94, 1.0, 0.95), 0.52)
		var m := (w.mesh as QuadMesh).material as StandardMaterial3D
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		w.amount = 150
		w.lifetime = 0.8
		w.spread = 2.0
		var cv := Curve.new()                      # thin at the nozzle, a wide splash on the roof
		cv.max_value = 3.0
		cv.add_point(Vector2(0, 0.45))
		cv.add_point(Vector2(0.7, 1.0))
		cv.add_point(Vector2(1, 2.2))
		w.scale_amount_curve = cv
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0.80, 0.93, 1.0, 1.0), Color(0.88, 0.97, 1.0, 1.0), Color(1, 1, 1, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.8, 1.0])
		w.color_ramp = g
		w.gravity = Vector3(0, -G, 0)
		w.emitting = false
		add_child(w)
		_jets.append(w)


func _burn(t: float, dt: float) -> void:
	if _smoke == null:
		return
	var e = sim.fire
	var hot: float = e.flames if e.house != null else 0.0
	var wet: bool = e.on and e.state == "care" and e.aside > 0.9 and e.done() < 0.93 and dt > 0.0
	_fire.visible = hot > 0.01
	var lit := lerpf(0.92, 0.20, night)              # the water has no light of its own
	for w in _jets:
		w.color = Color(lit, lit, lit * lerpf(1.0, 1.25, night), 0.62)
		w.emitting = wet
		w.speed_scale = 1.0 if dt > 0.0 else 0.0
	if _fire.visible:
		_fire.position = Buildings3D.middle(e.house)
		var bright := lerpf(2.6, 1.7, night)            # ACES needs real fire: far brighter than a wall in the sun
		for p in _flames:
			p.color = Color(bright, bright * 0.74, bright * 0.5, 1.0)
			p.scale_amount_min = 0.35 + 0.6 * hot
			p.scale_amount_max = 0.6 + 1.1 * hot
			p.emitting = hot > 0.12
			p.speed_scale = 1.0 if dt > 0.0 else 0.0
		_smoke.speed_scale = 1.0 if dt > 0.0 else 0.0
		var white := smoothstep(0.1, 0.6, e.done())     # steam when the water hits
		_smoke.color = Color.WHITE.lerp(Color(7.0, 7.0, 7.0, 0.8), white * (1.0 - 0.6 * night))
		_glow.light_energy = hot * (4.0 + 1.3 * sin(t * 13.0) + 0.9 * sin(t * 23.0 + 1.0)) * (0.6 + 0.6 * night)
	if not wet:
		return
	var home: Vector3 = Buildings3D.middle(e.house)
	var to := (home - W3.cell(e.cur, 0.0)).normalized()
	for k in 2:
		var from: Vector3 = _hose(e, -1.0 if k == 0 else 1.0) + to * 0.5 + Vector3(0, 1.45, 0)
		var aim := home + Vector3(0.9 * sin(t * 1.3 + k * 2.0), 5.4 + 0.7 * sin(t * 0.9 + k), 0.9 * cos(t * 1.1 + k))
		var v := (aim - from) / 0.8 + Vector3(0, 0.5 * G * 0.8, 0)
		_jets[k].position = from
		_jets[k].direction = v.normalized()
		_jets[k].initial_velocity_min = v.length() * 0.98
		_jets[k].initial_velocity_max = v.length() * 1.02
