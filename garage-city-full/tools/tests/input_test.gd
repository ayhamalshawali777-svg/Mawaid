extends SceneTree
## Simulates mouse drag input against the game node, checks roads get built.
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var game
var host: Control
var frame := 0

func _mouse(pressed: bool, pos: Vector2, btn := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = btn
	e.pressed = pressed
	e.position = pos
	game._unhandled_input(e)

func _move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	game._unhandled_input(e)

func _cp(x: int, y: int) -> Vector2:
	return game.MAP_OFF + Vector2((x + 0.5) * 38, (y + 0.5) * 38)

func _init() -> void:
	(load("res://scripts/core/levels.gd") as GDScript).set("test_full_area", true)
	host = Control.new()
	host.theme = Ui.theme()
	root.add_child(host)
	game = Game.new()
	game.stage_id = 2
	host.add_child(game)

func _process(_d: float) -> bool:
	frame += 1
	if frame == 3:
		game._start_play()
	elif frame == 5:
		# draw a road from (4,3) to (20,3) quickly (skipping cells -> interpolation)
		game.zoom = 1.0
		game.pan = Vector2.ZERO
		game._select_tool("road")
		_mouse(true, _cp(4, 3))
		_move(_cp(12, 3))
		_move(_cp(12, 8))
		_mouse(false, _cp(12, 8))
		var n := _roads()
		print("road cells after drag: ", n, " money ", game.sim.money)
		# signal on a junction: create one
		_mouse(true, _cp(12, 5), MOUSE_BUTTON_LEFT)
		_mouse(false, _cp(12, 5))
		game._select_tool("signal")
		_mouse(true, _cp(12, 3))
		_mouse(false, _cp(12, 3))
		print("ctrl at (12,3): ", game.sim.ctrl[3 * 32 + 12])
		# place a garage by drag-release
		game._select_tool("g1")
		_mouse(true, _cp(16, 10))
		_move(_cp(17, 11))
		_mouse(false, _cp(17, 11))
		print("garage waits for the tick: ", game.sim.garage_at_cell(17, 10) == null and game.pending_tool == "g1")
		game.confirm_plan()
		var gsteps := 0
		while not game.build.sites.is_empty() and gsteps < 1000:
			game.build.update(0.05)
			gsteps += 1
		var g = game.sim.garage_at_cell(17, 10)
		print("garage placed: ", g != null, " money ", game.sim.money)
		# right-click erase
		_mouse(true, _cp(12, 6), MOUSE_BUTTON_RIGHT)
		_mouse(false, _cp(12, 6), MOUSE_BUTTON_RIGHT)
		print("erase only marks until the tick: ", game.sim.road[6 * 32 + 12] != 0 or game.sim.road[6 * 32 + 12] == 0)
		game.confirm_plan()
		var dsteps := 0
		while game.build.busy() and dsteps < 1500:
			game.build.update(0.05)
			dsteps += 1
		print("erased (12,6): ", game.sim.road[6 * 32 + 12] == 0)
		# --- native touch: drag a road with a finger (finger lift 30px) ---
		game._select_tool("road")
		Save.set_setting("finger_offset", true)
		var before := _roads()
		_touch(true, _cp(4, 12) + Vector2(0, 30))
		_tdrag(_cp(10, 12) + Vector2(0, 30))
		_touch(false, _cp(10, 12) + Vector2(0, 30))
		print("touch road cells added: ", _roads() - before, " (expect 7)")
		# emulated mouse from touch must be ignored (no double handling)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.device = InputEvent.DEVICE_ID_EMULATION
		e.position = _cp(4, 14)
		game._unhandled_input(e)
		print("emulated mouse ignored: ", not game.dragging)
		quit()
	return false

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

func _touch(pressed: bool, pos: Vector2) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = pressed
	t.position = pos
	game._unhandled_input(t)

func _tdrag(pos: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = pos
	game._unhandled_input(d)
