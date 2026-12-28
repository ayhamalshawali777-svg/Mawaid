extends SceneTree
## Pushes touch / mouse events through the REAL viewport pipeline (GUI first, then _unhandled_input)
## against the actual main scene. Run: xvfb-run godot --path . --rendering-driver opengl3 -s tools/tests/real_input_test.gd
var main
var frame := 0
var game
var phase_step := 0

func _init() -> void:
	(load("res://scripts/core/levels.gd") as GDScript).set("test_full_area", true)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _cp(x: int, y: int) -> Vector2:
	return game.MAP_OFF + Vector2((x + 0.5) * 38, (y + 0.5) * 38)

## Roads are planned first: approve the plan and let the crew finish before counting.
func _roads() -> int:
	game.confirm_plan()
	for k in 400:
		game.build.update(0.05)
	var n := 0
	for i in game.sim.NCELLS:
		if game.sim.road[i] > 0:
			n += 1
	return n

func _touch(pressed: bool, pos: Vector2, idx := 0) -> void:
	var t := InputEventScreenTouch.new()
	t.index = idx
	t.pressed = pressed
	t.position = pos
	root.push_input(t)
	# the engine also synthesises an emulated mouse event (device -1) from touch
	var m := InputEventMouseButton.new()
	m.device = InputEvent.DEVICE_ID_EMULATION
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = pressed
	m.position = pos
	root.push_input(m)

func _drag(pos: Vector2, idx := 0) -> void:
	var d := InputEventScreenDrag.new()
	d.index = idx
	d.position = pos
	root.push_input(d)
	var m := InputEventMouseMotion.new()
	m.device = InputEvent.DEVICE_ID_EMULATION
	m.position = pos
	root.push_input(m)

func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		main._start(2)
	elif frame == 10:
		game = main.cur
		game._start_play()
	elif frame == 15:
		game.zoom = 1.0
		game.pan = Vector2.ZERO
		game._select_tool("road")
		var b := _roads()
		_touch(true, _cp(4, 12))
		for x in range(5, 12):
			_drag(_cp(x, 12))
		_touch(false, _cp(11, 12))
		print("TOUCH roads added: ", _roads() - b)
		print("tool released after the plan was built: ", game.tool == "", " (expect true)")
		game._select_tool("road")
		var b2 := _roads()
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = _cp(14, 14)
		root.push_input(e)
		var mm := InputEventMouseMotion.new()
		mm.position = _cp(20, 14)
		root.push_input(mm)
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = false
		e.position = _cp(20, 14)
		root.push_input(e)
		print("MOUSE roads added: ", _roads() - b2)
		# wheel zoom
		var w := InputEventMouseButton.new()
		w.button_index = MOUSE_BUTTON_WHEEL_UP
		w.pressed = true
		w.position = Vector2(640, 360)
		root.push_input(w)
		root.push_input(w)
		print("wheel zoom: ", game.zoom, " (expect > 1)")
		game.zoom = 1.0
		game.pan = Vector2.ZERO
		# pinch with two fingers: zoom in, no roads built
		var b3 := _roads()
		_touch(true, Vector2(600, 360), 0)
		_touch(true, Vector2(680, 360), 1)
		for k in range(1, 6):
			_drag(Vector2(600 - k * 20, 360), 0)
			_drag(Vector2(680 + k * 20, 360), 1)
		_touch(false, Vector2(500, 360), 0)
		_touch(false, Vector2(780, 360), 1)
		print("pinch zoom: ", game.zoom, " roads added: ", _roads() - b3, " (expect >1 and 0)")
		# build under zoom: pick a visible cell and drag across 4 cells
		var cell0: Vector2i = game.cell_at(Vector2(640, 300))
		var sp := func(cx: int, cy: int) -> Vector2:
			return game.map_pos() + Vector2((cx + 0.5) * 38, (cy + 0.5) * 38) * game.zoom
		print("tool released after the mouse plan: ", game.tool == "", " (expect true)")
		game._select_tool("road")
		var b4 := _roads()
		_touch(true, sp.call(cell0.x, cell0.y))
		_drag(sp.call(cell0.x + 3, cell0.y))
		_touch(false, sp.call(cell0.x + 3, cell0.y))
		print("zoomed build roads added: ", _roads() - b4, " (expect 4)")
		# a quick pan with two fingers
		var p0: Vector2 = game.pan
		_touch(true, Vector2(600, 360), 0)
		_touch(true, Vector2(680, 360), 1)
		_drag(Vector2(560, 340), 0)
		_drag(Vector2(640, 340), 1)
		_touch(false, Vector2(560, 340), 0)
		_touch(false, Vector2(640, 340), 1)
		print("pan moved: ", game.pan != p0)
		# plain pointer: a one-finger / mouse drag moves the map and builds nothing
		print("tool after zoomed build: '", game.tool, "' (expect '')")
		game.zoom = 2.0
		game.pan = Vector2(-100, -100)
		game._clamp_pan()
		var p1: Vector2 = game.pan
		var br := _roads()
		_touch(true, Vector2(600, 300))
		_drag(Vector2(500, 260))
		_drag(Vector2(450, 240))
		_touch(false, Vector2(450, 240))
		print("pointer drag moved map: ", game.pan != p1, " roads added: ", _roads() - br, " (expect true and 0)")
		# a single-use tool puts itself back after a good placement, but stays after a failed one
		game._select_tool("signal")
		var rd := -1
		for i in game.sim.NCELLS:
			if game.sim.road[i] > 0:
				rd = i
				break
		game.sim.money = 500
		var bad: Vector2i = Vector2i(0, 0)
		game._apply("signal", bad, true)
		print("failed placement keeps tool: ", game.tool == "signal", " (expect true)")
		game.release_tool()
		game._select_tool("road")
		game._select_tool("road")
		print("second tap on the same tool puts it back: ", game.tool == "", " (expect true)")
		# double-tap on the empty map toggles between the whole map and a close-up
		game.release_tool()
		game.zoom = 1.5
		game._press_now(Vector2(640, 300), "")
		game._release()
		game._press_now(Vector2(640, 300), "")
		game._release()
		print("double-tap fits the map: ", is_equal_approx(game.zoom, game.zoom_min), " (expect true)")
		game._press_now(Vector2(640, 300), "")
		game._release()
		game._press_now(Vector2(640, 300), "")
		game._release()
		print("second double-tap zooms in: ", game.zoom > 1.2, " (expect true)")
		# good garage placement releases the tool
		game.zoom = 1.0
		game.pan = Vector2.ZERO
		game._clamp_pan()
		game.sim.money = 900
		var spot := Vector2i(-1, -1)
		for yy in range(2, 14):
			for xx in range(2, 30):
				if spot.x < 0 and game.sim.can_place_garage(xx, yy - 1):
					spot = Vector2i(xx, yy)
		game._select_tool("g0")
		var nb: int = game.sim.buildings.size()
		game._press_now(_cp(spot.x, spot.y), "")
		game._release()
		var m_before: int = game.sim.money
		print("garage only planned by the tap: ", game.sim.buildings.size() == nb and game.pending_tool == "g0" and game.sim.money == m_before, " (expect true)")
		game.confirm_plan()
		var gsteps := 0
		while not game.build.sites.is_empty() and gsteps < 1000:
			game.build.update(0.05)
			gsteps += 1
		print("garage placed: ", game.sim.buildings.size() > nb, " tool released: ", game.tool == "" and game.pending_tool == "", " (expect true true)")
		quit()
	return false
