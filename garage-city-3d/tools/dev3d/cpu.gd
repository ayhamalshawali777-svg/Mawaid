extends SceneTree
## What one frame costs the processor, part by part, in a busy town:  godot --headless --path . -s tools/dev3d/cpu.gd -- [stage] [seconds]
const Game = preload("res://scripts/game/game.gd")

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var g := Game.new()
	g.stage_id = int(a[0]) if a.size() > 0 else 30
	g.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(g)
	g._start_play()
	var bot = load("res://tools/dev/bot.gd").new(g.sim)
	for k in int((float(a[1]) if a.size() > 1 else 150.0) / 0.05):
		g.sim.update(0.05)
		if k % 10 == 0:
			g.sim.money = maxi(g.sim.money, 5000)
			bot.step()
	var t = g.town
	t.refresh(0.016, 0.016)
	var parts := {
		"sim": func(): g.sim.update(0.016), "roads": func(): t.roads.update(), "rails": func(): t.rails.update(t.t), "nature": func(): t.nature.update(),
		"buildings": func(): t.buildings.update(0.016, t.t), "cars": func(): t.cars.update(0.016, t.t), "life": func(): t.life.update(0.016, t.t, 0.0),
		"works": func(): t.works.update(0.016), "light": func(): t._light(), "rig": func(): t.rig.update(0.016), "game": func(): g._process(0.016)}
	print("cars ", g.sim.cars.size(), " buildings ", g.sim.buildings.size())
	for n in parts:
		var most := 0
		var sum := 0
		for k in 200:
			var t0 := Time.get_ticks_usec()
			parts[n].call()
			var d := Time.get_ticks_usec() - t0
			sum += d
			most = maxi(most, d)
		print("%-10s average %6.2f ms   longest %7.2f ms" % [n, sum / 200000.0, most / 1000.0])
	quit()
