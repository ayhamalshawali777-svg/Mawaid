extends SceneTree
## Frame cost of a busy, fully built city (what a phone has to draw every frame):
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/dev/perf.gd -- [stage] [shot.png]
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Bot = preload("res://tools/dev/bot.gd")
var game
var frame := 0
var stage_id := 30
var shot := ""
var acc := {}
var n := 0
var phase := 0
var names: Array = []


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		stage_id = int(a[0])
	if a.size() > 1:
		shot = a[1]
	var host := Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	seed(4)
	game = Game.new()
	game.stage_id = stage_id
	host.add_child(game)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		game._start_play()
		_grow()
		game.sim.perk_choices = []
	if frame < 60:
		return false
	var rs := RenderingServer
	var vp := root.get_viewport_rid()
	acc["draws"] = acc.get("draws", 0.0) + rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	acc["prims"] = acc.get("prims", 0.0) + rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	acc["script_ms"] = acc.get("script_ms", 0.0) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	acc["rcpu_ms"] = acc.get("rcpu_ms", 0.0) + rs.viewport_get_measured_render_time_cpu(vp) + rs.get_frame_setup_time_cpu()
	n += 1
	if n < 60:
		return false
	var line := "%-16s" % ("all" if phase == 0 else "without " + names[phase - 1])
	for k in acc:
		line += "  %s=%.1f" % [k, acc[k] / n]
	print(line)
	if phase == 0:
		if shot != "":
			root.get_texture().get_image().save_png(shot)
		print("cars ", game.sim.cars.size(), " buildings ", game.sim.buildings.size(), " roads ", game.sim.road.count(1) + game.sim.road.count(2))
		for ln in ["map", "trees", "world", "vignette", "hud"]:
			if ln in game:
				names.append(ln)
	else:
		game.get(names[phase - 1]).visible = true
	phase += 1
	n = 0
	acc = {}
	if phase > names.size():
		return true
	game.get(names[phase - 1]).visible = false
	return false


## Let the test bot build for three minutes of game time.
func _grow() -> void:
	var s = game.sim
	s.money = 4000
	var bot = Bot.new(s, 1.0)
	for i in 1800:
		s.update(0.1)
		s.over = false
		s.money = maxi(s.money, 300)
		if not s.perk_choices.is_empty():
			s.apply_perk(s.perk_choices[0])
		if i % 20 == 0:
			bot.step()
