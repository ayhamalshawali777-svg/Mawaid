extends SceneTree
## Renders a hand-made scene with the real game renderer (for the app icon / store art):
## xvfb-run godot --path . --rendering-driver opengl3 --resolution 2560x1440 -s tools/icon_scene.gd -- <out.png>
const Game = preload("res://scripts/game/game.gd")
const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var out := "/tmp/icon_scene.png"
var frame := 0
var game

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	(load("res://scripts/core/levels.gd") as GDScript).set("test_full_area", true)
	Save.set_setting("lang", "en")
	Save.set_setting("fx", true)
	Ui.refresh_font()
	var host := Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var st: Dictionary = D.stage_by_id(1).duplicate(true)
	st["houses"] = [[7, 7], [9, 12], [16, 4]]
	st["garages"] = [[0, 19, 6, 3], [1, 23, 9, 3], [4, 13, 12, 3]]
	st["rocks"] = [[5, 9], [22, 4]]
	st["water"] = []
	st["spawn"] = float(OS.get_environment("SPAWN")) if OS.get_environment("SPAWN") != "" else 6.0
	st["money"] = 9999
	st["weather"] = "clear"
	game = Game.new()
	game.stage_override = st
	host.add_child(game)

func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		game._start_play()
		var s = game.sim
		s.money = 9999
		var path := [[8, 7], [9, 7], [10, 7], [11, 7], [11, 8], [11, 9], [12, 9], [13, 9], [14, 9], [14, 8], [15, 8], [16, 8], [17, 8], [17, 7], [18, 7], [13, 10], [10, 9], [10, 10], [10, 11], [10, 12], [15, 5], [15, 6], [15, 7], [16, 5]]
		for c in path:
			s.build("road", c[0], c[1])
		s.time = 0.0
		for b in s.buildings:
			if b.kind == "garage":
				b.lot = 6
		game.layer.visible = false
	if frame > 5 and frame < 300:
		game.sim.update(0.1)
		game.sim.money = 9999
		game.sim.over = false
	if frame == 290:
		for b in game.sim.buildings:
			if b.kind == "garage":
				b.incoming = 0
		for c in game.sim.popup.get_connections():
			game.sim.popup.disconnect(c["callable"])
	if frame == 300:
		game.zoom = float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 3.0
		var cx := float(OS.get_environment("CX")) if OS.get_environment("CX") != "" else 14.0
		var cy := float(OS.get_environment("CY")) if OS.get_environment("CY") != "" else 8.5
		game.pan = Vector2(640, 343) - game.MAP_OFF - Vector2(cx, cy) * 38.0 * game.zoom
		game._clamp_pan()
		print("cars: ", game.sim.cars.size(), " roads ok")
	if frame >= 300 and frame < 303:
		for b in game.sim.buildings:
			if b.kind == "garage":
				b.incoming = 0
	if frame == 303:
		root.get_texture().get_image().save_png(out)
		return true
	return false
