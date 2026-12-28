extends SceneTree
## Pictures of building work:  -s tools/dev3d/work.gd -- out what t1,t2,...   what: garage road rail bridge demo ruin fit stop tram house
const Town3D = preload("res://scripts/world3d/town3d.gd")
const Sim = preload("res://scripts/core/sim.gd")
const Con = preload("res://scripts/game/construction.gd")
const D = preload("res://scripts/core/data.gd")
const Save = preload("res://scripts/systems/save.gd")

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	Save.load_data()
	Save.data["settings"]["quality"] = 1
	var st: Dictionary = D.stage_by_id(22 if a[1] in ["rail", "stop", "tram"] else 23 if a[1] == "bridge" else 10).duplicate(true)
	st["weather"] = "clear"
	var sim = Sim.new()
	sim.setup(st, 7)
	sim.money = 100000
	var build = Con.new()
	build.setup(sim)
	var ar: Rect2i = sim.area
	var at := Vector2i(-1, -1)
	for y in range(ar.position.y + 2, ar.end.y - 2):
		for x in range(ar.position.x + 2, ar.end.x - 8):
			var ok := at.x < 0
			for yy in range(y - 1, y + 3):
				for xx in range(x - 1, x + 8):
					if sim.bld[sim.idx(xx, yy)] >= 0:
						ok = false
			if ok:
				at = Vector2i(x, y)
	print("spot ", at)
	if a[1] != "bridge":
		for yy in range(at.y - 1, at.y + 3):
			for xx in range(at.x - 1, at.x + 8):
				var i: int = sim.idx(xx, yy)
				sim.road[i] = 0
				sim.ctrl[i] = 0
				sim.terrain[i] = 0
		sim.net_ver += 1
	var look := at
	var dist := 34.0
	match a[1]:
		"garage":
			print(build.start_site(int(a[3]) if a.size() > 3 else 1, at.x + 2, at.y))
			look = at + Vector2i(3, 1)
		"road", "rail":
			for k in 7:
				print(build.plan_add(at.x + k, at.y + 1, 1) if a[1] == "road" else build.plan_add_rail(at.x + k, at.y + 1))
			print(build.confirm())
			look = at + Vector2i(3, 1)
			dist = 40.0
		"demo":
			for k in 7: sim.build("road", at.x + k, at.y + 1)
			for k in 7: build.plan_add_demo(at.x + k, at.y + 1, k == 0)
			print(build.confirm())
			look = at + Vector2i(3, 1)
		"ruin":
			sim.build("g2", at.x + 2, at.y)
			print(build.plan_add_demo(at.x + 2, at.y, true), build.confirm())
			look = at + Vector2i(3, 1)
		"fit":
			for k in 5: sim.build("road", at.x + k, at.y + 1)
			for k in 3: sim.build("road", at.x + 2, at.y + k)
			print(build.start_fixture(1, at.x + 2, at.y + 1))
			look = at + Vector2i(2, 1)
			dist = 26.0
		"stop", "tram":
			for k in 8: sim.build("rail", at.x + k, at.y + 1)
			sim.build("stop", at.x + 2, at.y + 2)
			sim.build("stop", at.x + 6, at.y + 2)
			print(build.start_extra(a[1], at.x + 4, at.y + (0 if a[1] == "stop" else 1)))
			look = at + Vector2i(4, 1)
		"house":
			for k in 5: sim.build("road", at.x + k, at.y + 1)
			var h = sim._add_house(at.x + 2, at.y)
			h.build_dur = 8.0
			h.build_t = 8.0
			sim.net_ver += 1
			look = at + Vector2i(2, 0)
			dist = 20.0
		"bridge":
			var i: int = sim.terrain.find(1)
			for q in sim.NCELLS:
				if sim.terrain[q] == 1 and q % 40 > ar.position.x + 3 and q / 40 > ar.position.y + 5 and sim.terrain[q - 1] != 1:
					i = q
					break
			var x: int = i % 40
			var y: int = i / 40
			print(build.plan_add(x - 1, y, 1))
			while sim.terrain[sim.idx(x, y)] == 1:
				print(build.plan_add_bridge(x, y))
				x += 1
			print(build.plan_add(x, y, 1), build.confirm())
			look = Vector2i(i % 40 + 1, y)
	var town := Town3D.new()
	root.add_child(town)
	town.hour = 15.0
	town.setup(sim, build)
	var rig = town.rig
	rig.focus = Vector3((look.x + 0.5) * 8, 0, (look.y + 0.5) * 8)
	rig.dist = dist
	rig.auto_tilt = false
	rig.pitch = 0.62
	rig.yaw = 0.5
	var now := 0.0
	var n := 0
	for ts in a[2].split_floats(","):
		while now < ts:
			sim.update(0.05)
			build.update(0.05)
			if a[1] in ["garage", "house", "ruin", "fit"]: pass
			now += 0.05
			town.works.update(0.05)
			town.roads.update()
		for k in 2:
			town.refresh(0.05, 0.05)
			rig.snap()
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%d.png" % [a[0], n])
		n += 1
	quit()
