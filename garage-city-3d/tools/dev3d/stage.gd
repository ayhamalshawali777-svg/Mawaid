extends SceneTree
## Pictures of a stage in 3D:  -s tools/dev3d/stage.gd -- out stage seconds [k=v ...] shot shot ...
## A shot is yaw,pitch,dist[,fx,fz[,hour]] (degrees, metres; dist 0 = the whole town; pitch 0 = automatic). Options: weather=, quality=, tram=1, park=1
const Town3D = preload("res://scripts/world3d/town3d.gd")
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Save = preload("res://scripts/systems/save.gd")


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var opt := {}
	var shots: Array = []
	for k in range(3, a.size()):
		if a[k].contains("="):
			opt[a[k].get_slice("=", 0)] = a[k].get_slice("=", 1)
		else:
			shots.append(Array(a[k].split_floats(",")))
	var st: Dictionary = D.stage_by_id(int(a[1])).duplicate(true)
	if opt.has("weather"):
		st["weather"] = opt["weather"]
	Save.load_data()
	Save.data["settings"]["quality"] = int(opt.get("quality", 1))
	var sim = Sim.new()
	sim.setup(st, 7)
	var bot = load("res://tools/dev/bot.gd").new(sim)
	if opt.has("tram"):
		load("res://tools/dev3d/lay_tram.gd").new().step(sim)
	for k in int(float(a[2]) / 0.05):
		sim.update(0.05)
		if k % 10 == 0:
			sim.money = 100000
			bot.step()
	var town := Town3D.new()
	root.add_child(town)
	var t0 := Time.get_ticks_msec()
	town.setup(sim)
	print("setup ms ", Time.get_ticks_msec() - t0, " cars ", sim.cars.size(), " town ", town.ground.rect, " far ", town.rig.far)
	var n := 0
	for s in shots:
		var rig = town.rig
		rig.yaw = deg_to_rad(s[0])
		rig.dist = s[2] if s[2] > 0.0 else rig.far
		rig.auto_tilt = s[1] == 0.0
		if s[1] != 0.0:
			rig.pitch = deg_to_rad(s[1])
		if s.size() > 4:
			rig.focus = Vector3(s[3], 0, s[4])
			if s[3] < 0.0:                       # -1 a bridge, -2 a station, -3 a garage, -4 a crossing of rail and road, -5 a venue; fz = which one
				var hits: Array = []
				for i in sim.NCELLS:
					if [sim.ctrl[i] == 3, sim.stop[i] > 0, sim.bld[i] >= 0 and sim.buildings[sim.bld[i]].kind == "garage", sim.rail[i] > 0 and sim.road[i] > 0, sim.bld[i] >= 0 and sim.buildings[sim.bld[i]].kind == "landmark"][int(-s[3]) - 1]:
						hits.append(i)
				if not hits.is_empty():
					var i: int = hits[int(s[4]) % hits.size()]
					rig.focus = Vector3((i % 40 + 0.5) * 8.0, 0, (i / 40 + 0.5) * 8.0)
		town.hour = s[5] if s.size() > 5 else -1.0
		town._hour_t = 0.0
		for k in 2:
			sim.update(0.05)
			town.refresh(0.05, 0.05)
			rig.snap()
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%d.png" % [a[0], n])
		n += 1
		print("shot ", n, " at ", Time.get_ticks_msec(), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
