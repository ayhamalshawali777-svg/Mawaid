extends SceneTree
## Version 1.9: ambulance, rush hours, star rules, challenges, stickers, lessons, traffic view and the film at the end of a stage.
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/tests/town_test.gd   (expect "fails: 0")
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Lv = preload("res://scripts/core/levels.gd")
const Save = preload("res://scripts/systems/save.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Town = preload("res://scripts/systems/i18n_town.gd")
const Ch = preload("res://scripts/core/challenges.gd")
const Ach = preload("res://scripts/core/achievements.gd")
const Lessons = preload("res://scripts/core/lessons.gd")
const Sk = preload("res://scripts/core/skills.gd")
const Audio = preload("res://scripts/systems/audio.gd")
const HelpArt = preload("res://scripts/ui/help_art.gd")
var game
var frame := 0
var fails := 0
var before := {}
var seen_film := 0
var smallest := 9999
var left_x := 1e9
var right_x := -1e9


func check(what: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("FAIL  ", what)


func field(id: int, houses: Array, garages: Array) -> Object:
	var st: Dictionary = Lv.get_level(id)
	for k in ["water", "rocks", "roads", "bridges", "oneways", "landmarks", "services"]:
		st[k] = []
	st.merge({"houses": houses, "garages": garages, "area": [0, 0, D.COLS, D.ROWS], "core": [0, 0, D.COLS, D.ROWS], "events": false, "perks": false, "venue": 0,
		"money": 5000, "max_angry": 99999, "max_acc": 99999, "max_cars": 99999, "goal": 0, "grow": {"first": 99999, "every": 99999}}, true)
	var s = Sim.new()
	s.setup(st, 5)
	return s


func _init() -> void:
	Save.load_data()
	_texts()
	_stars()
	_ambulance()
	_services()
	_rush()
	_challenges()
	_lessons()
	_stickers()
	Save.set_setting("lang", "ar")
	for i in range(1, 5):
		Save.set_stars(i, 1)
	game = load("res://scripts/game/game.gd").new()
	game.stage_id = 5
	root.add_child(game)


func _texts() -> void:
	for k in Town.EN:
		check("Arabic text for " + k, Town.AR.has(k))
		if Town.AR.has(k):
			for mark in ["%d", "%s"]:
				check("same places to fill in: " + k, str(Town.EN[k]).count(mark) == str(Town.AR[k]).count(mark))
	for k in Town.AR:
		check("English text for " + k, Town.EN.has(k))
	for p in Lessons.PAGES:
		check("page %s has texts" % p[0], Tr.t("help.%s.t" % p[0]) != "help.%s.t" % p[0] and Tr.t("help.%s.b" % p[0]) != "help.%s.b" % p[0])
		check("page %s has a picture" % p[0], HelpArt.new().has_method("_" + str(p[0])))
	for id in Ach.ORDER:
		check("sticker %s has texts" % id, Tr.t("st." + id) != "st." + id and Tr.t("st.%s.d" % id) != "st.%s.d" % id)
	for f in ["siren", "amb_ok", "amb_late", "rush", "tram_bell", "challenge", "sticker", "lesson", "film", "layer_on", "layer_off", "w_crane", "w_clank0", "w_clank1", "w_screw", "w_beep"]:
		check("sound " + f, ResourceLoader.exists("res://audio/%s.res" % f))


## More than three angry customers cost the third star; a late ambulance costs one each, never the last.
func _stars() -> void:
	var s = field(14, [[10, 5]], [[0, 20, 5]])
	s.win = true
	s.served = 50
	var said := []
	for n in [0, 3, 4, 6, 7]:
		s.upset = n
		s.angry = n
		said.append(s.stars())
	check("angry customers and stars %s" % [said], said == [3, 3, 2, 2, 1])
	s.upset = 0
	s.angry = 9                                  # all of them waited for the tram
	check("the tram costs no star", s.stars() == 3)
	s.amb.missed = 1
	check("one late ambulance", s.stars() == 2)
	s.amb.missed = 5
	check("never the last star", s.stars() == 1)


func _ambulance() -> void:
	var s = field(14, [[6, 5], [30, 5], [30, 14], [6, 14]], [[0, 18, 4], [1, 18, 13]])
	for x in range(5, 33):
		s.build("road", x, 6)
		s.build("road", x, 12)
	for y in range(7, 12):
		s.build("road", 5, y)
		s.build("road", 32, y)
	for p in [[30, 13], [6, 13]]:
		s.build("road", p[0], p[1])
	s._add_service("hospital")
	var home = s.service("hospital")
	for y in range(7, 12):                 # from the street above to the street below, past the hospital
		s.build("road", home.x - 1, y)
	s.st["duration"] = 2000
	s.st["spawn"] = 3.0
	var gave_way := 0
	var near := 0
	var rides := 0
	var was := false
	var steady := 0
	while s.time < 700.0:
		s.update(0.05)
		if s.amb.on and not was:
			rides += 1
		was = s.amb.on
		if s.amb.on and s.amb.state == "go":
			for c in s.cars:
				if s.amb.hears(c.pos):
					near += 1
					if c.pull > 0.5:
						gave_way += 1
		else:
			steady += 1
	check("ambulances come (%d)" % rides, rides >= 4)
	check("on open roads they are in time (%d of %d)" % [s.amb.saved, rides], s.amb.saved >= rides - 1)
	check("cars that hear it pull over (%d of %d)" % [gave_way, near], near > 0 and gave_way > near / 2)
	check("traffic goes on afterwards (%d served)" % s.served, s.served > 60)
	check("none before stage 11", not bool(Lv.get_level(10).get("amb", false)) and bool(Lv.get_level(11).get("amb", false)))


## Every town has room for both buildings; the vehicle comes out of the bay, stays at the house, drives home; a house without a way
## to the hospital makes the countdown run until the road is there.
func _services() -> void:
	for id in range(9, 31):
		var st: Dictionary = Lv.get_level(id)
		var q := Sim.new()
		q.setup(st, 7)
		var a = q.service("hospital")
		var b = q.service("firestation")
		check("stage %d: hospital %s, fire station %s" % [id, a != null, b != null], (a != null) == (id >= 11) and (b != null) == (id >= 15))
		for h in [a, b]:
			if h == null:
				continue
			var free := true
			for y in range(h.y - 1, h.y + 3):
				for x in range(h.x - 1, h.x + 3):
					var i: int = q.idx(x, y)
					if q.terrain[i] != 0 or (q.bld[i] >= 0 and q.buildings[q.bld[i]] != h):
						free = false
			check("there is room for a road around it", free)
			check("nobody takes it down", q.erase_info(h.x, h.y).get("err", "") == "err.house")
	# they must not take the last lot of the stage's own building
	for id in range(11, 31):
		var st: Dictionary = Lv.get_level(id)
		if int(st.get("venue", 0)) > 0:
			var q := Sim.new()
			q.setup(st, 7)
			for k in 320:
				q.update(0.05)
			check("stage %d: its own building still finds a place" % id, q._venue_t < 0.0)
	for kind in ["amb", "fire"]:
		var s = field(14, [[6, 5], [30, 5], [30, 14]], [[0, 18, 13]])
		s.st["services"] = ["hospital", "firestation"]
		s.st["amb"] = kind == "amb"
		s.st["fire"] = kind == "fire"
		s.st["duration"] = 0
		s._add_service("hospital" if kind == "amb" else "firestation")
		var sv = s.service("hospital" if kind == "amb" else "firestation")
		check("%s: a place in the middle" % kind, sv != null)
		for x in range(5, 33):
			s.build("road", x, 6)
		var e = s.amb if kind == "amb" else s.fire
		e._next = 0.0
		for k in 20:
			s.update(0.05)
		check("%s: no road, so the player is called" % kind, e.on and e.state == "call" and e.left > 60.0 and not e.siren() and s.emergency() == e)
		var y: int = sv.y - 1
		while y > 6:
			s.build("road", sv.x, y)
			y -= 1
		if sv.y - 1 == 6 or s.doors_of(sv).is_empty():
			for yy in range(7, sv.y + 1):
				s.build("road", sv.x - 1, yy)
		for k in 14:
			s.update(0.05)
		check("%s: with the road it sets off, out of the bay" % kind, e.state == "go" and e.yard > 0.0 and e.pos.distance_to(s.center(e.cur)) > 20.0)
		check("%s: its siren is on" % kind, e.siren())
		var at_house := 0.0
		var seen := {}
		var jump := 0.0
		var last: Vector2 = e.pos
		var hot := 0.0
		for k in 4000:
			s.update(0.05)
			if not e.on:
				break
			seen[e.state] = true
			hot = maxf(hot, e.flames)
			jump = maxf(jump, last.distance_to(e.pos))
			last = e.pos
			if e.state == "care":
				at_house += 0.05
		check("%s: at the house and home again (%s)" % [kind, seen.keys()], seen.has("care") and seen.has("back") and seen.has("in") and e.saved == 1 and e.missed == 0)
		check("%s: it stays for a while (%.1f s)" % [kind, at_house], at_house >= 7.0)
		check("%s: it drives, it does not jump (%.1f px)" % [kind, jump], jump < 14.0)
		check("%s: it ends in the bay" % kind, last.distance_to(s.center(s.idx(sv.x, sv.y)) + Vector2(19, 19)) < 45.0)
		check("%s: only the fire burns (%.2f)" % [kind, hot], (hot > 0.4) == (kind == "fire"))
		# nobody builds the road: too late
		for c in s.doors_of(sv):
			s.build("erase", c % D.COLS, c / D.COLS)
		s.time = 0.0
		e._next = 0.0
		for k in 2000:
			s.update(0.05)
			if e.missed > 0:
				break
		check("%s: without a road it is too late" % kind, e.missed == 1 and not e.on)
		s.win = true
		s.accidents = 0
		s.upset = 0
		s.served = 1
		s.wait_sum = 0.0
		check("%s: that costs a star" % kind, s.stars() == 2)



func _rush() -> void:
	var s = field(14, [[6, 5], [10, 5], [30, 5], [26, 5]], [[0, 16, 4], [1, 20, 4]])
	for x in range(5, 33):
		s.build("road", x, 6)
	s.st["duration"] = 340
	var told := []
	s.toast.connect(func(k, _a = null, _b = null) -> void: if str(k).begins_with("toast.rush"): told.append(k))
	var phases := {}
	var most := 0
	while s.time < 335.0 and not s.over:
		s.update(0.05)
		if s.commute.phase != "":
			phases[s.commute.phase] = int(phases.get(s.commute.phase, 0)) + 1
		most = maxi(most, s.commute.on_road)
	check("morning and evening %s" % [phases], phases.has("morning") and phases.has("evening"))
	check("a warning before each %s" % [told], told.has("toast.rush_morning") and told.has("toast.rush_evening"))
	check("private cars are on the road (%d at once)" % most, most >= 1 and s.commute.trips >= 4)
	var h: PackedFloat32Array = PackedFloat32Array(s.heat)
	var top := 0.0
	for v in h:
		top = maxf(top, v)
		if is_nan(v) or v < 0.0:
			check("traffic values are sound", false)
			break
	check("the traffic view has something to show", h.size() == s.NCELLS and top > 0.0)


func _challenges() -> void:
	for id in range(1, 31):
		check("two challenges in stage %d" % id, Ch.of(id).size() == 2)
		for ch in Ch.of(id):
			check("text of " + str(ch), load("res://scripts/game/game.gd").challenge_text(ch).find("ch.") < 0)
			var tools: Array = Lv.get_level(id)["tools"]
			check("possible in stage %d: %s" % [id, ch], (ch[0] != "fines" or tools.has("radar")) and (ch[0] != "tram" or tools.has("tram")) and (ch[0] != "amb" or bool(Lv.get_level(id)["amb"])) and (ch[0] != "vip" or float(Lv.get_level(id)["vip"]) > 0.0) and (ch[0] != "combo" or float(Lv.get_level(id)["combo"]) > 0.0))
	var c: int = Save.coins()
	check("a challenge pays", Save.claim_challenges(1, 1) == Ch.reward(1) and Save.coins() == c + Ch.reward(1))
	check("only once", Save.claim_challenges(1, 1) == 0)
	check("the other one too", Save.claim_challenges(1, 3) == Ch.reward(1) and Save.challenges(1) == 3)
	# the whole tree is affordable before the last stage: two stars on average and no challenge at all
	var sum := 0
	for id in range(1, 30):
		var st: Dictionary = Lv.get_level(id)
		var s = Sim.new()
		s.setup(st.duplicate(true), 3)
		s.win = true
		s.time = float(st["duration"]) * 0.85
		s.served = int(st["goal"])
		s.upset = 5
		s.angry = 5
		sum += int(Sk.coins_for(s, st, {})["total"])
	var cost: int = Sk.progress({}).y
	check("two stars everywhere pay the tree before stage 30 (%d of %d)" % [sum, cost], sum >= cost)
	Save.reset_progress()


func _lessons() -> void:
	check("a new player starts with three", Lessons.due(1) == ["look", "p1", "p2"])
	for id in ["look", "p1", "p2"]:
		Save.set_seen(id)
	check("then none", Lessons.due(1).is_empty())
	check("the ambulance page is locked", not Lessons.open("hosp") and not Lessons.open("fire") and not Lessons.open("tram"))
	var told := {}
	for id in range(1, 31):
		var due: Array = Lessons.due(id)
		check("not too many before stage %d" % id, due.size() <= Lessons.MOST)
		for p in due:
			check("%s is not taught too late" % p, Lessons.from(p) == id)
			check("open while it is taught: " + p, Lessons.open(p))
			told[p] = true
			Save.set_seen(p)
		Save.set_stars(id, 1)
	for p in Lessons.PAGES:
		check("taught: " + str(p[0]), told.has(p[0]) or int(p[1]) == 1)
	Save.reset_progress()


func _stickers() -> void:
	check("nothing yet", Save.claim_stickers().is_empty())
	Save.count_up({"served": 100})
	var c: int = Save.coins()
	check("the hundredth car", Save.claim_stickers() == ["cars100"] and Save.coins() == c + int(Ach.LIST["cars100"][4]))
	check("once", Save.claim_stickers().is_empty())
	Save.set_paint("tram", 1)
	check("a locked paint stays locked", Save.paint("tram") == 0)
	for kind in Ach.PAINT:
		for n in range(1, Ach.PAINT[kind].size()):
			check("%s %d has a sticker" % [kind, n], Ach.source(kind, n) != "")
	Save.reset_progress()
	check("a reset empties the album", Save.stickers() == 0)


func _state() -> Dictionary:
	var s = game.sim
	var b := []
	for q in s.buildings:
		b.append([q.removed, q.bays, q.turbo, q.unlocked, q.closing, q.build_t])
	return {"road": s.road.duplicate(), "ctrl": s.ctrl.duplicate(), "bld": s.bld.duplicate(), "terrain": s.terrain.duplicate(), "rail": s.rail.duplicate(), "stop": s.stop.duplicate(),
		"radar": s.radar.duplicate(), "oneway": s.oneway.duplicate(), "b": b, "time": s.time, "cars": s.cars.size(), "cleared": game.build.cleared.duplicate(), "view": [game.town.rig.dist, game.town.rig.focus, game.town.rig.yaw]}


func _buttons(n: Node, out: Array) -> Array:
	for c in n.get_children():
		if c is Button:
			out.append(c)
		_buttons(c, out)
	return out


func _process(_d: float) -> bool:
	frame += 1
	var s = game.sim
	match frame:
		4:
			game._begin()
			check("a lesson comes first", game.phase == "intro" and game.modal != null)
			game._start_play()
		6:
			check("the traffic button is in the top bar", game.hud.btn_heat != null and game.hud.btn_heat.get_global_rect().end.y <= 60.0)
			game.hud.btn_heat.button_pressed = true
			check("traffic view on", game.marks.heat_on)
		10:
			game.hud.btn_heat.button_pressed = false
			check("and off", not game.marks.heat_on)
			s.money = 3000
			var put := 0
			for k in 14:
				for y in range(s.y0 if "y0" in s else 6, D.ROWS):
					var got := false
					for x in D.COLS:
						if s.road[s.idx(x, y)] == 0 and s.build("road", x, y) == "":
							put += 1
							got = true
							if put % 6 == 0:
								break
					if got:
						break
				s.time += 9.0
				game.replay._wait = 0.0
				game.replay.watch(s, game.build, 0.1)
			check("the film has notes (%d)" % game.replay.notes.size(), game.replay.notes.size() >= 5)
			s.win = true
			s.served = 40
			before = _state()
			game._show_result()
			check("the film starts by itself after the first win", game.phase == "film" and not game.hud.visible)
		_:
			if frame > 10 and game.phase == "film":
				seen_film += 1
				smallest = mini(smallest, s.road.count(1))
				var mid: float = game.town.rig.cam.global_position.x / 8.0 * 38.0
				left_x = minf(left_x, mid)
				right_x = maxf(right_x, mid)
				game.replay.t += 0.12              # (a little faster than in the game)
			elif frame > 12:
				var after := _state()
				for k in before:
					check("the film leaves no trace: " + k, before[k] == after[k])
				check("it starts with fewer roads (%d of %d)" % [smallest, s.road.count(1)], smallest < s.road.count(1))
				check("the camera moves from side to side (%.0f)" % (right_x - left_x), right_x - left_x > 60.0)
				check("back to the result", game.phase == "result" and game.hud.visible and game.modal.visible)
				game._start_film()
				game.on_back()
				check("back ends the film", game.phase == "result" and game.modal.visible)
				var again := _state()
				check("and leaves no trace either", before["road"] == again["road"] and before["b"] == again["b"])
				print("film frames: ", seen_film, "   fails: ", fails)
				quit(1 if fails > 0 else 0)
				return true
	return frame > 2000
