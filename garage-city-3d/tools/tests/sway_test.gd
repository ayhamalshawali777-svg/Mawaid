extends SceneTree
## Checks that the trees are drawn and sway: xvfb-run godot --path . -s tools/tests/sway_test.gd
## Everything but the trees is hidden, so any change between two pictures is the wind.
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var game
var frame := 0
var first: Image


func _init() -> void:
	Save.set_setting("lang", "en")
	Save.set_setting("fx", true)
	Ui.refresh_font()
	var host := Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	game = Game.new()
	game.stage_id = 1
	host.add_child(game)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		game._start_play()
		for n in game.stage_root.get_children():
			if n != game.trees and n is CanvasItem:
				n.visible = false
		game.hud.visible = false
	if frame == 40:
		first = root.get_texture().get_image()
	if frame == 85:
		var b := root.get_texture().get_image()
		var diff := 0
		for y in range(70, 580, 3):
			for x in range(0, 1280, 3):
				if first.get_pixel(x, y).is_equal_approx(b.get_pixel(x, y)) == false:
					diff += 1
		var fails: int = int(game.trees.plants.is_empty()) + int(diff < 50)
		print("trees: %d, moving samples: %d" % [game.trees.plants.size(), diff])
		print("fails: %d" % fails)
		quit()
	return false
