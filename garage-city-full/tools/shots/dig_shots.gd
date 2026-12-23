extends SceneTree
## Shows trees/rocks being cleared: xvfb-run godot --path . -s tools/shots/dig_shots.gd -- <outdir>
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var out := "/tmp"
var frame := 0
var host: Control
var game
var rock := Vector2i(-1, -1)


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
	game.stage_id = int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 5
	host.add_child(game)


func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("saved ", n)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		game._start_play()
		game.speed = 1
		game.sim.money = 400
		for i in game.sim.NCELLS:
			if game.sim.terrain[i] == 2 and rock.x < 0:
				var c := Vector2i(i % 32, i / 32)
				if c.x > 6 and c.x < 25:
					rock = c
		print("rock ", rock)
		game.zoom = 2.4
		game.pan = Vector2(640, 330) - game.MAP_OFF - (Vector2(rock) + Vector2(0.5, 0.5)) * 38.0 * game.zoom
		game._clamp_pan()
		for x in range(rock.x - 6, rock.x + 7):
			game._apply("road", Vector2i(x, rock.y), false)
	if frame == 20:
		_snap("d1_plan")
		print("plan: ", game.build.plan.size(), " fees ", game.build.plan_fees(), " total ", game.build.plan_total())
	if frame == 21:
		game.confirm_plan()
	if frame == 21 + 20:
		_snap("d2_dig")
	if frame == 21 + 45:
		_snap("d3_dig")
	if frame == 21 + 90:
		_snap("d4_dig")
	if frame == 21 + 140:
		_snap("d5_road")
		return true
	return false
