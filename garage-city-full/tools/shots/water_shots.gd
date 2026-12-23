extends SceneTree
## Water close-ups over time: xvfb-run godot --path . -s tools/shots/water_shots.gd -- <outdir>   (STAGE, WEATHER optional)
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var out := "/tmp"
var frame := 0
var host: Control
var game


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	Save.set_setting("lang", "en")
	Ui.refresh_font()
	host = Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	game = Game.new()
	game.stage_id = int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 5
	host.add_child(game)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		game._start_play()
		game.speed = 1
		game.zoom = float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 2.2
		var wc := Vector2(7, 11)
		for i in game.sim.NCELLS:
			if game.sim.terrain[i] == 1 and i % 32 > 3:
				wc = Vector2(i % 32, i / 32)
				break
		game.pan = Vector2(640, 330) - game.MAP_OFF - (wc + Vector2(1.5, 1.5)) * 38.0 * game.zoom
		game._clamp_pan()
	if frame == 40 or frame == 100:
		root.get_texture().get_image().save_png("%s/w%d.png" % [out, frame])
		print("saved ", frame)
	return frame > 101
