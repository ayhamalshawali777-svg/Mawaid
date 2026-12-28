extends SceneTree
## Pictures of the real game screen:  -s tools/dev3d/game_shot.gd -- out stage seconds what...
## what: amb fire call intro play plan garage bay heat stop pause film perk
const Game = preload("res://scripts/game/game.gd")
const Save = preload("res://scripts/systems/save.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const D = preload("res://scripts/core/data.gd")
const W3 = preload("res://scripts/world3d/w3.gd")
const Buildings3D = preload("res://scripts/world3d/buildings3d.gd")

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	Save.load_data()
	Save.data["settings"]["lang"] = "en" if a.has("en") else "ar"
	Save.data["settings"]["quality"] = 0 if a.has("q0") else 1
	var g := Game.new()
	g.stage_id = int(a[1])
	g.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(g)
	var bot = load("res://tools/dev/bot.gd").new(g.sim)
	var n := 0
	for w in a.slice(3):
		if w in ["en", "q0"]:
			continue
		if w != "intro" and g.phase == "intro":
			g._start_play()
			for k in int(float(a[2]) / 0.05):
				g.sim.update(0.05)
				if k % 10 == 0:
					g.sim.money = maxi(g.sim.money, 5000)
					bot.step()
		var c := Vector2i(g.sim.area.get_center())
		var rig = g.town.rig
		match w:
			"near":
				rig.dist = 55.0
				rig.yaw = 0.4
			"amb", "fire", "call":              # an emergency on its way; "call" (with seconds = 0): no road to the hospital yet
				var e = g.sim.fire if w == "fire" else g.sim.amb
				g.sim.st["max_angry"] = 99999
				for k in 8000:
					g.sim.update(0.05)
					if e.on and (e.state == "call" if w == "call" else e.state == "go" and e.yard <= 0.0):
						break
				rig.focus = W3.p(e.pos) if w != "call" else Buildings3D.middle(e.base)
				rig.dist = 75.0
			"plan":
				g._select_tool("road")
				var most := 0
				for y in range(g.sim.area.position.y + 1, g.sim.area.end.y - 1):      # the row with the most free cells
					var free := 0
					for q in 9:
						free += int(g.sim.road[g.sim.idx(c.x - 4 + q, y)] == 0 and g.sim.bld[g.sim.idx(c.x - 4 + q, y)] < 0)
					if free > most:
						most = free
						c.y = y
				for q in 9:
					g.build.plan_add(c.x - 4 + q, c.y, 1)
			"garage":
				for t in g.stage["tools"]:
					if str(t).begins_with("g"):
						for y in range(2, 18):
							if g.pending_tool == "" and g.garage_fits(c + Vector2i(-6, y - 8)):
								g._set_pending(t, c + Vector2i(-6, y - 8))
			"bay", "stop", "signal":
				g.clear_pending()
				g.tool = ""
				g._select_tool(w)
				g.hover = c
			"heat":
				g._on_heat(true)
			"pause":
				g._show_pause()
			"film":
				g.sim.win = true
				g._show_result()
			"result":
				g.sim.win = true
				g.sim.over = true
				g._show_result()
				if g.phase == "film":
					g.on_back()
			"perk":
				g.sim.roll_perks() if g.sim.has_method("roll_perks") else null
				g._show_perks()
		if w in ["intro", "pause", "film", "perk", "result"]:       # windows move in by themselves
			g.process_mode = Node.PROCESS_MODE_INHERIT
			for k in 3:
				await process_frame
		for k in 3:
			g._process(0.05)
			rig.snap()
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%d.png" % [a[0], n])
		n += 1
	quit()
