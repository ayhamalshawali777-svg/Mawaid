extends SceneTree
## Pushes touch / mouse events through the REAL viewport pipeline (GUI first, then _unhandled_input)
## against the actual main scene. Run: xvfb-run godot --path . --rendering-driver opengl3 -s tools/real_input_test.gd
var main
var frame := 0
var game
var phase_step := 0

func _init() -> void:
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
		game = main.cur
	elif frame == 10:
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
		var b2 := _roads()
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = _cp(4, 14)
		root.push_input(e)
		var mm := InputEventMouseMotion.new()
		mm.position = _cp(10, 14)
		root.push_input(mm)
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = false
		e.position = _cp(10, 14)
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
		quit()
	return false
