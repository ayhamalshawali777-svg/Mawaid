extends SceneTree
## Checks that the trees sway: xvfb-run godot --path . -s tools/tests/sway_test.gd
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var game
var frame := 0
var samples: Array = []


func _init() -> void:
	Save.set_setting("lang", "en")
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
	if frame >= 20 and frame % 20 == 0:
		var n = game.trees._nodes.values()
		samples.append([n.size(), n[0].skew, n[n.size() / 2].skew])
	if frame == 30:
		game.zoom = 3.2
		game.pan = Vector2(-600, -300)
		game._clamp_pan()
	if frame == 60 or frame == 90 or frame == 120:
		root.get_texture().get_image().save_png("%s/sway_%d.png" % [OS.get_environment("OUT"), frame])
	if frame == 140:
		var lo := 9.0
		var hi := -9.0
		for s in samples:
			lo = minf(lo, s[1])
			hi = maxf(hi, s[1])
		print("trees: ", samples[0][0], " skew samples: ", samples)
		print("sway range of tree 0: ", lo, " .. ", hi, " swaying=", hi - lo > 0.01)
		quit()
	return false
