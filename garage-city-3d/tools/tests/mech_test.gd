extends SceneTree
## Unit-style checks for the main-version mechanics: godot --headless --path . -s tools/tests/mech_test.gd
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Bot = preload("res://tools/dev/bot.gd")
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
	# --- a new house is BUILT (site, then residents), it does not just appear
	var sh = Sim.new()
	sh.setup(D.stage_by_id(6).duplicate(true), 11)
	var nb0: int = sh.buildings.size()
	var started := false
	var newh = null
	for _i in 4000:
		sh.update(0.05)
		if sh.buildings.size() > nb0 and sh.buildings[sh.buildings.size() - 1].kind == "house":
			newh = sh.buildings[sh.buildings.size() - 1]
			started = true
			break
		nb0 = sh.buildings.size()
	check("growth adds a house", started and newh != null and newh.kind == "house")
	if newh != null:
		check("new house starts as a building site", newh.build_t > 6.0 and newh.build_t <= 9.0 and newh.pending.is_empty())
		var v0: int = sh.net_ver
		var reqs := 0
		var left0: float = newh.build_t
		for _i in int(left0 / 0.05) + 4:
			sh.update(0.05)
			if newh.build_t > 0.0:
				reqs += newh.pending.size()
		check("no requests while under construction", reqs == 0)
		check("finished: residents allowed and map redrawn", newh.build_t == 0.0 and sh.net_ver > v0)
	# --- nothing spawns on a road the player is planning or having built (a theatre on it would wipe it out)
	var sc = Sim.new()
	sc.setup(D.stage_by_id(20).duplicate(true), 31)
	sc.money = 100000
	var cc = Construction.new()
	cc.setup(sc)
	var strip: Array = []
	for yy in range(sc.area.position.y + 2, sc.area.end.y - 2, 3):
		for xx in range(sc.area.position.x + 1, sc.area.end.x - 1):
			var ci: int = sc.idx(xx, yy)
			if sc.terrain[ci] == 0 and sc.road[ci] == 0 and sc.bld[ci] < 0:
				if cc.plan_add(xx, yy, 1) == "":
					strip.append(Vector2i(xx, yy))
	check("planned a lot of road tiles", strip.size() > 40)
	var landed := 0
	var before: int = sc.buildings.size()
	for _r in 400:
		sc._lm_t = 0.0
		sc._venue_t = 0.0 if int(sc.st.get("venue", 0)) > 0 else -1.0
		sc._grow_t = 0.0
		sc.st["lm_max"] = 99
		sc._update_landmarks(0.05)
		sc._update_venue(0.05)
		sc._update_growth(0.05)
		sc._house_count = 0
	for k in range(before, sc.buildings.size()):
		var nb2 = sc.buildings[k]
		for yy in range(nb2.y, nb2.y + nb2.h):
			for xx in range(nb2.x, nb2.x + nb2.w):
				if cc.plan_has(xx, yy):
					landed += 1
	check("new buildings appeared (%d) but none on planned road tiles" % (sc.buildings.size() - before), sc.buildings.size() > before and landed == 0)
	# and while the crew is building them
	cc.confirm()
	landed = 0
	before = sc.buildings.size()
	var live := 0
	while cc.busy() and live < 6000:
		cc.update(0.05)
		live += 1
		if live % 20 == 0:
			sc._lm_t = 0.0
			sc._grow_t = 0.0
			sc._house_count = 0
			sc._update_landmarks(0.05)
			sc._update_growth(0.05)
	var missing := 0
	for pc in strip:
		if sc.road[sc.idx(pc.x, pc.y)] == 0:
			missing += 1
	check("every planned road tile was built (%d missing) while spawning was attempted (%d new elsewhere)" % [missing, sc.buildings.size() - before], missing == 0)
	# --- houses keep coming for the whole stage, with no count limit
	var sg = Sim.new()
	sg.setup(D.stage_by_id(30).duplicate(true), 11)
	var h0: int = sg._house_count
	var added := 0
	for _r in 200:
		var c0: int = sg._house_count
		sg._grow_t = 0.0
		sg._update_growth(0.05)
		added += sg._house_count - c0
	check("houses grow past the old limit (%d -> %d) until the map is full" % [h0, sg._house_count], added >= 20)
	var full: int = sg._house_count
	sg._grow_t = 0.0
	sg._update_growth(0.05)
	check("a full map just waits (no crash, no overlap)", sg._house_count >= full and sg._grow_t > 0.0)
	# --- power cuts: pay to restore, or buy a generator
	var pw = Sim.new()
	pw.setup(D.stage_by_id(16).duplicate(true), 4)
	check("stage 16 has power cuts, stage 1 has not", pw.has_power_cuts())
	pw.money = 1000
	check("nothing to fix without a cut", not pw.fix_power() and pw.money == 1000)
	pw.blackout_until = pw.time + 16.0
	check("restore power costs 30 and ends the cut", pw.fix_power() and pw.money == 970 and not pw.is_blackout())
	pw.blackout_until = pw.time + 16.0
	pw.money = 100
	check("not enough money for a generator", not pw.buy_generator() and pw.money == 100 and pw.is_blackout())
	pw.money = 300
	check("generator costs 230, ends the cut", pw.buy_generator() and pw.money == 70 and not pw.is_blackout() and not pw.buy_generator())
	var cuts := 0
	for _r in 300:
		pw._event_t = 0.0
		pw._update_events(0.05)
		if pw.is_blackout():
			cuts += 1
	check("no more power cuts after the generator (%d)" % cuts, cuts == 0)
	# --- perks
	var s3 = Sim.new()
	var st3: Dictionary = D.stage_by_id(10).duplicate(true)
	s3.setup(st3, 5)
	var m0: int = s3.money
	s3.apply_perk({"id": "cash", "r": 2, "n": 200})
	s3.apply_perk({"id": "wallet", "r": 2, "n": 25})
	s3.apply_perk({"id": "insurance", "r": 1, "n": 2})
	check("cash perk", s3.money == m0 + 200)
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
	for x in range(14, 20):
		if cr.plan_add(x, 11, 1) == "":
			planned += 1
	check("planning does not build or charge", planned == 6 and s7.road[s7.idx(16, 11)] == 0 and s7.money == m7)
	check("plan cost is the sum of the tiles (+ clearing fees)", cr.plan_total() == planned * D.TOOL_INFO["road"]["cost"] + cr.plan_fees())
	cr.plan_remove(19, 11)
	check("a planned tile can be removed", cr.plan.size() == planned - 1)
	var due: int = cr.plan_total()
	check("confirming pays up front", cr.confirm() == "" and s7.money == m7 - due and cr.busy())
	check("tiles are not roads before the crew arrives", s7.road[s7.idx(16, 11)] == 0)
	for k in 400:
		cr.update(0.05)
	var built := 0
	for x in range(14, 19):
		if s7.road[s7.idx(x, 11)] == 1:
			built += 1
	check("crew finishes the planned road", built == planned - 1 and not cr.busy())
	check("avenue upgrade is plannable", cr.plan_add(15, 11, 2) == "")
	check("a plan may cost more than there is, but it is not built then", (func():
		s7.money = 0
		return cr.plan_add(17, 12, 1) == "" and cr.confirm() == "err.money" and s7.money == 0 and not cr.busy()).call())
	# --- landmarks: depot needs an avenue, clinic needs a garage of its type nearby, early stages have none
	check("stage 1 has no landmarks", D.stage_by_id(1)["landmarks"].is_empty() and D.stage_by_id(11)["landmarks"].is_empty())
	check("depots start at stage 12, clinics at 17", D.stage_by_id(12)["landmarks"] == ["depot"] and D.stage_by_id(17)["landmarks"].has("clinic"))
	var s8 = Sim.new()
	s8.setup(D.stage_by_id(18).duplicate(true), 5)
	var spot := Vector2i(-1, -1)
	var spot2 := Vector2i(-1, -1)
	for yy in range(s8.area.position.y + 2, s8.area.end.y - 3):
		for xx in range(s8.area.position.x + 2, s8.area.end.x - 4):
			var free := true
			for qy in range(yy - 1, yy + 3):
				for qx in range(xx - 1, xx + 3):
					if s8.bld[s8.idx(qx, qy)] >= 0 or s8.road[s8.idx(qx, qy)] != 0 or s8.terrain[s8.idx(qx, qy)] != 0:
						free = false
			if free:
				if spot.x < 0:
					spot = Vector2i(xx, yy)
				elif spot2.x < 0 and absi(xx - spot.x) + absi(yy - spot.y) >= 6:
					spot2 = Vector2i(xx, yy)
	var dep = s8._add_landmark("depot", spot.x, spot.y)
	check("a street may be built next to a depot, but does not connect it", s8.build("road", spot.x - 1, spot.y) == "" and s8.doors_of(dep).is_empty())
	check("an avenue connects it", s8.build("avenue", spot.x - 1, spot.y) == "" and s8.doors_of(dep).size() == 1)
	var cl = s8._add_landmark("clinic", spot2.x, spot2.y, 1)
	check("clinic starts locked", not cl.unlocked)
	check("a road can be built in front of a locked clinic", s8.build("road", cl.x - 1, cl.y) == "" and not cl.unlocked)
	for k in 200:
		s8._update_houses(0.1)
	check("a locked clinic sends no cars yet", cl.pending.is_empty())
	s8._add_garage(1, cl.x + 3, cl.y)
	s8._update_landmarks(0.1)
	check("clinic opens when its garage is built nearby, the road already connects it", cl.unlocked and s8.doors_of(cl).size() == 1)
	# landmark traffic pays more
	var pay_before: int = s8.money
	var ent := {"t": 0.0, "tot": 1.0, "born": 0.0, "em": false, "vip": false, "then": -1, "stage2": false, "mult": 2.5}
	for b in s8.buildings:
		if b.kind == "garage" and b.type == 1:
			s8._finish_service(b, ent)
			break
	check("landmark jobs pay 2.5x", s8.money - pay_before == int(round(D.TYPES[1]["pay"] * 2.5)))
	# a long simulated run spawns landmarks in an advanced stage and keeps running
	var s9 = Sim.new()
	s9.setup(D.stage_by_id(24).duplicate(true), 11)
	s9.money = 99999
	for k in 6000:
		s9.update(0.05)
		s9.over = false
	check("landmarks appear over time in stage 24", s9.landmark_count() > 0)
	# featured venues: every stage opens its own building, with its own road rule
	const V = preload("res://scripts/core/venues.gd")
	var seen := {}
	var rules_ok := 0
	for id in range(1, 31):
		var sv = Sim.new()
		var stg: Dictionary = D.stage_by_id(id).duplicate(true)
		check("stage %d points at venue %d" % [id, id], int(stg["venue"]) == id)
		sv.setup(stg, 5)
		sv.money = 99999
		for k in 400:
			sv.update(0.05)
			sv.over = false
		var vb = null
		for b in sv.buildings:
			if b.kind == "landmark" and b.lm == "venue":
				vb = b
		if vb == null:
			check("stage %d venue opened" % id, false)
			continue
		seen[vb.vid] = true
		var rule: String = V.def(id)["rule"]
		var spot_ok := Vector2i(-1, -1)
		for q in [Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(2, 0), Vector2i(2, 1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, 2), Vector2i(1, 2)]:
			var qi: int = sv.idx(vb.x + q.x, vb.y + q.y)
			if sv.terrain[qi] == 0 and sv.road[qi] == 0 and sv.bld[qi] < 0:
				spot_ok = Vector2i(vb.x + q.x, vb.y + q.y)
				break
		var e1: String = sv.build("road", spot_ok.x, spot_ok.y)
		var d1: int = sv.doors_of(vb).size()
		var e2: String = sv.build("avenue", spot_ok.x, spot_ok.y)
		var d2: int = sv.doors_of(vb).size()
		var good := e1 == "" and e2 == ""
		match rule:
			"avenue":
				good = good and d1 < d2
			"road":
				good = good and d1 > d2
			_:
				good = good and d1 == d2 and d1 >= 1
		if good:
			rules_ok += 1
		else:
			print("   venue rule mismatch stage ", id, " rule ", rule, " e1=", e1, " e2=", e2, " d1=", d1, " d2=", d2)
	check("30 different venues opened", seen.size() == 30)
	check("roads can always be built at every venue and only the right kind connects it", rules_ok == 30)
	# a venue that waits for served cars opens once they are served
	var sv5 = Sim.new()
	sv5.setup(D.stage_by_id(5).duplicate(true), 5)
	for k in 400:
		sv5.update(0.05)
		sv5.over = false
	var vb5 = null
	for b in sv5.buildings:
		if b.lm == "venue":
			vb5 = b
	check("boat rental starts locked", vb5 != null and not vb5.unlocked)
	sv5.served = vb5.need
	sv5._update_venue(0.1)
	check("boat rental opens after enough cars", vb5.unlocked)
	# built-in main roads stay, but what the player builds on them (bridge / signal / roundabout) can be removed again
	var sf = null
	var fx := -1
	var fy := -1
	for sid in range(1, 31):
		var cand = Sim.new()
		cand.setup(D.stage_by_id(sid).duplicate(true), 5)
		for yy in range(cand.area.position.y + 1, cand.area.end.y - 1):
			for xx in range(cand.area.position.x + 1, cand.area.end.x - 1):
				var ii: int = cand.idx(xx, yy)
				if cand.fixed[ii] == 1 and cand.ctrl[ii] == 0 and cand.bld[ii] < 0 and cand.nbr_count(ii) == 3:
					sf = cand
					fx = xx
					fy = yy
					break
			if sf != null:
				break
		if sf != null:
			break
	check("found a built-in junction cell", sf != null)
	if sf != null:
		var fi: int = sf.idx(fx, fy)
		sf.money = 9999
		check("plain built-in road cannot be erased", sf.build("erase", fx, fy) == "err.fixed")
		check("signal placed on it", sf.build("signal", fx, fy) == "" and sf.ctrl[fi] == 1)
		var m1: int = sf.money
		check("signal removable", sf.build("erase", fx, fy) == "" and sf.ctrl[fi] == 0 and sf.road[fi] > 0 and sf.money > m1)
		check("road itself still protected", sf.build("erase", fx, fy) == "err.fixed" and sf.road[fi] > 0)
		check("roundabout placed", sf.build("round", fx, fy) == "" and sf.ctrl[fi] == 2)
		check("roundabout removable", sf.build("erase", fx, fy) == "" and sf.ctrl[fi] == 0 and sf.road[fi] > 0)
		check("bridge placed on built-in road", sf.build("bridge", fx, fy) == "" and sf.ctrl[fi] == 3)
		check("bridge removable, road stays", sf.build("erase", fx, fy) == "" and sf.ctrl[fi] == 0 and sf.road[fi] > 0 and sf.fixed[fi] == 1)
		# the level's own bridges are part of the city and stay
		var own = null
		for sid2 in range(1, 31):
			var c2 = Sim.new()
			c2.setup(D.stage_by_id(sid2).duplicate(true), 5)
			for ii2 in c2.NCELLS:
				if c2.base_ctrl[ii2] == 3:
					own = [c2, ii2]
					break
			if own != null:
				break
		if own != null:
			var oi: int = own[1]
			check("level's own bridge cannot be erased", own[0].build("erase", oi % own[0].COLS, oi / own[0].COLS) == "err.fixed" and own[0].ctrl[oi] == 3)
	# on the player's own roads too: first press removes the signal / roundabout / bridge, the road needs a second press
	var sp = Sim.new()
	sp.setup(D.stage_by_id(1).duplicate(true), 5)
	sp.money = 9999
	var pc := Vector2i(-1, -1)
	for yy in range(sp.area.position.y + 2, sp.area.end.y - 2):
		for xx in range(sp.area.position.x + 2, sp.area.end.x - 2):
			var okc := true
			for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: int = sp.idx(xx + o.x, yy + o.y)
				if sp.road[q] != 0 or sp.bld[q] >= 0 or sp.terrain[q] != 0:
					okc = false
			if okc and pc.x < 0:
				pc = Vector2i(xx, yy)
	check("found a free plus shape", pc.x >= 0)
	if pc.x >= 0:
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			sp.build("road", pc.x + o.x, pc.y + o.y)
		var pi: int = sp.idx(pc.x, pc.y)
		check("own signal placed", sp.build("signal", pc.x, pc.y) == "" and sp.ctrl[pi] == 1)
		check("1st erase removes only the signal", sp.build("erase", pc.x, pc.y) == "" and sp.ctrl[pi] == 0 and sp.road[pi] > 0)
		check("2nd erase removes the road", sp.build("erase", pc.x, pc.y) == "" and sp.road[pi] == 0)
		sp.build("road", pc.x, pc.y)
		check("own roundabout placed", sp.build("round", pc.x, pc.y) == "" and sp.ctrl[pi] == 2)
		check("roundabout first, road second", sp.build("erase", pc.x, pc.y) == "" and sp.road[pi] > 0 and sp.build("erase", pc.x, pc.y) == "" and sp.road[pi] == 0)
		sp.build("road", pc.x, pc.y)
		check("own bridge over a road", sp.build("bridge", pc.x, pc.y) == "" and sp.ctrl[pi] == 3)
		check("bridge off first, road stays", sp.build("erase", pc.x, pc.y) == "" and sp.ctrl[pi] == 0 and sp.road[pi] > 0)
	# a bridge over water is the road there: one erase removes all of it
	var sw = null
	var wi := -1
	for sid3 in range(1, 31):
		var c3 = Sim.new()
		c3.setup(D.stage_by_id(sid3).duplicate(true), 5)
		for ii3 in c3.NCELLS:
			if c3.terrain[ii3] == 1 and c3.road[ii3] == 0 and c3.bld[ii3] < 0:
				sw = c3
				wi = ii3
				break
		if sw != null:
			break
	check("found water", sw != null)
	if sw != null:
		sw.money = 9999
		check("bridge on water placed", sw.build("bridge", wi % sw.COLS, wi / sw.COLS) == "" and sw.road[wi] > 0 and sw.ctrl[wi] == 3)
		check("one erase clears bridge and road on water", sw.build("erase", wi % sw.COLS, wi / sw.COLS) == "" and sw.road[wi] == 0 and sw.ctrl[wi] == 0)
	# --- one-way main road: joining it from a side street and turning off it work (the old game trapped the cars)
	var ow = Sim.new()
	ow.setup(_empty_stage(), 5)
	for x in range(4, 16):
		ow.road[ow.idx(x, 8)] = 1
		ow.oneway[ow.idx(x, 8)] = 1          # east
	for y in [9, 10]:
		ow.road[ow.idx(6, y)] = 1            # the house's side street
		ow.road[ow.idx(12, y)] = 1           # the garage's side street
	ow._add_house(6, 11)
	var wg = ow._add_garage(0, 12, 11)
	ow.net_ver += 1
	var hb = ow.buildings[0]
	var wr := Sim.Req.new()
	wr.p = 90.0
	wr.pm = 90.0
	hb.pending.append(wr)
	check("a house on a side street reaches a garage over the one-way road", ow._try_dispatch(hb) and ow.cars.size() == 1)
	var tw := 0.0
	while tw < 60.0 and wg.used() == 0:
		ow._update_cars(0.05)
		ow.time += 0.05
		tw += 0.05
	check("and the car arrives (%.0f s)" % tw, wg.used() == 1)
	check("against the arrow there is still no way", ow.find_path([ow.idx(12, 9) * 4 + 3], {ow.idx(6, 9): [null]}) == null)
	# --- two garages of one type: the cars spread out
	var tw2 = Sim.new()
	tw2.setup(_empty_stage(), 5)
	for x in range(4, 26):
		tw2.road[tw2.idx(x, 8)] = 1
	tw2._add_house(4, 9)
	var near = tw2._add_garage(0, 8, 9)
	var far = tw2._add_garage(0, 22, 9)
	var h2 = tw2.buildings[0]
	var sent := {near: 0, far: 0}
	for k in 8:
		var q2 := Sim.Req.new()
		q2.p = 90.0
		q2.pm = 90.0
		h2.pending.append(q2)
	for k in 600:
		var c2: int = tw2.cars.size()
		if not h2.pending.is_empty() and tw2._try_dispatch(h2) and tw2.cars.size() > c2:
			sent[tw2.cars[tw2.cars.size() - 1].garage] += 1
		tw2._update_cars(0.05)
		tw2.time += 0.05
	check("busy garage: cars also use the other one (%d near, %d far)" % [sent[near], sent[far]], sent[near] >= 2 and sent[far] >= 2)
	# --- demolishing a garage with cars in it: ordered now, done when it is empty
	var dm = Sim.new()
	dm.setup(_empty_stage(), 5)
	dm.money = 1000
	var dc = Construction.new()
	dc.setup(dm)
	check("site starts, rocks under it are paid", (func():
		dm.terrain[dm.idx(10, 10)] = 2
		dm.terrain[dm.idx(11, 11)] = 2
		return dc.start_site(0, 10, 10) == "" and dm.money == 1000 - 110 - 20).call())
	check("bays can be ordered while it is being built", dc.upgrade_site("bay", 10, 10) == "" and dc.upgrade_site("bay", 11, 11) == "" and dm.money == 870 - 70 - 110)
	for k in 800:
		dc.update(0.05)
	var dg = dm.garage_at_cell(10, 10)
	check("rocks are gone and the garage opens with 3 bays", dg != null and dg.bays == 3 and dm.terrain[dm.idx(10, 10)] == 0 and dm.terrain[dm.idx(11, 11)] == 0)
	dg.active.append({"t": 0.0, "tot": 5.0, "born": 0.0, "em": false, "vip": false, "then": -1, "stage2": false, "mult": 1.0})
	var bk: int = dm.money
	check("a garage in use can be marked for demolition", dc.plan_add_demo(10, 10, true) == "" and dc.confirm() == "" and dg.closing and dm.garage_at_cell(10, 10) != null)
	check("it takes no new cars", dm._garage_targets(0, false).is_empty())
	dc.update(0.05)
	check("nothing is torn down while a car is inside", dm.garage_at_cell(10, 10) != null)
	dg.active.clear()
	for k in 200:
		dc.update(0.05)
	check("the crew comes once it is empty and three quarters are paid back", dm.garage_at_cell(10, 10) == null and dm.money == bk + int((110 + 70 + 110) * 0.75))
	# --- one-way on a bridge, along the bridge only
	var br = Sim.new()
	br.setup(_empty_stage(), 5)
	br.money = 1000
	for x in range(5, 12):
		br.road[br.idx(x, 6)] = 1
	br.net_ver += 1
	br.build("bridge", 8, 6)
	check("one-way along a bridge", br.set_oneway(8, 6, 0) == "" and br.oneway[br.idx(8, 6)] == 1)
	check("not across it", br.set_oneway(8, 6, 2) == "err.bridge_axis")
	check("cars obey it", br.find_path([br.idx(5, 6) * 4], {br.idx(11, 6): [null]}) != null and br.find_path([br.idx(11, 6) * 4 + 1], {br.idx(5, 6): [null]}) == null)
	# --- junction warnings only where traffic really crosses
	var jt = Sim.new()
	jt.setup(_empty_stage(), 5)
	for x in range(5, 12):
		jt.road[jt.idx(x, 6)] = 1
	for y in range(3, 10):
		jt.road[jt.idx(8, y)] = 1
	jt.net_ver += 1
	jt._update_busy(1.0)
	check("a new junction needs no signal", jt.busy_cells.is_empty())
	for k in 12:
		jt._count_flow(jt.idx(8, 6), 0)
	jt._update_busy(1.0)
	check("traffic on one road only: still none", jt.busy_cells.is_empty())
	for k in 3:
		jt._count_flow(jt.idx(8, 6), 1)
	jt._update_busy(1.0)
	check("heavy crossing traffic: warning", jt.busy_cells == [jt.idx(8, 6)])
	jt.time += 120.0
	jt._update_busy(1.0)
	check("the warning goes away when the traffic does", jt.busy_cells.is_empty())
	# --- the free margin: 2 tiles all around every town, nothing spawns there
	var margin_ok := true
	for id in range(1, 31):
		var ms: Dictionary = D.stage_by_id(id)
		var a: Array = ms["area"]
		var c: Array = ms["core"]
		if a[0] != c[0] - 2 or a[1] != c[1] - 2 or a[2] != c[2] + 4 or a[3] != c[3] + 4 or a[0] < 0 or a[1] < 0 or a[0] + a[2] > D.COLS or a[1] + a[3] > D.ROWS:
			margin_ok = false
		var inner := Rect2i(c[0], c[1], c[2], c[3])
		for h in ms["houses"]:
			if not inner.has_point(Vector2i(h[0], h[1])):
				margin_ok = false
		for g in ms["garages"]:
			if not inner.has_point(Vector2i(g[1], g[2])):
				margin_ok = false
		for r in ms["rocks"]:
			if not inner.has_point(Vector2i(r[0], r[1])):
				margin_ok = false
	check("every stage has a free 2-tile margin inside the world", margin_ok)
	print("fails: ", fails)
	quit(1 if fails > 0 else 0)


## A plain empty map to build test roads on.
func _empty_stage() -> Dictionary:
	var e: Dictionary = D.stage_by_id(1).duplicate(true)
	for k in ["houses", "garages", "rocks", "water", "roads", "oneways", "bridges"]:
		e[k] = []
	e["area"] = [0, 0, D.COLS, D.ROWS]
	e["core"] = [2, 2, D.TOWN_COLS, D.TOWN_ROWS]
	e["venue"] = 0
	return e
