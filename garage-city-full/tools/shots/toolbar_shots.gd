extends SceneTree
## Scrollable tool bar: xvfb-run godot ... -s tools/shots/toolbar_shots.gd -- <outdir>   (env STAGE)
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
var out := "/tmp"
var frame := 0
var host: Control
var game
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	host = Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	game = Game.new()
	game.stage_id = int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 24
	host.add_child(game)
func _snap(n: String) -> void:
	root.get_texture().get_image().crop(1280, 150) if false else null
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
func _process(_d: float) -> bool:
	frame += 1
	if frame == 10:
		game._start_play()
		game.speed = 0
	if frame == 30:
		_snap("tb_start")
		print("arrows: ", game.hud.tool_arrows.size(), " scroll max: ", game.hud.tool_scroll.get_h_scroll_bar().max_value, " page: ", game.hud.tool_scroll.get_h_scroll_bar().page)
		game.hud.tool_arrows[1].pressed.emit()
	if frame == 60:
		print("scrolled to: ", game.hud.tool_scroll.scroll_horizontal)
		_snap("tb_right")
		# picking the last tool keeps it in view
		game.hud.tool_scroll.scroll_horizontal = 0
		game._select_tool("g5")
	if frame == 80:
		print("after selecting the last tool, scroll: ", game.hud.tool_scroll.scroll_horizontal, " (expect > 0)")
		quit()
	return false
