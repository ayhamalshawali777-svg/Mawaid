extends SceneTree
## Simulates mouse drag input against the game node, checks roads get built.
const Game = preload("res://scripts/game.gd")
const Ui = preload("res://scripts/ui.gd")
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
		game._select_tool("road")
		_mouse(true, _cp(4, 3))
		_move(_cp(12, 3))
		_move(_cp(12, 8))
		_mouse(false, _cp(12, 8))
		var n := 0
		for i in game.sim.NCELLS:
			if game.sim.road[i] > 0:
				n += 1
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
		var g = game.sim.garage_at_cell(17, 10)
		print("garage placed: ", g != null, " money ", game.sim.money)
		# right-click erase
		_mouse(true, _cp(12, 6), MOUSE_BUTTON_RIGHT)
		_mouse(false, _cp(12, 6), MOUSE_BUTTON_RIGHT)
		print("erased (12,6): ", game.sim.road[6 * 32 + 12] == 0)
		quit()
	return false
