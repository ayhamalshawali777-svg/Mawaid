extends SceneTree
## Finds hangs: starts the real game, opens a stage, lets a city grow while roads and garages are planned and confirmed,
## and lists every frame that took much longer than usual together with what had just happened.
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/dev/hitch.gd -- [stage]
const Bot = preload("res://tools/dev/bot.gd")
var main
var frame := 0
var last := 0
var what := "start"
var stage := 18
var times: Array = []
var play := 0
var slow: Array = []
var phase := "menu"


func _init() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		stage = int(OS.get_cmdline_user_args()[0])
	var t := Time.get_ticks_usec()
	main = load("res://main.tscn").instantiate()
	print("load main scene %.0f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.add_child(main)
	last = Time.get_ticks_usec()


func _report(name: String) -> void:
	if times.is_empty():
		return
	var s := times.duplicate()
	s.sort()
	print("%-8s frames %d  median %.1f ms  99%% %.1f ms  longest %.0f ms" % [name, s.size(), s[s.size() / 2], s[int(s.size() * 0.99)], s[-1]])
	slow.sort_custom(func(a, b): return a[0] > b[0])
	for e in slow.slice(0, 12):
		print("    %4.0f ms  frame %d  after: %s" % e)
	times.clear()
	slow.clear()


func _process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	var ms := (now - last) / 1000.0
	last = now
	frame += 1
	times.append(ms)
	if ms > 28.0:
		slow.append([ms, frame, what])
	what = ""
	if phase == "menu" and frame == 90:
		_report("menu")
		phase = "loading"
		Engine.max_fps = 0
		main._start(stage)
		what = "start stage"
	elif phase == "loading" and main.cur != null and main.cur != main.menu and not main._busy:
		_report("loading")
		phase = "play"
		play = 0
		main.cur._start_play()
	elif phase == "play":
		_play(main.cur)
		play += 1
		if play == 900:
			_report("play")
			phase = "back"
			main.cur._to_menu()
			play = 0
			what = "leave stage"
	elif phase == "back":
		play += 1
		if play == 30:
			_report("back")
			return true
	return false


func _play(g) -> void:
	var sim = g.sim
	sim.money = maxi(sim.money, 900)
	sim.perk_choices = []
	sim.over = false
	sim.angry = 0
	if play == 0:                  # a city in full swing, not an empty map
		var bot = Bot.new(sim, 1.0)
		for i in 1200:
			sim.update(0.1)
			sim.money = maxi(sim.money, 300)
			sim.perk_choices = []
			if i % 20 == 0:
				bot.step()
		sim.over = false
		what = "city grown by the bot"
	if play % 60 == 20:            # a road from a random building towards another
		var a = sim.buildings[randi() % sim.buildings.size()]
		var b = sim.buildings[randi() % sim.buildings.size()]
		g._select_tool("road")
		g.planner.begin("road", Vector2i(a.x, a.y + a.h))
		g.planner.move(Vector2(b.x + 0.5, b.y + b.h + 0.5) * 38.0)
		g.planner.end()
		what = "plan road (%d)" % g.build.plan.size()
	elif play % 60 == 40:
		what = "confirm (%d tiles)" % g.build.plan.size()
		g.confirm_plan()
	elif play % 60 == 50:
		var bi: int = randi() % sim.garages.size() if not sim.garages.is_empty() else -1
		if bi >= 0:
			sim.net_ver += 1
			what = "network change"
