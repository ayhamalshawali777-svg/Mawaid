extends SceneTree
## A stage with its featured venue: xvfb-run godot ... -s tools/shots/venue_game_shots.gd -- <out.png>   (env STAGE, LANG_SET)
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var out := "/tmp/v.png"
var frame := 0
var host: Control
var game
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	Save.set_setting("lang", OS.get_environment("LANG_SET") if OS.get_environment("LANG_SET") != "" else "en")
	Ui.refresh_font()
	host = Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	game = Game.new()
	game.stage_id = int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 1
	host.add_child(game)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		if OS.get_environment("INTRO") != "":
			root.get_texture().get_image().save_png(out)
			quit()
		game._start_play()
		game.speed = 0
		game.hud.set_speed(0)
		game.zoom = 1.0
		game.pan = Vector2.ZERO
		game._clamp_pan()
		game.sim._venue_t = 0.01
		game.sim.update(0.1)
		game.sim.over = false
	if frame == 40:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
