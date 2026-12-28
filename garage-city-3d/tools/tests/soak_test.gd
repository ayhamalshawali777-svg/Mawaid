extends SceneTree
## The whole game screen with its 3D town in many stages: an automatic player builds the usual roads, and at random crews are sent out,
## stopped again, buildings go up and down and the camera flies around. Looks for script errors and for wrong places.
##   godot --headless --path . --resolution 1280x720 -s tools/tests/soak_test.gd -- 1 2 3        (expect "fails: 0")
const Game = preload("res://scripts/game/game.gd")
const D = preload("res://scripts/core/data.gd")
const SECS := 100.0
var fails := 0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var ids := Array(OS.get_cmdline_user_args()).map(func(a): return int(a))
	if ids.is_empty():
		ids = [4, 12, 21, 28]
	for id in ids:
		_stage(id)
		await process_frame
	print("fails: ", fails)
	quit(1 if fails > 0 else 0)


func _stage(id: int) -> void:
	rng.seed = 77 + id
	var st: Dictionary = D.stage_by_id(id).duplicate(true)
	for k in ["max_angry", "max_acc", "max_cars"]:
		st[k] = 99999
	st["goal"] = 99999
	st["duration"] = 99999
	var g := Game.new()
	g.stage_id = id
	g.stage_override = st
	g.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(g)
	g._start_play()
	var s = g.sim
	var bot = load("res://tools/dev/bot.gd").new(s)
	var seen := {}
	var t := 0.0
	var n := 0
	while t < SECS and g.phase in ["play", "perk", "perks"]:
		s.money = maxi(s.money, 4000)
		if not s.perk_choices.is_empty():
			g._pick_perk(s.perk_choices[0])
		if n % 12 == 0:
			bot.step()
		if n % 25 == 5:
			_order(g, seen)
		if n % 40 == 0:
			g.town.rig.yaw = rng.randf_range(-3.0, 3.0)
			g.town.rig.zoom(rng.randf_range(0.6, 1.7), Vector2(640, 360))
		if n == 420:
			g._on_heat(true)
		if n == 500:
			g._on_heat(false)
			s.blackout_until = s.time + 8.0
		g._process(0.1)
		var c: Vector3 = g.town.rig.cam.global_position
		if not c.is_finite() or c.y < 0.5:
			fails += 1
			print("FAIL  camera at ", c)
			break
		t += 0.1
		n += 1
	if t < SECS - 0.2:
		fails += 1
		print("FAIL  stage %d stopped after %.1f s in phase %s" % [id, t, g.phase])
	print("stage %d: %d cars, %d buildings, crews sent: %s" % [id, s.cars.size(), s.buildings.size(), seen])
	g.free()


func _spot(g) -> Vector2i:
	var a: Rect2i = g.sim.area
	return Vector2i(rng.randi_range(a.position.x + 1, a.end.x - 2), rng.randi_range(a.position.y + 1, a.end.y - 2))


func _line(g, add: Callable) -> void:
	var p := _spot(g)
	var step := Vector2i(1, 0) if rng.randf() < 0.5 else Vector2i(0, 1)
	for k in rng.randi_range(3, 8):
		add.call(p.x, p.y)
		p += step
		if not g.sim.area.has_point(p):
			break


## One random order for the crews.
func _order(g, seen: Dictionary) -> void:
	var b = g.build
	var what: String = ["road", "road", "bridge", "rail", "demo", "garage", "bay", "turbo", "signal", "round", "radar", "stop", "tram", "cancel"][rng.randi() % 14]
	var ok := false
	match what:
		"road":
			_line(g, func(x, y): b.plan_add(x, y, 1 + rng.randi() % 2))
			ok = b.confirm() == ""
		"bridge":
			_line(g, func(x, y): b.plan_add_bridge(x, y))
			ok = b.confirm() == ""
		"rail":
			_line(g, func(x, y): b.plan_add_rail(x, y))
			ok = b.confirm() == ""
		"demo":
			var first := [true]
			_line(g, func(x, y):
				b.plan_add_demo(x, y, first[0])
				first[0] = false)
			ok = b.confirm() == ""
		"garage":
			for k in 40:
				var p := _spot(g)
				if b.start_site(rng.randi() % 5, p.x, p.y) == "":
					ok = true
					break
		"bay", "turbo":
			for k in b.sites.size():                                   # one that is still being built, else a finished one
				ok = ok or b.upgrade_site(what, int(b.sites[k]["x"]), int(b.sites[k]["y"])) == ""
			for q in g.sim.buildings:
				if not ok and not q.removed and q.kind == "garage":
					ok = g.sim.build(what, q.x, q.y) == ""
		"signal", "round":
			for i in g.sim.NCELLS:
				if not ok and g.sim.road[i] > 0:
					ok = b.start_fixture(1 if what == "signal" else 2, i % D.COLS, i / D.COLS) == ""
		"radar", "stop", "tram":
			for k in 200:
				var p := _spot(g)
				if b.start_extra(what, p.x, p.y) == "":
					ok = true
					break
		"cancel":
			for i in g.sim.NCELLS:
				if not ok:
					ok = b.cancel_work(i % D.COLS, i / D.COLS) == ""
	b.plan_clear()
	if ok:
		seen[what] = int(seen.get(what, 0)) + 1
