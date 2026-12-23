extends SceneTree
## Screenshot driver: xvfb-run godot --path . -s tools/shots/shots.gd -- <out_dir>
const Game = preload("res://scripts/game/game.gd")
const Menu = preload("res://scripts/ui/menu.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Bot = preload("res://tools/dev/bot.gd")
const Save = preload("res://scripts/systems/save.gd")
const SettingsView = preload("res://scripts/ui/settings_view.gd")

var out := "/tmp"
var frame := 0
var step := 0
var host: Control
var game
var bot


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if OS.get_environment("LANG_SET") != "":
		Save.set_setting("lang", OS.get_environment("LANG_SET"))
		Ui.refresh_font()
	host = Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var m := Menu.new()
	host.add_child(m)
	step = 0


func _snap(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("saved ", name)


func _process(delta: float) -> bool:
	frame += 1
	if step == 0 and frame == 20:
		_snap("menu")
		host.get_child(0)._show_settings()
		step = 5
		frame = 0
	elif step == 5 and frame == 10:
		_snap("settings")
		host.get_child(0)._show_world()
		step = 6
		frame = 0
	elif step == 6 and frame == 10:
		_snap("world")
		host.get_child(0)._show_levels(int(OS.get_environment("REGION")) if OS.get_environment("REGION") != "" else 0)
		step = 1
		frame = 0
	elif step == 1 and frame == 10:
		_snap("stages")
		host.get_child(0).queue_free()
		game = Game.new()
		game.stage_id = int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 4
		host.add_child(game)
		step = 2
		frame = 0
	elif step == 2 and frame == 15:
		_snap("intro")
		game._start_play()
		bot = Bot.new(game.sim, 1.0)
		game.speed = 3
		game.hud.set_speed(3)
		if OS.get_environment("ZOOM") != "":
			game.zoom = float(OS.get_environment("ZOOM"))
			game.pan = Vector2(-380, -120)
			game._clamp_pan()
		step = 3
		frame = 0
	elif step == 3:
		if frame % 20 == 0:
			bot.step()
		if frame == 400:
			_snap("play1")
			if OS.get_environment("QUICK") != "":
				quit()
		if game.phase == "result":
			step = 4
			frame = 0
		elif frame >= 700:
			_snap("play2")
			quit()
	elif step == 4 and frame == 10:
		_snap("result")
		quit()
	return false
