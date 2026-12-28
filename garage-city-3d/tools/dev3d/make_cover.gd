extends SceneTree
## The icon and the splash picture:  -s tools/dev3d/make_cover.gd -- icon|splash out.png stage garage yaw pitch dist hour
const Town3D = preload("res://scripts/world3d/town3d.gd")
const MenuTown = preload("res://scripts/world3d/menu_town.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")
const Render = preload("res://tools/art/render.gd")

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	Save.load_data()
	Save.data["settings"]["quality"] = 2
	Save.data["settings"]["lang"] = "en"
	var icon: bool = a[0] == "icon"
	var px := Vector2i(512, 512) if icon else Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = px
	await process_frame
	var sim = MenuTown.make(int(a[2]))
	var g = sim.garages[int(a[3]) % sim.garages.size()]
	for k in 9000:                          # until guests are at the garage in the picture
		sim.money = 0
		sim.update(0.05)
		var busy: int = g.active.size()
		if k > 700 and busy >= (2 if k < 5000 else 1):
			break
	var town := Town3D.new()
	root.add_child(town)
	town.hour = float(a[7])
	town.setup(sim)
	town.ground.show_edge(0.0)
	var rig = town.rig
	rig.auto_tilt = false
	rig.focus = Vector3((g.x + 1) * 8.0, 0, (g.y + 1) * 8.0)
	rig.yaw = float(a[4])
	rig.pitch = float(a[5])
	rig.dist = float(a[6])
	if not icon:
		var cl := CanvasLayer.new()
		root.add_child(cl)
		var c := Control.new()
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cl.add_child(c)
		var ink := Color(0.035, 0.055, 0.095)
		c.draw.connect(func():
			c.draw_polygon(PackedVector2Array([Vector2(0, 560), Vector2(1920, 560), Vector2(1920, 1080), Vector2(0, 1080)]), PackedColorArray([Color(ink, 0), Color(ink, 0), Color(ink, 0.95), Color(ink, 0.95)])))
		var en := Ui.title("PIT STOP CITY 3D", 130, Color.WHITE, false, false)
		en.position = Vector2(0, 760)
		en.size = Vector2(1920, 160)
		c.add_child(en)
		var ar := Ui.title("مدينة المحطات", 64, Color(1.0, 0.8, 0.3), true, false)
		ar.position = Vector2(0, 910)
		ar.size = Vector2(1920, 110)
		c.add_child(ar)
	for k in 6:
		town.refresh(0.05, 0.0)
		rig.snap()
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if icon:
		Render.round_off(img, 96.0)
	img.save_png(a[1])
	quit()
