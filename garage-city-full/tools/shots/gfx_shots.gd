extends SceneTree
## Graphics review shots: STAGE=n ZOOM=z PX=x PY=y WEATHER=day|night|rain|fog|snow|sand  xvfb-run godot --path . -s tools/shots/gfx_shots.gd -- <png>
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Bot = preload("res://tools/dev/bot.gd")
const Save = preload("res://scripts/systems/save.gd")

var out := "/tmp/gfx.png"
var frame := 0
var host: Control
var game
var bot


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
	game.stage_id = int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 1
	host.add_child(game)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 10:
		game._start_play()
		bot = Bot.new(game.sim, 1.0)
		game.speed = 3
		game.hud.set_speed(3)
	elif frame > 10 and frame < 130:
		if frame % 15 == 0:
			bot.step()
	if frame == 12:
		var w := OS.get_environment("WEATHER")
		game.night = w == "night"
		game.fog = w == "fog"
		game.rain = w == "rain"
		game.snow = w == "snow"
		game.sand = w == "sand"
		if OS.get_environment("ZOOM") != "":
			game.zoom = float(OS.get_environment("ZOOM"))
			game.pan = Vector2(float(OS.get_environment("PX")), float(OS.get_environment("PY")))
			game._clamp_pan()
	if frame == 139 and OS.get_environment("FOCUS") != "":
		var want: String = OS.get_environment("FOCUS")
		var skip: int = int(OS.get_environment("NTH")) if OS.get_environment("NTH") != "" else 0
		for b in game.sim.buildings:
			if b.removed or b.kind != want:
				continue
			if skip > 0:
				skip -= 1
				continue
			var cc := Vector2((b.x + b.w * 0.5) * 38.0, (b.y + b.h * 0.5) * 38.0)
			game.pan = Vector2(640, 360) - cc * game.zoom - Vector2(32, 48)
			game._clamp_pan()
			break
	if frame == 140:
		game.speed = 0
	if frame == 150:
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
	return false
