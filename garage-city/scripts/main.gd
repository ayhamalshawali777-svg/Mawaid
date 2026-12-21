extends Control
## Screen manager: menu <-> game.

const Menu = preload("res://scripts/ui/menu.gd")
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")

var cur: Node = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # must not swallow touches meant for the map
	Engine.max_fps = 60
	get_tree().set_auto_accept_quit(false)
	theme = Ui.theme()
	Save.load_data()
	_show_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if cur != null and cur.has_method("on_back"):
			cur.on_back()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()


func _clear() -> void:
	if cur != null:
		cur.queue_free()
		cur = null


func _show_menu() -> void:
	_clear()
	var m := Menu.new()
	m.play_stage.connect(_start)
	add_child(m)
	cur = m


func _start(id: int) -> void:
	_clear()
	var g := Game.new()
	g.stage_id = id
	g.exit_menu.connect(_show_menu)
	g.go_stage.connect(_start)
	add_child(g)
	cur = g
