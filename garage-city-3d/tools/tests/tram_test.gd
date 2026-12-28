extends SceneTree
## Speed cameras and the city tram: the building rules, the driving, the passengers, the requests, demolition, and a random
## soak test. godot --headless --path . -s tools/tests/tram_test.gd
const Sim = preload("res://scripts/core/sim.gd")
const Tram = preload("res://scripts/core/tram.gd")
const D = preload("res://scripts/core/data.gd")
const Lv = preload("res://scripts/core/levels.gd")
const Construction = preload("res://scripts/game/construction.gd")
const Planner = preload("res://scripts/game/planner.gd")
var fails := 0


func check(what: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("FAIL  ", what)


## An empty meadow with the given houses, no events, nothing ends the stage.
func field(houses: Array = [], garages: Array = []) -> Object:
	var st: Dictionary = Lv.get_level(19)
	for k in ["water", "rocks", "roads", "bridges", "oneways", "landmarks", "services"]:
		st[k] = []
	st["houses"] = houses
	st["garages"] = garages
	st["area"] = [0, 0, D.COLS, D.ROWS]
	st["core"] = [0, 0, D.COLS, D.ROWS]
	st["events"] = false
	st["perks"] = false
	st["venue"] = 0
	st["duration"] = 0
	st["goal"] = 0
	st["money"] = 5000
	st["max_angry"] = 99999
	st["max_acc"] = 99999
	st["max_cars"] = 99999
	st["grow"] = {"first": 99999, "every": 99999}
	var s = Sim.new()
	s.setup(st, 5)
	return s


func run(s, tool: String, x0: int, y0: int, x1: int, y1: int) -> void:
	var p := Vector2i(x0, y0)
	var q := Vector2i(x1, y1)
	while true:
		s.build(tool, p.x, p.y)
		if p == q:
			break
		p += (q - p).sign()


## Without arguments everything runs; "rules" leaves out the soak test, a number runs one round of it.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if not a.is_empty() and a[0].is_valid_int():
		_soak()
		print("fails: ", fails)
		quit(1 if fails > 0 else 0)
		return
	_rules()
	_driving()
	_requests()
	_radars()
	_planning()
	if a.is_empty():
		_soak()
	print("fails: ", fails)
	quit(1 if fails > 0 else 0)


func _rules() -> void:
	for id in [9, 10, 18, 19]:
		var tools: Array = Lv.get_level(id)["tools"]
		check("tools of stage %d" % id, tools.has("radar") == (id >= 10) and tools.has("tram") == (id >= 19) and tools.has("rail") == (id >= 19) and tools.has("stop") == (id >= 19))
	check("tools of the endless city", Lv.get_level(0, 5)["tools"].has("tram") and Lv.get_level(0, 5)["tools"].has("radar"))
	for p in [["radar", 30], ["rail", 5], ["stop", 10], ["tram", 80]]:
		check("price of " + p[0], int(D.TOOL_INFO[p[0]]["cost"]) == p[1])
	var s = field([[10, 5]])
	var m: int = s.money
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		check("no track beside a house %s" % d, s.build("rail", 10 + d.x, 5 + d.y) == "err.rail_near")
	check("a refused track costs nothing", s.money == m)
	check("track with a free cell between", s.build("rail", 10, 7) == "")
	check("a track costs 5", s.money == m - 5)
	check("a track is built once", s.build("rail", 10, 7) == "skip")
	run(s, "rail", 9, 7, 5, 7)
	run(s, "rail", 11, 7, 20, 7)
	run(s, "road", 5, 6, 20, 6)                       # house, road, track
	check("road beside the track", s.road[s.idx(12, 6)] == 1 and s.road[s.idx(20, 6)] == 1)
	check("tracks do not branch", s.build("rail", 12, 8) == "err.rail_branch")
	s = field()
	run(s, "rail", 5, 7, 20, 7)
	check("a road crosses", s.build("road", 12, 7) == "")
	check("not two crossings side by side", s.build("road", 13, 7) == "err.road_along")
	run(s, "road", 12, 2, 12, 6)
	run(s, "road", 12, 8, 12, 12)
	check("crossing road is joined", s.nbr_count(s.idx(12, 7)) == 2)
	check("no signal on a crossing", s.build("signal", 12, 7) != "")
	check("no bridge on a crossing", s.build("bridge", 12, 7) == "err.bridge_rail")
	run(s, "road", 14, 2, 14, 5)
	check("no station on the track", s.build("stop", 8, 7) == "err.stop_on")
	check("no station away from the track", s.build("stop", 8, 9) == "err.stop_rail")
	check("no station at the end of the track", s.build("stop", 4, 7) == "err.stop_rail")
	check("no station on a road", s.build("stop", 12, 8) == "err.stop_free")
	m = s.money
	check("no tram without stations", s.build("tram", 8, 7) == "err.tram_stops")
	check("station in front of the track", s.build("stop", 8, 8) == "" and s.stop[s.idx(8, 8)] == 1 + 3)
	check("a station costs 10", s.money == m - 10)
	check("station behind the track", s.build("stop", 17, 6) == "" and s.stop[s.idx(17, 6)] == 1 + 2)
	check("no road over a station", s.build("road", 8, 8) == "err.road_stop")
	check("no track over a station", s.build("rail", 8, 8) == "err.rail_stop")
	check("no road into the platform", s.build("road", 17, 7) == "err.road_stop")
	check("no tram off the track", s.build("tram", 8, 9) == "err.tram_rail")
	m = s.money
	check("tram", s.build("tram", 8, 7) == "" and s.tram.trams.size() == 1 and s.money == m - 80)
	check("a second tram fits on 16 cells", s.build("tram", 18, 7) == "")
	check("a third does not", s.build("tram", 12, 7) == "err.tram_full")
	check("garage not beside the track", not s.can_place_garage(9, 8) and not s.can_place_garage(21, 8) and s.can_place_garage(9, 9))
	check("house not beside the track", not s._house_fits(10, 8) and s._house_fits(10, 10))
	# demolition: first what is on the road, then the road; three quarters come back
	m = s.money
	check("the track of a crossing goes first", s.build("erase", 12, 7) == "" and s.rail[s.idx(12, 7)] == 0 and s.road[s.idx(12, 7)] == 1 and s.money == m + 3)
	check("then its road", s.build("erase", 12, 7) == "" and s.road[s.idx(12, 7)] == 0)
	m = s.money
	check("station down", s.build("erase", 8, 8) == "" and s.stop[s.idx(8, 8)] == 0 and s.money == m + 7)
	# two platforms side by side are one station
	s = field()
	run(s, "rail", 5, 7, 20, 7)
	s.build("stop", 8, 8)
	s.build("stop", 9, 8)
	s.build("stop", 9, 6)
	check("platforms side by side are one station", s.build("tram", 8, 7) == "err.tram_stops")
	s = field()
	run(s, "rail", 5, 7, 7, 7)
	check("too short", s.build("tram", 6, 7) == "err.tram_short")
	# coverage: 9 cells across
	var c: int = s.idx(20, 10)
	check("coverage", Tram.covers(c, 24, 10) and Tram.covers(c, 20, 6) and Tram.covers(c, 23, 13) and not Tram.covers(c, 25, 10) and not Tram.covers(c, 24, 13))


## Nothing may ever touch: trams each other, trams and cars on the crossings.
func look(s, what: String) -> void:
	var T: Array = s.tram.trams
	for t in T:
		if is_nan(t.s) or t.s < -0.01 or t.s > t.road().total + 0.01:
			check(what + ": tram off its line", false)
	for a in T.size():
		for b in range(a + 1, T.size()):
			for i in 5:
				for j in 5:
					if T[a].at(Tram.LEN * i / 4.0).distance_to(T[b].at(Tram.LEN * j / 4.0)) < 13.0:
						check("%s: trams touch at %.1f" % [what, s.time], false)
						return
	for t in T:
		for i in 9:
			var p: Vector2 = t.at(Tram.LEN * i / 8.0)
			for c in s.cars:
				var q: Vector2 = p - c.pos
				var f := Vector2.from_angle(c.angle)
				if absf(q.dot(f)) < 11.0 + 5.0 and absf(q.dot(f.orthogonal())) < 5.0 + 5.0:
					check("%s: tram touches a car at %.1f  tram way %d s %.0f v %.0f idle %s cell %d  car cur %d nxt %d t %.2f rel %s" % [what, s.time, t.way, t.s, t.v, t.idle, int(p.y / 38) * 40 + int(p.x / 38), c.cur, c.nxt, c.t, c.released], false)
					return


func _driving() -> void:
	for shape in ["run", "short", "bends", "ring", "bent ends"]:
		var s = field([[12, 2], [15, 13], [22, 2]], [[0, 12, 14], [1, 26, 1], [0, 25, 13], [1, 9, 13]])
		match shape:
			"run":
				run(s, "rail", 2, 7, 30, 7)
			"short":
				run(s, "rail", 13, 7, 19, 7)
			"bends":
				run(s, "rail", 2, 9, 10, 9)
				run(s, "rail", 10, 8, 10, 7)
				run(s, "rail", 11, 7, 30, 7)
			"bent ends":
				run(s, "rail", 5, 9, 5, 7)
				run(s, "rail", 6, 7, 28, 7)
				run(s, "rail", 28, 8, 28, 9)
			"ring":
				run(s, "rail", 5, 7, 30, 7)
				run(s, "rail", 30, 8, 30, 10)
				run(s, "rail", 29, 10, 5, 10)
				run(s, "rail", 5, 9, 5, 8)
		run(s, "road", 5, 3, 32, 3)
		run(s, "road", 5, 12, 32, 12)
		for x in [15, 18]:
			run(s, "road", x, 4, x, 11)
		var st: Array = [Vector2i(14, 6), Vector2i(16, 8) if shape != "ring" else Vector2i(16, 6)]
		if shape != "short":
			st = [Vector2i(13, 6), Vector2i(20, 8), Vector2i(26, 6)]
		for q in st:
			check("%s: station %s" % [shape, q], s.build("stop", q.x, q.y) == "")
		var n := 0
		for x in range(6, 28, 3):
			if s.build("tram", x, 7) == "":
				n += 1
		check(shape + ": trams start", n >= 1 and n == s.tram.lines[0].cap)
		var far := {}
		var crossed := 0
		var was := 0
		for k in 9000:
			s.update(1.0 / 30.0)
			look(s, shape)
			crossed += int(s.tram.closed.size() != was)
			was = s.tram.closed.size()
			for t in s.tram.trams:
				if t.dwell > 3.0:
					far[t.skip] = int(far.get(t.skip, 0)) + 1
			if fails > 12:
				return
		check("%s: every station is served %s" % [shape, far], far.size() == st.size())
		check(shape + ": the crossings open and close", crossed > 20)
		check("%s: people ride (%d)" % [shape, s.tram.riders], s.tram.riders >= 3)
		check("%s: cars get through (%d)" % [shape, s.served - s.tram.riders], s.served - s.tram.riders > 25)
		print("  %s: %d trams, %d rode, %d cars served, %d angry" % [shape, n, s.tram.riders, s.served - s.tram.riders, s.angry])


func _requests() -> void:
	var s = field([[10, 4], [14, 4], [20, 4], [26, 4], [10, 14], [15, 14], [20, 14], [26, 14]])
	var first := -1.0
	var most := 0
	var asked := {}
	while s.time < 330.0:
		s.update(0.1)
		var n := 0
		for b in s.buildings:
			if b.ask_t > 0.0:
				n += 1
				asked[b] = true
				check("a request lasts four minutes", is_equal_approx(b.ask_max, 240.0))
		if n > 0 and first < 0.0:
			first = s.time
		most = maxi(most, n)
	check("first request after a while (%.0f s)" % first, first >= 45.0 and first < 60.0)
	check("at most two at a time", most == 2)
	check("a quarter of the houses ask (%d)" % asked.size(), asked.size() == 2)
	check("a request that runs out: one angry customer each (%d)" % s.angry, s.angry == 2)
	while s.time < 400.0:
		s.update(0.1)
	var again := 0
	for b in s.buildings:
		again += int(b.ask_t > 0.0)
	check("they ask again", again > 0)
	# now a line that covers everybody
	run(s, "rail", 5, 9, 31, 9)
	for x in [10, 15, 20, 26]:
		s.build("stop", x, 8)
		s.build("stop", x, 10)
	var m: int = s.money
	var angry: int = s.angry
	check("line starts", s.build("tram", 7, 9) == "")
	m = s.money
	for k in 900:
		s.update(0.1)
	var open := 0
	for b in s.buildings:
		open += int(b.ask_t > 0.0)
	check("requests are served, 25 each", open == 0 and s.money == m + again * 25 + s.tram.riders * 3 and s.angry == angry)
	check("served houses do not ask again", s.tram.rides.size() == 8)


func _radars() -> void:
	var s = field([[6, 5], [6, 9]], [[0, 24, 5], [0, 24, 9]])
	run(s, "road", 7, 5, 23, 5)
	run(s, "road", 7, 9, 23, 9)
	run(s, "road", 15, 6, 15, 8)
	check("camera needs a road", s.build("radar", 15, 3) == "err.radar_road")
	var m: int = s.money
	check("camera", s.build("radar", 12, 5) == "" and s.money == m - 30)
	check("one per cell", s.build("radar", 12, 5) == "err.radar_there")
	s.build("bridge", 15, 7)
	check("camera on a junction", s.build("radar", 15, 5) == "")
	s.build("radar", 18, 5)
	s.build("radar", 12, 9)
	s.money = 0
	s.st["spawn"] = 4.0
	while s.time < 1800.0:
		s.update(0.1)
	var share: float = float(s.fines) / float(maxi(1, s.served))
	check("about one car in twelve pays (%d of %d)" % [s.fines, s.served], share > 0.05 and share < 0.12)
	m = s.money
	check("camera down", s.build("erase", 12, 5) == "" and s.radar[s.idx(12, 5)] == 0 and s.road[s.idx(12, 5)] == 1 and s.money == m + 22)


## A stroke of the finger, the crews, the fitters, undo, cancel and demolition.
func _planning() -> void:
	var s = field([[10, 5]])
	run(s, "road", 5, 6, 25, 6)
	run(s, "road", 20, 7, 20, 14)
	var cr = Construction.new()
	cr.setup(s)
	for i in s.NCELLS:
		cr.cleared[i] = true
	var pl = Planner.new()
	pl.setup(s, cr)
	var stroke := func(tool: String, a: Vector2, b: Vector2) -> void:
		pl.begin(tool, Vector2i(a))
		for k in 41:
			pl.move((a.lerp(b, k / 40.0) + Vector2(0.5, 0.5)) * float(D.CELL))
		pl.end()
	var work := func(sec: float) -> void:
		for k in int(sec * 20.0):
			s.update(0.05)
			cr.update(0.05)
	stroke.call("rail", Vector2(6, 8), Vector2(28, 8))
	var n := 0
	for e in cr.plan:
		n += int(bool(e.get("rail", false)))
	check("a stroke plans the line (%d, $%d)" % [n, cr.plan_total()], n == 23 and cr.plan.size() == 23 and cr.plan_total() == 23 * 5)
	check("no road over the plan along it", cr.plan_add(8, 8, 1) == "err.plan_first")
	check("a garage keeps away from the planned track", not cr.site_free(10, 9) and cr.site_free(10, 10))
	pl.undo()
	check("undo", cr.plan.is_empty() and cr.p_rail.is_empty())
	stroke.call("rail", Vector2(10, 6), Vector2(10, 12))
	check("no track over a road junction or beside the house", not cr.plan_is_rail(10, 6) and not cr.plan_is_rail(9, 6))
	cr.plan_clear()
	pl.reset()
	stroke.call("rail", Vector2(6, 8), Vector2(28, 8))
	var m: int = s.money
	check("confirm", cr.confirm() == "" and s.money == m - 115 and cr.p_rail.size() == 23)
	check("not twice", cr.rail_problem(12, 8) == "skip" and cr.plan_add_rail(12, 8) == "skip")
	check("no branch off a track under construction", cr.rail_problem(12, 9) == "err.rail_branch")
	work.call(60.0)
	var laid := 0
	for x in range(6, 29):
		laid += s.rail[s.idx(x, 8)]
	check("the crew lays all of it (%d)" % laid, laid == 23 and cr.jobs.is_empty() and cr.p_rail.is_empty() and s.money == m - 115)
	check("one line", s.tram.lines.size() == 1 and s.tram.lines[0].cells.size() == 23)
	m = s.money
	check("order a station", cr.start_extra("stop", 9, 9) == "" and cr.start_extra("stop", 24, 9) == "" and s.money == m - 20)
	check("the place is taken", cr.extra_problem("stop", 9, 9) == "err.working" and not cr.site_free(9, 9))
	check("no tram yet", cr.start_extra("tram", 12, 8) == "err.tram_stops")
	work.call(25.0)
	check("stations stand", s.stop[s.idx(9, 9)] == 4 and s.stop[s.idx(24, 9)] == 4)
	for k in 3:
		check("order tram %d" % k, cr.start_extra("tram", 12 + k * 4, 8) == "")
	check("no more than the line can take", cr.start_extra("tram", 26, 8) == "err.tram_full")
	check("order a camera", cr.start_extra("radar", 16, 6) == "")
	check("what is it?", str(cr.work_at(16, 6).get("what", "")) == "radar" and str(cr.work_at(12, 8).get("what", "")) == "tram")
	m = s.money
	check("cancel a camera", cr.cancel_work(16, 6) == "" and s.money >= m)
	work.call(30.0)
	check("trams run", s.tram.trams.size() == 3 and s.radar[s.idx(16, 6)] == 0)
	# demolish a tram, then the track in the middle while a tram may be on it
	var tr = s.tram.trams[0]
	var at: Vector2 = tr.middle() / float(D.CELL)
	m = s.money
	check("sell a tram", cr.plan_add_demo(int(at.x), int(at.y), true) == "" and cr.confirm() == "")
	work.call(30.0)
	check("the crane takes it away, three quarters come back", s.tram.trams.size() == 2 and s.money >= m + 60)
	stroke.call("rail", Vector2(28, 8), Vector2(28, 14))
	cr.confirm()
	work.call(40.0)
	check("a line can be made longer while trams run", s.tram.lines.size() == 1 and s.tram.lines[0].cells.size() == 29 and s.tram.trams.size() == 2)
	check("demolish a track", cr.plan_add_demo(15, 8, true) == "" and cr.confirm() == "")
	work.call(40.0)
	check("the line is cut in two", s.rail[s.idx(15, 8)] == 0 and s.tram.lines.size() == 2)
	# station and camera are taken down by a crew as well
	s.build("radar", 18, 6)
	check("demolish a station and a camera", cr.plan_add_demo(24, 9, true) == "" and cr.plan_add_demo(18, 6, true) == "" and cr.confirm() == "")
	check("they do not vanish at once", s.stop[s.idx(24, 9)] > 0 and s.radar[s.idx(18, 6)] == 1)
	work.call(30.0)
	check("both are gone, the road stays", s.stop[s.idx(24, 9)] == 0 and s.radar[s.idx(18, 6)] == 0 and s.road[s.idx(18, 6)] == 1)
	# a road over an existing track, planned
	stroke.call("road", Vector2(12, 7), Vector2(12, 11))
	check("a planned road crosses the track", cr.confirm() == "")
	work.call(40.0)
	check("and becomes a crossing", s.road[s.idx(12, 8)] == 1 and s.rail[s.idx(12, 8)] == 1 and s.nbr_count(s.idx(12, 8)) == 2)
	# half finished: cancelled while the crew is on its way
	m = s.money
	stroke.call("rail", Vector2(6, 16), Vector2(16, 16))
	cr.confirm()
	check("cancel the crew", cr.cancel_work(8, 16) == "")
	work.call(30.0)
	check("nothing is left behind", cr.p_rail.is_empty() and cr.p_road.is_empty() and cr.reserved.is_empty())


func _soak() -> void:
	var all := ["rail", "rail", "rail", "rail", "rail", "road", "road", "road", "stop", "stop", "stop", "stop", "stop", "tram", "tram", "tram", "radar", "erase", "erase", "signal", "bridge", "g0", "g1", "avenue"]
	var args := OS.get_cmdline_user_args()
	for sd in (range(6) if args.is_empty() else [int(args[0])]):
		var s = field([[6, 6], [12, 3], [20, 15], [30, 8], [24, 5]], [[0, 15, 9], [1, 32, 14]])
		s.st["grow"] = {"first": 10, "every": 12}
		s._grow_t = 10.0
		var rng := RandomNumberGenerator.new()
		rng.seed = sd * 77 + 1
		var most := 0
		for k in 700:
			s.money = 3000
			for q in 3:
				var t: String = all[rng.randi() % all.size()]
				var a := Vector2i(rng.randi_range(0, D.COLS - 1), rng.randi_range(0, D.ROWS - 1))
				if t == "rail" or t == "road" or t == "avenue":
					var b: Vector2i = a + (Vector2i(1, 0) if rng.randf() < 0.5 else Vector2i(0, 1)) * rng.randi_range(2, 14)
					run(s, t, a.x, a.y, mini(b.x, D.COLS - 1), mini(b.y, D.ROWS - 1))
				elif (t == "stop" or t == "tram") and not s.tram.lines.is_empty():
					var l = s.tram.lines[rng.randi() % s.tram.lines.size()]
					var c: int = l.cells[rng.randi() % l.cells.size()]
					if t == "stop":
						c = maxi(0, s.step_cell(c, rng.randi() % 4))
					s.build(t, c % D.COLS, c / D.COLS)
				else:
					s.build(t, a.x, a.y)
			for q in 20:
				s.update(0.05)
				look(s, "soak %d" % sd)
			most = maxi(most, s.tram.trams.size())
			_grid(s, sd)
			if fails > 12:
				return
		print("  soak %d: up to %d trams, %d rode, %d fines" % [sd, most, s.tram.riders, s.fines])


func _grid(s, sd: int) -> void:
	for i in s.NCELLS:
		if s.rail[i] == 0:
			continue
		var x: int = i % D.COLS
		var y: int = i / D.COLS
		if s.beside_building(x, y):
			check("soak %d: track beside a building" % sd, false)
		var arms: Array = s._arms(i, true, null)
		if arms.size() > 2:
			check("soak %d: branch" % sd, false)
		if s.road[i] > 0:
			var ra: Array = s._arms(i, false, null)
			for d in arms:
				for e in ra:
					if d >> 1 == e >> 1:
						check("soak %d: crossing not straight" % sd, false)
			if s.ctrl[i] != 0:
				check("soak %d: control on a crossing" % sd, false)
