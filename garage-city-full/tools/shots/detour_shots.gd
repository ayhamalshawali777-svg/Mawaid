extends SceneTree
## Crew detouring around a building: xvfb-run godot --path . -s tools/shots/detour_shots.gd -- <outdir>
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var out := "/tmp"
var frame := 0
var game
var b := Vector2i(-1, -1)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	Save.set_setting("lang", "en")
	Ui.refresh_font()
	var host := Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	game = Game.new()
	game.stage_id = 12
	host.add_child(game)

func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		game._start_play()
		game.sim.money = 900
		for y in range(3, 13):
			for x in range(6, 26):
				if game.sim.bld[y * 32 + x] >= 0 and b.x < 0:
					b = Vector2i(x, y)
		game.zoom = 2.0
		game.pan = Vector2(640, 330) - game.MAP_OFF - (Vector2(b) + Vector2(0.5, 0.5)) * 38.0 * game.zoom
		game._clamp_pan()
		for x in range(b.x - 4, b.x - 1):
			game._apply("road", Vector2i(x, b.y), false)
		for x in range(b.x + 2, b.x + 5):
			game._apply("road", Vector2i(x, b.y), false)
	if frame == 12:
		game.confirm_plan()
	for f in [40, 130, 220, 330]:
		if frame == 12 + f:
			root.get_texture().get_image().save_png("%s/t%d.png" % [out, f])
			print("saved ", f)
	return frame > 12 + 331
