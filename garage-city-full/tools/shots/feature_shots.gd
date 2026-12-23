extends SceneTree
## Screenshots of the new mechanics: STAGE=n [LANG_SET=ar] xvfb-run godot --path . -s tools/shots/feature_shots.gd -- <out_dir>
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Bot = preload("res://tools/dev/bot.gd")
const Save = preload("res://scripts/systems/save.gd")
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
	game = Game.new()
	game.stage_id = int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 14
	host.add_child(game)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("saved ", n)

func _process(_d: float) -> bool:
	frame += 1
	if step == 0 and frame == 15:
		_snap("f_intro")
		game._start_play()
		bot = Bot.new(game.sim, 1.0)
		game.speed = 3
		game.hud.set_speed(3)
		step = 1
		frame = 0
	elif step == 1:
		if frame % 20 == 0:
			bot.step()
		if frame == 500:
			game.sim.blackout_until = game.sim.time + 30.0
			step = 2
			frame = 0
	elif step == 2 and frame == 12:
		_snap("f_blackout")
		game.sim.blackout_until = -1.0
		game.sim.festival_until = game.sim.time + 30.0
		game.sim.perk_choices = ["wallet", "cash", "safety"]
		step = 3
		frame = 0
	elif step == 3 and frame == 15:
		_snap("f_perks")
		game._pick_perk("cash")
		step = 4
		frame = 0
	elif step == 4 and frame == 200:
		_snap("f_festival")
		quit()
	return false
