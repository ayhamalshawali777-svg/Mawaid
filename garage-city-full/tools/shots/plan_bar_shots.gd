extends SceneTree
## Plan bar placement: LANG_SET=en|ar xvfb-run godot -s tools/shots/plan_bar_shots.gd -- <outdir>
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var out := "/tmp"
var frame := 0
var game
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	Save.set_setting("lang", OS.get_environment("LANG_SET") if OS.get_environment("LANG_SET") != "" else "en")
	Ui.refresh_font()
	var host := Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	game = Game.new()
	game.stage_id = 8
	host.add_child(game)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		game._start_play()
		game.sim.money = 500
		var ar: Rect2i = game.sim.area
		game.zoom = 1.5
		game._clamp_pan()
		# plan a road along the bottom of the view, then one at the top
		var by: int = int((566.0 - game.map_pos().y + 60.0) / 38.0 / game.zoom) - 2
		for x in range(ar.position.x + 3, ar.position.x + 12):
			game.build.plan_add(x, by, 1)
		game._refresh_plan_bar()
	if frame == 14:
		root.get_texture().get_image().save_png("%s/p1.png" % out)
		game.build.plan_clear()
		for x in range(game.sim.area.position.x + 3, game.sim.area.position.x + 12):
			game.build.plan_add(x, int((-game.map_pos().y + 60.0) / 38.0 / game.zoom) + 1, 1)
		game._refresh_plan_bar()
	if frame == 18:
		root.get_texture().get_image().save_png("%s/p2.png" % out)
		return true
	return false
