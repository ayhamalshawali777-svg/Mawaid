extends SceneTree
## Pictures of an emergency:  -s tools/dev3d/rescue.gd -- out stage amb|fire [quality=1] shot shot ...
## A shot is what:yaw,pitch,dist  with what = home (the building before anything happens) | leave | drive | care:<0..1> | back | in
const Town3D = preload("res://scripts/world3d/town3d.gd")
const Buildings3D = preload("res://scripts/world3d/buildings3d.gd")
const W3 = preload("res://scripts/world3d/w3.gd")
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Save = preload("res://scripts/systems/save.gd")


func _init() -> void:
	_go.call_deferred()


func _at(e, what: String, done: float) -> bool:
	match what:
		"home":
			return true
		"leave":
			return e.on and e.state == "go" and e.yard < 0.5
		"drive":
			return e.on and e.state == "go" and e.yard <= 0.0 and e.path.size() <= 3
		"care":
			return e.on and e.state == "care" and e.aside >= 1.0 and e.done() >= done
		"back":
			return e.on and e.state == "back"
		"in":
			return e.on and e.state == "in" and e.yard > 0.35
	return true


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	Save.load_data()
	Save.data["settings"]["quality"] = 1
	var st: Dictionary = D.stage_by_id(int(a[1])).duplicate(true)
	st["amb"] = a[2] == "amb"
	st["fire"] = a[2] == "fire"
	st["services"] = ["hospital", "firestation"]
	st["duration"] = 0
	st["goal"] = 0
	for k in ["max_angry", "max_acc", "max_cars"]:
		st[k] = 99999
	var sim = Sim.new()
	sim.setup(st, 7)
	var bot = load("res://tools/dev/bot.gd").new(sim)
	var e = sim.amb if a[2] == "amb" else sim.fire
	var town = null
	var n := 0
	for k in range(3, a.size()):
		var p: PackedStringArray = a[k].split(":")
		var v: Array = Array(p[p.size() - 1].split_floats(","))
		var steps := 0
		while (sim.time < 60.0 or not _at(e, p[0], float(p[1]) if p.size() > 2 else 0.0)) and steps < 12000:
			sim.update(0.05)
			steps += 1
			if steps % 10 == 0 and sim.time < 60.0:
				sim.money = 100000
				bot.step()
		if town == null:
			town = Town3D.new()
			root.add_child(town)
			if v.size() > 3:
				town.hour = float(v[3])
			town.setup(sim)
			town.ground.show_edge(0.0)
		var home = sim.service(e.KINDS[e.kind]["home"])
		var rig = town.rig
		rig.auto_tilt = false
		rig.focus = Buildings3D.middle(e.house) if p[0] == "care" else (Buildings3D.middle(home) if p[0] in ["home", "leave", "in"] else W3.p(e.pos))
		if p[0] in ["leave", "in"]:
			rig.focus = rig.focus.lerp(W3.p(e.pos), 0.4)
		rig.yaw = deg_to_rad(v[0]) + (W3.face(town.buildings.side(e.house if p[0] == "care" else home)) if p[0] != "drive" and p[0] != "back" else 0.0)
		rig.pitch = deg_to_rad(v[1])
		rig.dist = v[2]
		for f in (20 if p[0] == "care" else 3):         # flames and water need a moment to be there
			var still: float = 0.0 if p[0] != "care" else 0.05
			town.refresh(0.05, 0.05)
			if still > 0.0 and e.state == "care":
				sim.update(0.01)
			rig.snap()
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%d.png" % [a[0], n])
		print(n, " ", p[0], " t=", snappedf(sim.time, 0.1), " state ", e.state, " done ", snappedf(e.done(), 0.01), " flames ", snappedf(e.flames, 0.01), " saved ", e.saved, "/", e.missed)
		n += 1
	quit()
