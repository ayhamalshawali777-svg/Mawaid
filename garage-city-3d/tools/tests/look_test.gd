extends SceneTree
## The look of the town in numbers: inverse kinematics, walking feet, sunlight, the map for the ray-traced reflections,
## the melted shadow models and the switches in the settings.
const IK = preload("res://scripts/world3d/ik.gd")
const Air = preload("res://scripts/world3d/air.gd")
const Rays = preload("res://scripts/world3d/rays.gd")
const Models = preload("res://scripts/world3d/models.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const Machines = preload("res://scripts/world3d/machines.gd")
const Crowd = preload("res://scripts/world3d/crowd.gd")
const Rig = preload("res://scripts/world3d/rig.gd")
const Town3D = preload("res://scripts/world3d/town3d.gd")
const Buildings3D = preload("res://scripts/world3d/buildings3d.gd")
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Save = preload("res://scripts/systems/save.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Settings = preload("res://scripts/ui/settings_view.gd")
const Works3D = preload("res://scripts/world3d/works3d.gd")

var fails := 0


func check(what: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	Save.load_data()
	_bones()
	_digger()
	_sunlight()
	_shadows()
	await _town()
	_settings()
	print("fails: ", fails)
	quit(1 if fails > 0 else 0)


func _bones() -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 3
	for k in 300:
		var a := Vector3(rnd.randf(), rnd.randf(), rnd.randf())
		var b := a + Vector3(rnd.randf() - 0.5, rnd.randf() - 0.5, rnd.randf() - 0.5) * 1.6
		var e := IK.reach(a, b, 0.42, 0.40)
		var j := IK.joint(a, e, 0.42, 0.40, Vector3(1, 0, 0.1))
		check("no bone is stretched", absf(a.distance_to(j) - 0.42) < 0.01 and (absf(j.distance_to(e) - 0.40) < 0.01 or a.distance_to(b) < 0.03))
		check("the hand is where it should be, or as near as it gets", e.distance_to(b) < 0.001 or absf(a.distance_to(e) - 0.82) < 0.01)
		var t := IK.bone(a, j, Vector3(1, 0, 0))
		check("the bone runs from joint to joint", (t * Vector3.ZERO).distance_to(a) < 0.001 and (t * Vector3(0, -1, 0)).distance_to(j) < 0.001)
	check("a point in the joint itself does no harm", IK.joint(Vector3.ZERO, Vector3.ZERO, 0.4, 0.4, Vector3.RIGHT).is_finite())
	check("a bend along the limb does no harm", IK.joint(Vector3.ZERO, Vector3(0.5, 0, 0), 0.4, 0.4, Vector3.RIGHT).is_finite())
	for k in 40:                                   # the foot stands still on the street while the body moves on
		var p := k / 100.0
		var half := Crowd.STEP
		var one := p * 4.0 * half + IK.gait(p, half).x
		var two := (p + 0.05) * 4.0 * half + IK.gait(p + 0.05, half).x
		check("standing foot does not slide", absf(one - two) < 0.001 and IK.gait(p, half).y == 0.0)
	check("the other foot is lifted", IK.gait(0.75, 0.3).y > 0.05)
	check("the step closes", IK.gait(0.4999, 0.3).distance_to(IK.gait(0.5001, 0.3)) < 0.01 and IK.gait(0.9999, 0.3).distance_to(IK.gait(0.0, 0.3)) < 0.01)
	var c := Crowd.new()
	root.add_child(c)
	for look in Crowd.LOOKS:
		c.person(look, Vector3.ZERO, 0.3, 0.0, 1.2)
		c.person(look, Vector3.ZERO, 0.3, 0.0, 0.0, 1.0, 0.3, [Vector3(0.4, 1.0, 0), null])
	c.dog(Vector3.ZERO, 0.0, 0.2)
	check("two legs and two arms for everybody", c._n["limb_thigh"] == Crowd.LOOKS.size() * 4 and c._n["limb_fore"] == Crowd.LOOKS.size() * 4)
	c.flush()
	c.free()


## Where the teeth of the bucket are for a pose of the digger, put together like Machines.excavator does it.
func _tip(p: Array, tool: Vector2) -> Vector2:
	var boom := Vector2.from_angle(p[1])
	var b := Vector2(Machines.BOOM.x, Machines.BOOM.y).rotated(p[1])
	var s := b + Vector2(Machines.STICK, 0).rotated(p[1] + p[2])
	return s + tool.rotated(p[1] + p[2] + p[3]) + Vector2(0, Machines.FOOT)


func _digger() -> void:
	check("the arm of the model has the measures of the code", absf(Models.place("ex_stick").x - Machines.BOOM.x) < 0.01 and absf(Models.place("ex_bucket").x - Machines.STICK) < 0.01
		and absf(Models.place("ex_boom").y + Models.place("excavator_top").y - Machines.FOOT) < 0.01)
	for q in Machines.DIG:
		var p := Machines.pose(q[0], Vector2(q[1], q[2]), q[3], Machines.TEETH)
		check("the teeth reach every point of their way", _tip(p, Machines.TEETH).distance_to(Vector2(q[1], q[2])) < 0.02)
	var low := 9.0
	for k in 200:
		var p := Machines.digging(k * 0.02, 0.42)
		low = minf(low, _tip(p, Machines.TEETH).y)
	check("it digs into the ground", low < -0.2 and low > -0.6)
	for k in 60:
		var y := _tip(Machines.breaking(k * 0.11), Vector2(0.05, -1.85)).y
		check("the chisel stands on the stone", y > -0.01 and y < 0.12)


func _sunlight() -> void:
	var noon := Air.sunlight(0.9)
	var dusk := Air.sunlight(0.05)
	check("the sun is white at noon and red in the evening", noon.b > 0.7 and dusk.b < 0.3 and dusk.r == 1.0)
	var up := Air.scatter(Vector3.UP, Vector3(0.5, 0.8, 0.2).normalized(), 9.0)
	check("the sky is blue", up.b > up.g and up.g > up.r and up.b > up.r * 3.0)
	var low := Vector3(1, 0.04, 0).normalized()
	var red := Air.scatter(Vector3(1, 0.06, 0), low, 9.0)
	check("and orange around the low sun", red.r > red.g and red.g > red.b)
	var code := (load("res://shaders/sky.gdshader") as Shader).code
	check("the sky and the lamp count with the same air", code.contains("vec3(0.0058, 0.0135, 0.0331)") and code.contains("MIE = 0.0040") and Air.RAY == Vector3(0.0058, 0.0135, 0.0331))


## Every model with more than one material has its melted twin, and the twin has the shape of the model.
func _shadows() -> void:
	var made: Dictionary = (load(Models.SHADOWS) as Resource).get_meta("solids")
	for n in Models.names():
		var me: Mesh = Models.mesh(n)
		if me.get_surface_count() < 2:
			continue
		var all := AABB()
		var first := true
		for s in me.get_surface_count():
			var m := me.surface_get_material(s)
			if Models._soft(m) or m is StandardMaterial3D and (m as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				continue
			var pts: PackedVector3Array = me.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for p in pts:
				all = AABB(p, Vector3.ZERO) if first else all.expand(p)
				first = false
		if first:
			continue
		check("shadow twin of %s (run tools/dev3d/make_shadows.gd)" % n, made.has(n))
		if made.has(n):
			var b: AABB = (made[n] as Mesh).get_aabb()
			check("shadow of %s has its shape (run tools/dev3d/make_shadows.gd)" % n, b.position.distance_to(all.position) < 0.03 and b.size.distance_to(all.size) < 0.03)


func _town() -> void:
	var sim = Sim.new()
	sim.setup(D.stage_by_id(15).duplicate(true), 7)
	var bot = load("res://tools/dev/bot.gd").new(sim)
	for k in 1500:
		sim.update(0.05)
		if k % 10 == 0:
			sim.money = 100000
			bot.step()
	var town := Town3D.new()
	root.add_child(town)
	town.setup(sim)
	await process_frame
	check("the town has its map for the rays", town.rays.tex != null)
	var im: Image = town.rays.image
	check("one block of rows for walls, boxes, roofs and ground", im.get_size() == Vector2i(40, 88))
	var g = sim.garages[0]
	var c := Vector2i(g.x, g.y + 1)
	check("a garage stands in it", im.get_pixel(c.x, c.y).a * 32.0 > 3.0 and im.get_pixel(c.x, c.y + 44).a < 0.5)
	for i in sim.NCELLS:
		if sim.road[i] > 0 and sim.bld[i] < 0:
			check("nothing stands on a street", im.get_pixel(i % 40, i / 40).a == 0.0)
	for w: float in [0.0, 1.0]:
		town.hour = 12.0 if w == 0.0 else 23.0
		town._hour_t = 0.0
		for k in 5:
			sim.update(0.05)
			town.refresh(0.05, 0.05)
	check("birds, people and cars in the crowds", town.life.crowd._mm.has("person_0") or town.life.crowd._mm.size() > 3)
	check("a moving camera keeps the picture sharp", town.env.world.compositor == null and not Save.DEFAULT_SETTINGS.has("motion_blur"))
	check("ACES", town.env.env.tonemap_mode == Environment.TONE_MAPPER_ACES)
	# the camera turns on the shortest way, also over the south
	var rig: Rig = town.rig
	rig.auto_tilt = false
	rig.pitch = 0.6
	rig.yaw = 3.0
	rig.snap()
	rig.yaw = -3.0
	rig.update(0.03)
	check("the camera takes the short way round", absf(rig.s_yaw) > 3.0)
	for k in 90:
		rig.update(0.03)
	check("and arrives", absf(angle_difference(rig.s_yaw, -3.0)) < 0.01 and absf(rig.s_pitch - 0.6) < 0.01)
	town.free()


func _settings() -> void:
	var was: Dictionary = Save.data["settings"].duplicate(true)
	for lang in ["ar", "en"]:
		Save.set_setting("lang", lang)
		for k in ["set.rays"]:
			check("%s has a text in %s" % [k, lang], Tr.t(k) != k)
	for k in ["rays"]:
		check(k + " is on by default", Save.DEFAULT_SETTINGS[k] == true)
	var v := Settings.new()
	root.add_child(v)
	var b: Button = v._onoff("rays")
	b.pressed.emit()
	check("the switch turns the rays off", not bool(Save.get_setting("rays")))
	b.pressed.emit()
	check("and on again", bool(Save.get_setting("rays")))
	b.free()
	v.free()
	for k in was:
		Save.set_setting(k, was[k])
