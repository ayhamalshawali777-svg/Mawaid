extends SceneTree
## Menu <-> stage navigation through the real main scene, with frame timings:
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/tests/nav_test.gd
var main
var frame := 0
var last := 0
var worst := 0.0
var fails := 0

func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1

func _init() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	if last > 0:
		worst = maxf(worst, (now - last) / 1000.0)
	last = now
	frame += 1
	match frame:
		10:
			check("menu shown first", main.cur == main.menu and main.menu.visible)
			main._start(3)
			check("veil up at once", main._veil.visible)
			main._start(4)       # a second tap while loading is ignored
		30:
			check("stage 3 running, veil gone", main.cur != main.menu and not main._veil.visible and main.cur.stage_id == 3)
			check("menu hidden meanwhile", not main.menu.visible)
			main.cur._start_play()
			main.cur._to_menu()
		40:
			check("back on the menu (same instance)", main.cur == main.menu and main.menu.visible and not main._busy)
			check("old stage freed", root.find_children("*", "Node2D", true, false).size() < 400)
			main._start(8)
		60:
			check("stage 8 running", main.cur != main.menu and main.cur.stage_id == 8)
			main.cur._to_menu()
		70:
			check("menu again", main.cur == main.menu and main.menu.screen == "home")
			main.menu._show_world()
			main.menu._show_settings()
			main.menu._show_home()
			print("worst frame ms: ", worst)
			print("fails: ", fails)
			return true
	return false
