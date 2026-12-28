extends SceneTree
## Mouse, wheel, keys and fingers go the real way (window -> buttons -> town) in the real main scene.
##   godot --headless --path . --resolution 1280x720 -s tools/tests/mouse_test.gd        (expect "fails: 0")
const Levels = preload("res://scripts/core/levels.gd")
var main
var game
var rig
var frame := 0
var fails := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1


func _init() -> void:
	Levels.test_full_area = true
	root.size = Vector2i(1280, 720)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func at(x: int, y: int) -> Vector2:
	return game.screen_of(Vector2(x + 0.5, y + 0.5) * 38.0)


## Roads are planned first: approve the plan and let the crew finish before counting.
func roads() -> int:
	game.confirm_plan()
	for k in 500:
		game.build.update(0.05)
	var n := 0
	for i in game.sim.NCELLS:
		n += int(game.sim.road[i] > 0)
	return n


func button(p: Vector2, down: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func move(p: Vector2, rel := Vector2.ZERO) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.relative = rel
	root.push_input(e, true)


func key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = down
		root.push_input(e, true)


func finger(p: Vector2, down: bool, id := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.pressed = down
	e.position = p
	root.push_input(e, true)


func slide(p: Vector2, id := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = id
	e.position = p
	root.push_input(e, true)


## Two free rows of cells for roads: the top left cell.
func room(w: int, h: int) -> Vector2i:
	var s = game.sim
	for y in range(s.area.position.y + 2, s.area.end.y - h - 1):
		for x in range(s.area.position.x + 2, s.area.end.x - w - 1):
			var ok := true
			for yy in range(y, y + h):
				for xx in range(x, x + w):
					var i: int = s.idx(xx, yy)
					if s.terrain[i] != 0 or s.road[i] != 0 or s.bld[i] >= 0 or game.build.obstacle(xx, yy) != "":
						ok = false
			if ok:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func stroke(a: Vector2i, b: Vector2i) -> void:
	button(at(a.x, a.y), true)
	for k in range(1, 9):
		move(at(a.x, a.y).lerp(at(b.x, b.y), k / 8.0))
	button(at(b.x, b.y), false)


func _process(_d: float) -> bool:
	frame += 1
	if frame < 2000 and main.cur == null:
		return false
	if game == null:
		if main.cur == main.menu and not main._busy:
			main._start(2)
		elif main.cur != main.menu and not main._busy:
			game = main.cur
			game._start_play()
			frame = 5000
		return frame > 4000 and game == null
	if frame == 5005:
		_test()
		print("fails: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false


func _test() -> void:
	rig = game.town.rig
	rig.snap()
	game.sim.money = 5000
	for c in [Vector2i(9, 7), Vector2i(20, 12), Vector2i(30, 6)]:
		check("cell under the pointer %s" % c, game.cell_at(at(c.x, c.y)) == c)
	rig.yaw = 0.7
	rig.snap()
	check("also when the town is turned", game.cell_at(at(20, 12)) == Vector2i(20, 12))
	rig.yaw = 0.0
	rig.snap()

	var r := room(6, 3)
	game._select_tool("road")
	var n0 := roads()
	stroke(r, r + Vector2i(5, 0))
	var n1 := roads()
	check("a stroke of the mouse builds six tiles (%d)" % (n1 - n0), n1 - n0 == 6)
	check("the tool is put back after the plan was built", game.tool == "")

	var d0: float = rig.dist
	button(Vector2(640, 360), true, MOUSE_BUTTON_WHEEL_UP)
	button(Vector2(640, 360), true, MOUSE_BUTTON_WHEEL_UP)
	check("the wheel brings the town closer", rig.dist < d0 * 0.9)
	rig.snap()
	r = room(6, 3)
	key(KEY_HOME)
	check("Home shows the whole town", rig.dist > d0 * 0.98)
	rig.dist = d0 * 0.5
	rig.focus = Vector3((r.x + 3) * 8.0, 0, (r.y + 1) * 8.0)
	rig.snap()
	game._select_tool("road")
	stroke(r + Vector2i(1, 1), r + Vector2i(4, 1))
	var n2 := roads()
	check("building in a close-up (%d)" % (n2 - n1), n2 - n1 == 4)

	var f0: Vector3 = rig.focus
	button(Vector2(640, 330), true)
	move(Vector2(560, 300))
	move(Vector2(500, 280))
	button(Vector2(500, 280), false)
	check("dragging without a tool moves the town and builds nothing", rig.focus.distance_to(f0) > 5.0 and roads() == n2)

	var y0: float = rig.yaw
	game._select_tool("road")
	button(Vector2(640, 330), true, MOUSE_BUTTON_RIGHT)
	move(Vector2(700, 330), Vector2(60, 0))
	move(Vector2(760, 330), Vector2(60, 0))
	button(Vector2(760, 330), false, MOUSE_BUTTON_RIGHT)
	check("the right button turns the town and keeps the tool", absf(rig.yaw - y0) > 0.1 and game.tool == "road")
	button(Vector2(640, 330), true, MOUSE_BUTTON_RIGHT)
	button(Vector2(640, 330), false, MOUSE_BUTTON_RIGHT)
	check("a right click puts the tool back", game.tool == "")
	game._select_tool("road")
	game._select_tool("road")
	check("the same tool twice puts it back", game.tool == "")
	game._select_tool("signal")
	game._apply("signal", Vector2i(0, 0), true)
	check("a failed placement keeps the tool", game.tool == "signal")
	game.release_tool()

	rig.yaw = 0.0
	game.town.rig.whole_town()
	rig.snap()
	var spot := Vector2i(-1, -1)
	for yy in range(4, 18):
		for xx in range(6, 32):
			if spot.x < 0 and game.sim.can_place_garage(xx, yy - 1):
				spot = Vector2i(xx, yy)
	var nb: int = game.sim.buildings.size()
	var m0: int = game.sim.money
	game._select_tool("g0")
	button(at(spot.x, spot.y), true)
	button(at(spot.x, spot.y), false)
	check("the click only marks the garage", game.sim.buildings.size() == nb and game.pending_tool == "g0" and game.sim.money == m0)
	key(KEY_ENTER)
	for k in 1000:
		if game.build.sites.is_empty():
			break
		game.build.update(0.05)
	check("Enter builds it", game.sim.buildings.size() == nb + 1 and game.pending_tool == "")

	var d1: float = rig.dist
	finger(Vector2(600, 360), true, 0)
	finger(Vector2(680, 360), true, 1)
	for k in range(1, 6):
		slide(Vector2(600 - k * 20, 360), 0)
		slide(Vector2(680 + k * 20, 360), 1)
	finger(Vector2(500, 360), false, 0)
	finger(Vector2(780, 360), false, 1)
	check("two fingers on a touch screen zoom", rig.dist < d1 * 0.8)
	key(KEY_ESCAPE)
	check("Esc opens the pause window", game.phase == "pause" or game.modal != null)
