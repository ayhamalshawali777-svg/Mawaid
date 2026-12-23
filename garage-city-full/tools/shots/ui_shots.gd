extends SceneTree
## Screenshots of the menu screens and every help page: LANG_SET=ar xvfb-run godot --path . -s tools/shots/ui_shots.gd -- <out_dir>
const Menu = preload("res://scripts/ui/menu.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
var out := "/tmp"
var host: Control
var m
var frame := 0
var step := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if OS.get_environment("LANG_SET") != "":
		Save.set_setting("lang", OS.get_environment("LANG_SET"))
		Ui.refresh_font()
	host = Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	m = Menu.new()
	host.add_child(m)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("saved ", n)

func _process(_d: float) -> bool:
	frame += 1
	if frame < 12:
		return false
	frame = 0
	match step:
		0:
			_snap("home")
			m._show_world()
		1:
			_snap("stages")
			m._show_settings()
		2:
			_snap("settings")
			m._show_help()
		3, 4, 5, 6, 7, 8, 9, 10:
			if step > 3:
				pass
			_snap("help%d" % (step - 2))
			var hv = m.content.get_child(0).get_child(0)
			hv._go(1)
		_:
			quit()
	step += 1
	return false
