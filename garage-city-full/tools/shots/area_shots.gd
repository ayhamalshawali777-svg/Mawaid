extends SceneTree
## The growing town: xvfb-run godot --path . -s tools/shots/area_shots.gd -- <outdir>   (STAGES="1,8,16,30")
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var out := "/tmp"
var frame := 0
var ids: Array = []
var idx := 0
var game
var host: Control

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	Save.set_setting("lang", "en")
	Ui.refresh_font()
	for t in (OS.get_environment("STAGES") if OS.get_environment("STAGES") != "" else "1,8,16,30").split(","):
		ids.append(int(t))
	host = Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)

func _process(_d: float) -> bool:
	frame += 1
	if frame % 30 == 1:
		if game != null:
			game.queue_free()
		game = Game.new()
		game.stage_id = ids[idx]
		host.add_child(game)
	if frame % 30 == 14:
		game._start_play()
		game.sim.update(1.0)
	if frame % 30 == 25:
		root.get_texture().get_image().save_png("%s/s%d.png" % [out, ids[idx]])
		print("saved ", ids[idx], " zoom ", game.zoom, " min ", game.zoom_min)
		idx += 1
		if idx >= ids.size():
			return true
	return false
