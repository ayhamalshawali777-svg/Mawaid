extends SceneTree
## Intro modal in a given language / text size: LANG_SET=ar TEXT=2 STAGE=1 xvfb-run godot -s tools/shots/intro_shots.gd -- <out.png>
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var out := "/tmp/intro.png"
var frame := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	Save.set_setting("lang", OS.get_environment("LANG_SET") if OS.get_environment("LANG_SET") != "" else "en")
	Save.set_setting("text_size", int(OS.get_environment("TEXT")) if OS.get_environment("TEXT") != "" else 1)
	Ui.refresh_font()
	var host := Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var g = Game.new()
	g.stage_id = int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 1
	host.add_child(g)

func _process(_d: float) -> bool:
	frame += 1
	if frame == 12:
		root.get_texture().get_image().save_png(out)
		print("saved")
	return frame > 13
