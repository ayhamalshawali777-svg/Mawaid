extends SceneTree
## Shows the road planning / construction flow: xvfb-run godot --path . -s tools/shots/build_shots.gd -- <outdir>
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")

var out := "/tmp"
var frame := 0
var host: Control
var game
var path: Array = []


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


func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("saved ", n)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		game._start_play()
		game.speed = 1
		game.zoom = 1.8
		game.pan = Vector2(-330, -190)
		var c := Vector2i(8, 7)
		path.append(c)
		while c.x < 20:
			c.x += 1
			path.append(c)
		while c.y < 11:
			c.y += 1
			path.append(c)
		for p in path:
			game._apply("road", p, false)
	if frame == 20:
		_snap("b1_plan")
	if frame == 21:
		game.confirm_plan()
	if frame == 21 + 25:
		_snap("b2_crew")
	if frame == 21 + 45:
		_snap("b3_crew")
	if frame == 21 + 70:
		_snap("b4_crew")
	if frame == 21 + 300:
		_snap("b5_done")
		print("roads=", game.sim.road.count(1) + game.sim.road.count(2), " jobs=", game.build.jobs.size(), " money=", game.sim.money)
		quit()
	return false
