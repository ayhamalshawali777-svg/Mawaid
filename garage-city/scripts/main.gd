extends Control
## Screen manager: menu <-> game.

const Menu = preload("res://scripts/menu.gd")
const Game = preload("res://scripts/game.gd")
const Ui = preload("res://scripts/ui.gd")
const Save = preload("res://scripts/save.gd")

var cur: Node = null


func _ready() -> void:
	theme = Ui.theme()
	Save.load_data()
	_show_menu()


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
