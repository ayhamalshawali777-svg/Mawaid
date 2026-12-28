extends SceneTree
## Pictures of the menus: -- <out dir> <ar|en> <reached stage> page…   (home world levels:N skills album settings help:page)
const Save = preload("res://scripts/systems/save.gd")
const Menu = preload("res://scripts/ui/menu.gd")

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	Save.load_data()
	Save.set_setting("lang", a[1])
	Save.data["settings"]["quality"] = 0
	preload("res://scripts/ui/ui.gd").refresh_font()
	for i in range(1, int(a[2])):
		Save.data["stars"][str(i)] = 1 + i % 3
	Save.data["coins"] = 640
	var m := Menu.new()
	m.theme = preload("res://scripts/ui/ui.gd").theme()
	root.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in 3:
		await process_frame
	for w in a.slice(3):
		var p := w.split(":")
		match p[0]:
			"home": m._show_home()
			"world": m._show_world()
			"levels": m._show_levels(int(p[1]))
			"skills": m._show_skills()
			"album": m._show_album()
			"settings": m._show_settings()
			"help":
				m._show_help()
		await process_frame
		if p[0] == "help" and p.size() > 1:
			var h = m.find_children("*", "PanelContainer", true, false).filter(func(x): return x.get_script() == load("res://scripts/ui/help_view.gd"))
			h[0].page = int(p[1])
			h[0]._show()
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/m_%s_%s.png" % [a[0], w.replace(":", ""), a[1]])
		print(w)
	quit()
