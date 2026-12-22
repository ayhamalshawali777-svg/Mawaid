extends SceneTree
## Unit-style checks for the main-version mechanics: godot --headless --path . -s tools/mech_test.gd
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Bot = preload("res://tools/bot.gd")
const Construction = preload("res://scripts/game/construction.gd")
var fails := 0

func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1

func _init() -> void:
	# --- one-way pathfinding
	var st: Dictionary = D.stage_by_id(1).duplicate(true)
	var sim = Sim.new()
	sim.setup(st, 5)
	for x in range(3, 10):
		sim.road[sim.idx(x, 12)] = 1
		sim.oneway[sim.idx(x, 12)] = 1   # east
	sim.net_ver += 1
	var east_end: int = sim.idx(9, 12)
	var west_end: int = sim.idx(3, 12)
	var back = sim.find_path([east_end * 4, east_end * 4 + 1, east_end * 4 + 2, east_end * 4 + 3], {west_end: [null]})
	var fwd = sim.find_path([west_end * 4, west_end * 4 + 1, west_end * 4 + 2, west_end * 4 + 3], {east_end: [null]})
	check("one-way blocks the wrong direction", back == null)
	check("one-way allows the right direction", fwd != null and fwd.size() == 6)
	# --- set_oneway / erase
	var s2 = Sim.new()
	s2.setup(D.stage_by_id(14).duplicate(true), 5)
	check("fixed roads cannot be erased", s2._erase(s2.st["roads"][0][0], s2.st["roads"][0][1]) == "err.fixed")
	check("prebuilt one-ways loaded", s2.st["oneways"].size() > 0 and s2.oneway[s2.idx(s2.st["oneways"][0][0], s2.st["oneways"][0][1])] > 0)
	# --- perks
	var s3 = Sim.new()
	var st3: Dictionary = D.stage_by_id(10).duplicate(true)
	s3.setup(st3, 5)
	var m0: int = s3.money
	s3.apply_perk("cash")
	s3.apply_perk("wallet")
	s3.apply_perk("insurance")
	check("cash perk", s3.money == m0 + 180)
	check("wallet perk", absf(s3.perk_pay - 1.25) < 0.001)
	check("insurance perk", s3.shields == 2)
	# perk offers appear over time
	var s4 = Sim.new()
	s4.setup(D.stage_by_id(10).duplicate(true), 6)
	var t := 0.0
	var offered := false
	while t < 120.0 and not offered:
		s4.update(0.1)
		t += 0.1
		offered = not s4.perk_choices.is_empty()
	check("perk cards are offered (%d choices at %.0fs)" % [s4.perk_choices.size(), t], offered and s4.perk_choices.size() == 3)
	# --- VIP + combo in a bot run
	for id in [14, 20]:
		var s5 = Sim.new()
		s5.setup(D.stage_by_id(id).duplicate(true), 77)
		var bot = Bot.new(s5, 1.0)
		var tt := 0.0
		var nb := 0.5
		while tt < 260.0 and not s5.over:
			s5.update(0.05)
			if not s5.perk_choices.is_empty():
				s5.apply_perk(s5.perk_choices[0])
			tt += 0.05
			nb -= 0.05
			if nb <= 0.0:
				nb = 2.0
				bot.step()
		print("      L%d after %ds: served=%d vip=%d combo=%d acc=%d angry=%d" % [id, int(tt), s5.served, s5.vip_served, s5.combo_served, s5.accidents, s5.angry])
		if id == 14:
			check("VIP cars get served", s5.vip_served > 0)
		else:
			check("combo cars get served twice", s5.combo_served > 0)
	# --- blackout turns signals off
	var s6 = Sim.new()
	s6.setup(D.stage_by_id(16).duplicate(true), 5)
	var ci: int = s6.idx(10, 3)
	s6.road[ci] = 1
	s6.ctrl[ci] = 1
	check("signal is live normally", s6.signal_live(ci))
	s6.blackout_until = 20.0
	check("signal is dark during a power cut", not s6.signal_live(ci))
	# --- road planning + construction crew
	var s7 = Sim.new()
	s7.setup(D.stage_by_id(1).duplicate(true), 5)
	var cr = Construction.new()
	cr.setup(s7)
	var m7: int = s7.money
	var planned := 0
	for x in range(5, 11):
		if cr.plan_add(x, 9, 1) == "":
			planned += 1
	check("planning does not build or charge", planned == 6 and s7.road[s7.idx(7, 9)] == 0 and s7.money == m7)
	check("plan cost is the sum of the tiles", cr.plan_total() == planned * D.TOOL_INFO["road"]["cost"])
	cr.plan_remove(10, 9)
	check("a planned tile can be removed", cr.plan.size() == planned - 1)
	check("confirming pays up front", cr.confirm() == "" and s7.money == m7 - (planned - 1) * D.TOOL_INFO["road"]["cost"] and cr.busy())
	check("tiles are not roads before the crew arrives", s7.road[s7.idx(7, 9)] == 0)
	for k in 400:
		cr.update(0.05)
	var built := 0
	for x in range(5, 10):
		if s7.road[s7.idx(x, 9)] == 1:
			built += 1
	check("crew finishes the planned road", built == planned - 1 and not cr.busy())
	check("avenue upgrade is plannable", cr.plan_add(6, 9, 2) == "")
	check("planning is refused without money", (func():
		s7.money = 0
		return cr.plan_add(8, 10, 1) == "err.money").call())
	print("fails: ", fails)
	quit(1 if fails > 0 else 0)
