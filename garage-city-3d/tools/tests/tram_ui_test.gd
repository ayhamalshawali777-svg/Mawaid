extends SceneTree
## Speed camera and tram through the real screen: tool, finger, tick, crew. Real mouse events, both languages, no missing texts.
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/tests/tram_ui_test.gd   (expect "fails: 0")
const Game = preload("res://scripts/game/game.gd")
const Levels = preload("res://scripts/core/levels.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Save = preload("res://scripts/systems/save.gd")
const Hud = preload("res://scripts/ui/hud.gd")
var game
var frame := 0
var fails := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1


func _init() -> void:
	Save.load_data()
	for lang in ["en", "ar"]:
		Save.set_setting("lang", lang)
		for t in ["radar_off", "stop_off", "tram_off"]:
			check("cancel.l.%s (%s)" % [t, lang], Tr.t("cancel.l." + t) != "cancel.l." + t)
		for t in ["radar", "rail", "stop", "tram"]:
			for k in ["tool.", "tip.", "cancel.l."]:
				check("%s%s (%s)" % [k, t, lang], Tr.t(k + t) != k + t)
			check("tile " + t, str(Hud.tool_info(t)["icon"]) == t)
	# every error the rules can give has a text
	var re := RegEx.create_from_string("\"((err|toast|pop|plan|chip)\\.(rail|road|stop|radar|tram|bridge_rail|plan_first)[a-z_]*)\"")
	for f in ["core/sim", "core/tram", "game/construction", "game/planner", "game/game"]:
		for m in re.search_all(FileAccess.get_file_as_string("res://scripts/%s.gd" % f)):
			var key := m.get_string(1)
			for lang in ["en", "ar"]:
				Save.set_setting("lang", lang)
				if Tr.t(key) == key:
					check("text %s (%s)" % [key, lang], false)
	var st: Dictionary = Levels.get_level(24)
	for k in ["water", "rocks", "roads", "bridges", "oneways", "landmarks", "services"]:
		st[k] = []
	st["area"] = [4, 2, 28, 17]
	st["core"] = [4, 2, 28, 17]
	st["houses"] = [[12, 4], [16, 14]]
	st["garages"] = [[0, 6, 3]]
	st["events"] = false
	st["perks"] = false
	st["venue"] = 0
	st["money"] = 1000
	st["duration"] = 900
	st["grow"] = {"first": 9999, "every": 9999}
	game = Game.new()
	game.stage_id = 24
	game.stage_override = st
	root.add_child(game)


func _at(c: Vector2i) -> Vector2:
	return game.screen_of((Vector2(c) + Vector2(0.5, 0.5)) * 38.0)


func _mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)


func _tap(c: Vector2i) -> void:
	_mouse(_at(c), true)
	_mouse(_at(c), false)


func _work(sec: float) -> void:
	for k in int(sec * 20.0):
		game.sim.update(0.05)
		game.build.update(0.05)


func _process(_d: float) -> bool:
	frame += 1
	var s = game.sim
	match frame:
		5:
			game._start_play()
		12:
			for x in range(9, 24):
				s.build("road", x, 6)
			game._select_tool("rail")
			_mouse(_at(Vector2i(10, 8)), true)
			for k in 41:
				_move(_at(Vector2i(10, 8)).lerp(_at(Vector2i(22, 8)), k / 40.0))
			_mouse(_at(Vector2i(22, 8)), false)
			check("a drag plans 13 tracks (%d)" % game.build.plan.size(), game.build.plan.size() == 13 and game.build.plan_is_rail(16, 8))
			check("tick is there", game.hud.plan_ok.visible)
			game.confirm_plan()
			_work(50.0)
			check("track laid", s.rail[s.idx(10, 8)] == 1 and s.rail[s.idx(22, 8)] == 1)
		16:
			game._select_tool("stop")
			_tap(Vector2i(12, 8))
			check("no station on the track", game.pending_tool == "stop" and not game.pending_valid())
			_tap(Vector2i(12, 9))
			check("station beside it", game.pending_valid() and game.pending_cost() == 10)
		22:                                   # (the blue area was on the screen for a few frames)
			var m: int = s.money
			game.confirm_plan()
			check("station paid", s.money == m - 10 and game.tool == "")
			game._select_tool("stop")
			_tap(Vector2i(20, 9))
			game.confirm_plan()
			game._select_tool("radar")
			_tap(Vector2i(15, 6))
			check("camera marked", game.pending_valid() and game.pending_cost() == 30)
			game.confirm_plan()
			_work(25.0)
			check("camera and stations stand", s.radar[s.idx(15, 6)] == 1 and s.stop[s.idx(12, 9)] > 0 and s.stop[s.idx(20, 9)] > 0)
		26:
			game._select_tool("tram")
			_tap(Vector2i(16, 8))
			check("tram marked", game.pending_valid() and game.pending_cost() == 80)
		30:
			game.confirm_plan()
			_work(25.0)
			check("tram drives", s.tram.trams.size() == 1)
		60:
			print("fails: ", fails)
			quit(1 if fails > 0 else 0)
			return true
	return false
