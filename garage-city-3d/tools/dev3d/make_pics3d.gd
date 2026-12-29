extends SceneTree
## Makes the pictures of the stages and regions from the 3D towns, and the towns behind the menus:
##   godot --path . -s tools/dev3d/make_pics3d.gd -- stage 1 2 3    |  -- region 0 1   |  -- town 6 11
const Town3D = preload("res://scripts/world3d/town3d.gd")
const Menu = preload("res://scripts/ui/menu.gd")
const MenuTown = preload("res://scripts/world3d/menu_town.gd")
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Save = preload("res://scripts/systems/save.gd")
const Replay = preload("res://scripts/game/replay.gd")
const Con = preload("res://scripts/game/construction.gd")
const Render = preload("res://tools/art/render.gd")
const Bot = preload("res://tools/dev/bot.gd")
const SHARP := 1.5
## the streets of the regions: [stage, turn, tilt, distance, place (garage number), hour]
const VIEWS := [[5, 0.5, 0.42, 62.0, 0, 10.5], [9, -0.5, 0.42, 62.0, 1, 16.8], [15, 0.6, 0.40, 60.0, 1, 21.5], [22, 0.45, 0.42, 66.0, 1, 11.0], [27, -0.5, 0.42, 62.0, 2, 13.0]]


func _init() -> void:
	_go.call_deferred()


func _play(st: Dictionary, secs: float):
	var sim = Sim.new()
	sim.setup(st, MenuTown.SEED)
	var bot = Bot.new(sim)
	var laid := false
	for k in int(secs / 0.05):
		sim.update(0.05)
		if k % 10 == 0:
			sim.money = 100000
			if not laid and st["tools"].has("tram"):
				laid = true
				load("res://tools/dev3d/lay_tram.gd").new().step(sim)
			bot.step()
	return sim


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	Save.load_data()
	Save.data["settings"]["quality"] = 2
	for id_ in a.slice(1):
		var id := int(id_)
		if a[0] == "town":
			var st := MenuTown.quiet(id)
			var first = Sim.new()
			first.setup(st, MenuTown.SEED)
			st["grow"] = st["grow"].duplicate()
			st["grow"]["every"] = 5.0                  # a grown town
			var sim = _play(st, 170.0)
			var build = Con.new()
			build.setup(sim)
			var note: Dictionary = Replay.new()._note(sim, build)
			var more: Array = []
			for k in range(first.buildings.size(), sim.buildings.size()):
				var b = sim.buildings[k]
				b.build_t = 0.0
				more.append([b.kind, b.x, b.y, b.type])
			note = Replay.new()._note(sim, build)
			note["more"] = more
			var res := Resource.new()
			res.set_meta("note", note)
			print(id, " roads ", sim.road.size() - Array(sim.road).count(0), " more ", more.size(), " trams ", sim.tram.trams.size(), " ", error_string(ResourceSaver.save(res, MenuTown.path(id), ResourceSaver.FLAG_COMPRESS)))
			continue
		var region: bool = a[0] == "region"
		var v: Array = VIEWS[id] if region else []
		var st: Dictionary = D.stage_by_id(v[0] if region else id).duplicate(true)
		var sim = _play(st, 75.0)
		var size: Vector2 = Menu.REGION_PIC if region else Menu.STAGE_PIC
		root.size = Vector2i(size * SHARP * 2.0)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		await process_frame
		var town := Town3D.new()
		root.add_child(town)
		town.hour = v[5] if region else (-1.0 if str(st["weather"]) in ["night", "nightfog", "storm"] else 14.5)
		town.setup(sim)
		town.ground.show_edge(0.0)
		var rig = town.rig
		if region:
			var g = sim.garages[int(v[4]) % sim.garages.size()]
			rig.auto_tilt = false
			rig.focus = Vector3((g.x + 1) * 8.0, 0, (g.y + 1) * 8.0)
			rig.yaw = v[1]
			rig.pitch = v[2]
			rig.dist = v[3]
		else:
			var box := Rect2()                       # the part of the map with something on it
			for i in sim.NCELLS:
				if sim.road[i] > 0 or sim.bld[i] >= 0:
					var p := Vector2(i % 40 + 0.5, i / 40 + 0.5) * 8.0
					box = Rect2(p, Vector2.ONE) if box.size == Vector2.ZERO else box.expand(p)
			rig.field = box.grow_individual(4, 0, 4, 2)
			rig.bars = Vector2.ZERO
			rig.measure()
			rig.whole_town()
		for l in (["ar", "en"] if region else ["ar"]):          # the signs of the garages are written in the language of the player
			Save.data["settings"]["lang"] = l
			for k in 3:
				town.refresh(0.05, 0.05)
				rig.snap()
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(int(size.x * SHARP), int(size.y * SHARP), Image.INTERPOLATE_LANCZOS)
			Render.round_off(img, 12.0 * SHARP)
			img.save_png("%s/pic_%s%d_%s.png" % [OS.get_environment("S"), a[0], id, l])
			Render.save(img, "res://assets/pics/" + ("region%d_%s.res" % [id, l] if region else "stage%d.res" % id), false, false)
		town.free()
	quit()
