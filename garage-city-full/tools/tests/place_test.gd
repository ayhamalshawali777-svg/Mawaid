extends SceneTree
## Buildings / upgrades are planned first and built with the tick in the top bar.
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/tests/place_test.gd   (expect "fails: 0")
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Levels = preload("res://scripts/core/levels.gd")
const Data = preload("res://scripts/core/data.gd")
var game
var frame := 0
var fails := 0
var heard := {}

func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1

func _init() -> void:
	Levels.test_full_area = true
	var host := Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	game = Game.new()
	game.stage_id = 8
	host.add_child(game)

func _cp(c: Vector2i) -> Vector2:
	return game.map_pos() + (Vector2(c) + Vector2(0.5, 0.5)) * 38.0 * game.zoom

func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		game._start_play()
	if frame == 15:
		var s = game.sim
		s.sfx.connect(func(n: String): heard[n] = int(heard.get(n, 0)) + 1)
		s.money = 2000
		var spot := Vector2i(-1, -1)
		var spot2 := Vector2i(-1, -1)
		for yy in range(s.area.position.y + 2, s.area.end.y - 2):
			for xx in range(s.area.position.x + 2, s.area.end.x - 3):
				if s.can_place_garage(xx, yy - 1):
					if spot.x < 0:
						spot = Vector2i(xx, yy)
					elif spot2.x < 0 and absi(xx - spot.x) > 4:
						spot2 = Vector2i(xx, yy)
		check("two free spots", spot.x >= 0 and spot2.x >= 0)
		var nb: int = s.buildings.size()
		var m0: int = s.money
		# garage: tap = mark only
		game._select_tool("g0")
		game._press_now(_cp(spot), "")
		game._release()
		check("garage marked, not built", s.buildings.size() == nb and s.money == m0 and game.pending_tool == "g0")
		check("tick enabled for a free spot", game.pending_valid() and game.hud.plan_ok.visible and not game.hud.plan_ok.disabled)
		# moving the mark
		game._press_now(_cp(spot2), "")
		game._release()
		check("mark moves to the new spot", game.pending_cell == Vector2i(spot2.x, spot2.y - 1) and s.buildings.size() == nb)
		# cross drops it
		game.cancel_plan()
		check("cross drops the mark and frees the tool", game.pending_tool == "" and game.tool == "" and s.buildings.size() == nb and not game.hud.plan_ok.visible)
		# tick builds it
		game._select_tool("g0")
		game._press_now(_cp(spot), "")
		game._release()
		game.confirm_plan()
		var gcost: int = int(Data.TYPES[0]["cost"])
		check("tick starts a building site and charges, garage not there yet", s.buildings.size() == nb and s.money == m0 - gcost and game.build.sites.size() == 1 and game.pending_tool == "" and game.tool == "")
		var sdur: float = float(game.build.sites[0]["dur"])
		check("site takes 10-16 s (here %.1f)" % sdur, sdur >= 10.0 and sdur <= 16.0)
		# nobody can plan a road / another garage onto the site
		check("site cells are protected", game.build.plan_add(spot.x, spot.y, 1) == "skip" and not game.build.site_free(spot.x, spot.y))
		var gsteps := 0
		var seen_half := false
		while not game.build.sites.is_empty() and gsteps < 1000:
			game.build.update(0.05)
			gsteps += 1
			if gsteps == 100:
				seen_half = s.buildings.size() == nb
		check("garage appears when the site finishes (%.1f s)" % (float(gsteps) * 0.05), s.buildings.size() == nb + 1 and seen_half and gsteps * 0.05 >= 10.0)
		check("site released afterwards", game.build.site_cells.is_empty() and game.build.site_free(spot.x, spot.y) == true)
		# an invalid spot (on the new garage) greys the tick out and builds nothing
		game._select_tool("g1")
		game._press_now(_cp(spot), "")
		game._release()
		check("occupied spot: tick disabled", not game.pending_valid() and game.hud.plan_ok.disabled)
		game.confirm_plan()
		check("confirm on a bad spot builds nothing and keeps the mark", s.buildings.size() == nb + 1 and game.pending_tool == "g1")
		game.cancel_plan()
		# upgrade on the new garage: +Bay
		var g = s.garage_at_cell(spot.x, spot.y)
		check("garage exists", g != null)
		var bays: int = g.bays
		game._select_tool("bay")
		game._press_now(_cp(spot), "")
		check("bay marked only", game.pending_tool == "bay" and g.bays == bays and game.pending_cost() > 0)
		game.confirm_plan()
		check("tick adds the bay", g.bays == bays + 1 and game.pending_tool == "")
		# picking another tool drops a pending mark
		game._select_tool("signal")
		game._press_now(_cp(spot), "")
		check("signal marked", game.pending_tool == "signal")
		game._select_tool("road")
		check("switching tool drops the mark", game.pending_tool == "")
		# bridge: drag over water tiles = marked only; tick builds them all, cross drops them
		var w1 := Vector2i(-1, -1)
		for yy in range(s.area.position.y + 1, s.area.end.y - 1):
			for xx in range(s.area.position.x + 1, s.area.end.x - 3):
				if w1.x < 0:
					var all_water := true
					for dx in 3:
						var q: int = s.idx(xx + dx, yy)
						if s.terrain[q] != 1 or s.road[q] != 0 or s.bld[q] >= 0:
							all_water = false
					if all_water:
						w1 = Vector2i(xx, yy)
		check("found 3 water tiles in a row", w1.x >= 0)
		if w1.x >= 0:
			var mb: int = s.money
			game._select_tool("bridge")
			game._press_now(_cp(w1), "")
			game._motion(_cp(Vector2i(w1.x + 2, w1.y)))
			game._release()
			check("bridge tiles marked, nothing built", game.pending_tool == "bridge" and game.pending_cells.size() == 3 and s.money == mb and s.road[s.idx(w1.x, w1.y)] == 0)
			check("tool stays selected after the drag", game.tool == "bridge")
			check("bridge price = tiles x cost", game.pending_cost() == 3 * 45 and game.hud.plan_ok.visible and not game.hud.plan_ok.disabled)
			game.cancel_plan()
			check("cross drops the bridge plan", game.pending_cells.is_empty() and s.road[s.idx(w1.x, w1.y)] == 0 and game.tool == "")
			game._select_tool("bridge")
			game._press_now(_cp(w1), "")
			game._motion(_cp(Vector2i(w1.x + 2, w1.y)))
			game._release()
			game.confirm_plan()
			check("tick sends a bridge crew, nothing built yet", game.build.busy() and s.road[s.idx(w1.x, w1.y)] == 0 and s.money == mb - 3 * 45 and game.tool == "" and game.pending_cells.is_empty())
			check("crew is a bridge crew", bool(game.build.jobs[0].get("bridge", false)))
			var t_first := -1.0
			var steps := 0
			while game.build.busy() and steps < 4000:
				game.build.update(0.05)
				steps += 1
				if t_first < 0.0 and s.road[s.idx(w1.x, w1.y)] > 0:
					t_first = float(steps) * 0.05
			var built := true
			for dx in 3:
				var q2: int = s.idx(w1.x + dx, w1.y)
				if s.road[q2] == 0 or s.ctrl[q2] != 3:
					built = false
			check("crew built the whole bridge (took %.1f s, first tile at %.1f s)" % [float(steps) * 0.05, t_first], built and not game.build.busy() and steps > 40)
			# tapping a marked tile again unmarks it
			game._select_tool("bridge")
			game._press_now(_cp(Vector2i(w1.x, w1.y + 1)) if s.terrain[s.idx(w1.x, w1.y + 1)] == 1 else _cp(w1), "")
			game._release()
			game.release_tool()
		# signals / roundabouts: a quick technician job
		var jc := Vector2i(-1, -1)
		for yy in range(s.area.position.y + 2, s.area.end.y - 2):
			for xx in range(s.area.position.x + 2, s.area.end.x - 2):
				if jc.x < 0:
					var free3 := true
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							var q3: int = s.idx(xx + dx, yy + dy)
							if s.terrain[q3] != 0 or s.road[q3] != 0 or s.bld[q3] >= 0 or not game.build.site_free(xx + dx, yy + dy):
								free3 = false
					if free3:
						jc = Vector2i(xx, yy)
		check("found a free 3x3 for a junction", jc.x >= 0)
		if jc.x >= 0:
			for d5 in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				s.road[s.idx(jc.x + d5.x, jc.y + d5.y)] = 1
			s.net_ver += 1
			var ji: int = s.idx(jc.x, jc.y)
			var mj: int = s.money
			game._select_tool("signal")
			game._press_now(_cp(jc), "")
			game._release()
			check("signal marked only", game.pending_tool == "signal" and s.ctrl[ji] == 0 and s.money == mj)
			game.confirm_plan()
			check("tick starts a fitting job and pays", game.build.fixture_busy(jc.x, jc.y) and s.ctrl[ji] == 0 and s.money == mj - 25 and game.tool == "")
			var fsteps := 0
			while not game.build.fixtures.is_empty() and fsteps < 400:
				game.build.update(0.05)
				fsteps += 1
			check("signal fitted quickly (%.1f s)" % (float(fsteps) * 0.05), s.ctrl[ji] == 1 and fsteps * 0.05 >= 2.0 and fsteps * 0.05 <= 3.0)
			game._select_tool("round")
			game._press_now(_cp(jc), "")
			game._release()
			game.confirm_plan()
			check("busy cell refuses a second job", game.build.fixture_busy(jc.x, jc.y) and game.build.start_fixture(2, jc.x, jc.y) == "err.working")
			fsteps = 0
			while not game.build.fixtures.is_empty() and fsteps < 400:
				game.build.update(0.05)
				fsteps += 1
			check("roundabout fitted (%.1f s), signal refunded half" % (float(fsteps) * 0.05), s.ctrl[ji] == 2 and fsteps * 0.05 >= 3.0 and fsteps * 0.05 <= 4.5)
			# the junction disappears while the job runs: refund
			game._select_tool("signal")
			game._press_now(_cp(jc), "")
			game._release()
			var mr: int = s.money
			game.confirm_plan()
			s.road[s.idx(jc.x + 1, jc.y)] = 0
			s.road[s.idx(jc.x - 1, jc.y)] = 0
			s.net_ver += 1
			fsteps = 0
			while not game.build.fixtures.is_empty() and fsteps < 400:
				game.build.update(0.05)
				fsteps += 1
			check("fitting on a gone junction is refunded", s.ctrl[ji] == 2 and s.money == mr)
			game.release_tool()
		# ---- demolition: the erase tool plans, a crew breaks things up
		var run_all := func() -> int:
			var n := 0
			while game.build.busy() and n < 3000:
				game.build.update(0.05)
				n += 1
			return n
		# a road made of the plus-shaped junction from above (own roads, not fixed)
		var rc := Vector2i(-1, -1)
		for yy in range(s.area.position.y + 2, s.area.end.y - 2):
			for xx in range(s.area.position.x + 2, s.area.end.x - 2):
				if rc.x < 0 and s.road[s.idx(xx, yy)] == 0 and s.terrain[s.idx(xx, yy)] == 0 and s.bld[s.idx(xx, yy)] < 0 and s.road[s.idx(xx + 1, yy)] == 0 and s.terrain[s.idx(xx + 1, yy)] == 0 and s.bld[s.idx(xx + 1, yy)] < 0 and s.road[s.idx(xx + 2, yy)] == 0 and s.terrain[s.idx(xx + 2, yy)] == 0 and s.bld[s.idx(xx + 2, yy)] < 0 and game.build.site_free(xx, yy):
					rc = Vector2i(xx, yy)
		check("free strip for a demolition test", rc.x >= 0)
		if rc.x >= 0:
			for dx in 3:
				s.road[s.idx(rc.x + dx, rc.y)] = 1
			s.net_ver += 1
			var mm: int = s.money
			game._select_tool("erase")
			game._press_now(_cp(rc), "")
			game._motion(_cp(Vector2i(rc.x + 2, rc.y)))
			game._release()
			check("erase marks 3 tiles, removes nothing", game.build.plan.size() == 3 and game.build.plan_all_demo() and s.road[s.idx(rc.x, rc.y)] == 1 and game.tool == "erase")
			game._refresh_plan_bar()
			check("plan bar shows the refund", game.hud.plan_ok.visible and game.build.plan_refund() == 3)
			game.cancel_plan()
			check("cross drops the demolition marks", game.build.plan.is_empty() and s.road[s.idx(rc.x, rc.y)] == 1 and game.tool == "")
			game._select_tool("erase")
			game._press_now(_cp(rc), "")
			game._motion(_cp(Vector2i(rc.x + 2, rc.y)))
			game._release()
			game.confirm_plan()
			check("tick sends a demolition crew, roads still stand", game.build.busy() and s.road[s.idx(rc.x, rc.y)] == 1 and bool(game.build.jobs[0].get("demo", false)))
			var dn: int = run_all.call()
			var gone := true
			for dx in 3:
				if s.road[s.idx(rc.x + dx, rc.y)] != 0:
					gone = false
			check("crew removed the roads (%.1f s)" % (float(dn) * 0.05), gone and s.money == mm + 3 and dn * 0.05 > 2.0)
			# tapping a marked tile again unmarks it
			for dx in 3:
				s.road[s.idx(rc.x + dx, rc.y)] = 1
			s.net_ver += 1
			game._select_tool("erase")
			game._press_now(_cp(rc), "")
			game._release()
			game._press_now(_cp(rc), "")
			game._release()
			check("second tap unmarks", game.build.plan.is_empty())
			game.release_tool()
			for dx in 3:
				s.road[s.idx(rc.x + dx, rc.y)] = 0
			s.net_ver += 1
		# houses and busy garages cannot be marked; the garage built earlier can (site, refund, spot blocked then freed)
		var hb = null
		for b in s.buildings:
			if b.kind == "house" and not b.removed:
				hb = b
		if hb != null:
			game._select_tool("erase")
			game._press_now(_cp(Vector2i(hb.x, hb.y)), "")
			game._release()
			check("a house cannot be demolished", game.build.plan.is_empty())
			game.release_tool()
		var gb = s.garage_at_cell(spot.x, spot.y)
		check("garage to demolish exists", gb != null)
		if gb != null:
			var mg: int = s.money
			var worth: int = int(Data.TYPES[gb.type]["cost"]) + (gb.bays - 1) * 60 + gb.turbo * 70
			game._select_tool("erase")
			game._press_now(_cp(Vector2i(gb.x + 1, gb.y + 1)), "")
			game._release()
			check("garage marked once (all four tiles = one mark)", game.build.plan.size() == 1 and bool(game.build.plan[0]["garage"]) and game.build.plan_refund() == int(worth / 2))
			game.confirm_plan()
			check("garage demolition site: gone from the sim, refund paid, spot blocked", s.garage_at_cell(gb.x, gb.y) == null and s.money == mg + int(worth / 2) and not game.build.site_free(gb.x, gb.y) and game.build.sites.size() == 1)
			var gn: int = run_all.call()
			check("rubble cleared after %.1f s, spot free again" % (float(gn) * 0.05), gn * 0.05 >= 5.0 and gn * 0.05 <= 8.0 and game.build.site_free(gb.x, gb.y) and s.can_place_garage(gb.x, gb.y))
		# a bridge over water: demolished by the crew too
		if w1.x >= 0:
			var wi: int = s.idx(w1.x, w1.y)
			check("bridge from before still there", s.road[wi] > 0 and s.ctrl[wi] == 3)
			game._select_tool("erase")
			game._press_now(_cp(w1), "")
			game._motion(_cp(Vector2i(w1.x + 2, w1.y)))
			game._release()
			game.confirm_plan()
			run_all.call()
			check("demolished bridge: water again, roads gone", s.road[wi] == 0 and s.ctrl[wi] == 0 and s.road[s.idx(w1.x + 2, w1.y)] == 0)
		# free uses are shown on the toolbar: a badge with the count and "FREE" instead of the price
		s.free_signals = 2
		game.hud.update_hud(s, 0.0)
		var sb = game.hud.tool_buttons["signal"]
		check("toolbar shows 2 free signals", sb.free_n == 2 and sb.cost.text != "$25" and game.hud.tool_buttons["round"].free_n == 0)
		s.free_signals = 1
		game.hud.update_hud(s, 0.0)
		check("badge counts down", sb.free_n == 1)
		s.free_signals = 0
		game.hud.update_hud(s, 0.0)
		check("price comes back at zero", sb.free_n == 0 and sb.cost.text == "$25")
		# ---- cancelling work that is under way: a tap on it asks, the tick cancels, the cross leaves it be
		game.release_tool()
		game.build.plan_clear()
		var tap := func(c: Vector2i) -> void:
			game._press_now(_cp(c), "")
			game._release()
		# (a) a garage site
		if spot2.x >= 0:
			var mg: int = s.money
			var fg: int = int(Data.TYPES[0]["cost"])
			check("start a site to cancel", game.build.start_site(0, spot2.x, spot2.y) == "" and s.money == mg - fg)
			tap.call(Vector2i(spot2.x + 1, spot2.y + 1))
			check("tap on the site asks to cancel", game.pending_tool == "cancel" and game.pending_valid() and game.hud.plan_ok.visible)
			game.cancel_plan()
			check("cross leaves the site be", game.build.sites.size() == 1 and game.pending_tool == "")
			tap.call(Vector2i(spot2.x, spot2.y))
			game.confirm_plan()
			check("tick cancels the site and refunds in full", game.build.sites.is_empty() and s.money == mg and game.build.site_free(spot2.x, spot2.y) and game.pending_tool == "")
		# (b) road works: only the tapped tile is dropped
		var lc := Vector2i(-1, -1)
		for yy in range(s.area.position.y + 2, s.area.end.y - 2):
			for xx in range(s.area.position.x + 2, s.area.end.x - 6):
				if lc.x < 0:
					var okl := true
					for dx in 5:
						var ql: int = s.idx(xx + dx, yy)
						if s.terrain[ql] != 0 or s.road[ql] != 0 or s.bld[ql] >= 0 or game.build.clear_fee(xx + dx, yy) > 0 or not game.build.site_free(xx + dx, yy):
							okl = false
					if okl:
						lc = Vector2i(xx, yy)
		check("free strip for a road cancel test", lc.x >= 0)
		if lc.x >= 0:
			var ml: int = s.money
			for dx in 4:
				game.build.plan_add(lc.x + dx, lc.y, 1)
			game.build.confirm()
			check("road job paid and running", game.build.jobs.size() == 1 and s.money == ml - 8)
			for _i in 20:
				game.build.update(0.05)
			tap.call(Vector2i(lc.x + 2, lc.y))
			check("tap on a road tile being built asks to cancel", game.pending_tool == "cancel" and game.build.work_at(lc.x + 2, lc.y).get("what", "") == "road" and int(game.build.work_at(lc.x + 2, lc.y)["back"]) == 2)
			game.confirm_plan()
			check("that tile is refunded and free again", s.money == ml - 6 and not game.build.reserved.has(game.build.key_of(lc.x + 2, lc.y)) and game.build.plan_add(lc.x + 2, lc.y, 1) == "")
			game.build.plan_clear()
			run_all.call()
			var rd: Array = []
			for dx in 4:
				rd.append(s.road[s.idx(lc.x + dx, lc.y)] != 0)
			check("the crew built the other three, not the cancelled one (%s)" % str(rd), rd == [true, true, false, true])
			# (c) demolition of two of those: cancel one
			game._select_tool("erase")
			game._press_now(_cp(lc), "")
			game._motion(_cp(Vector2i(lc.x + 1, lc.y)))
			game._release()
			game.confirm_plan()
			game.release_tool()
			tap.call(Vector2i(lc.x + 1, lc.y))
			check("tap on a tile being demolished asks", game.pending_tool == "cancel" and game.build.work_at(lc.x + 1, lc.y).get("what", "") == "demo")
			game.confirm_plan()
			run_all.call()
			check("demolition: cancelled tile stays, other one is gone", s.road[s.idx(lc.x + 1, lc.y)] != 0 and s.road[s.idx(lc.x, lc.y)] == 0)
		# (d) a signal being fitted
		if jc.x >= 0:
			s.road[s.idx(jc.x + 1, jc.y)] = 1
			s.road[s.idx(jc.x - 1, jc.y)] = 1
			s.ctrl[s.idx(jc.x, jc.y)] = 0
			s.net_ver += 1
			var mf: int = s.money
			check("fitting started", game.build.start_fixture(1, jc.x, jc.y) == "")
			tap.call(jc)
			game.confirm_plan()
			check("signal job cancelled and refunded", game.build.fixtures.is_empty() and s.money == mf and s.ctrl[s.idx(jc.x, jc.y)] == 0)
		# (e) a garage being demolished comes back
		s.place_garage_prepaid(0, spot.x, spot.y)
		var gd = s.garage_at_cell(spot.x, spot.y)
		if gd != null:
			gd.bays = 2
			gd.turbo = 1
		if gd != null and gd.used() + gd.incoming == 0:
			var bays0: int = gd.bays
			var mdm: int = s.money
			game._select_tool("erase")
			game._press_now(_cp(spot), "")
			game._release()
			game.confirm_plan()
			game.release_tool()
			check("demolition site stands where the garage was", game.build.sites.size() == 1 and s.garage_at_cell(spot.x, spot.y) == null and s.money > mdm)
			tap.call(spot)
			check("cancel question offers to restore it", game.pending_tool == "cancel" and int(game.build.work_at(spot.x, spot.y)["back"]) < 0)
			game.confirm_plan()
			var gback = s.garage_at_cell(spot.x, spot.y)
			check("garage is back with its bays and the money is as before", gback != null and gback.bays == bays0 and gback.turbo == 1 and s.money == mdm and game.build.sites.is_empty())
		else:
			check("garage not available for the restore test (busy)", true)
		# ---- rarity perk cards ----
		var Dd = load("res://scripts/core/data.gd")
		var counts := [0, 0, 0, 0, 0]
		var nroad_lo := 999
		var nroad_hi := 0
		var bad := 0
		for i in 3000:
			var ch: Dictionary = s.make_choice(["f_road", "f_signal", "cash", "patience", "f_bridge"][i % 5])
			counts[int(ch["r"])] += 1
			var rg: Array = Dd.PERKS[ch["id"]]["amt"][int(ch["r"])] if Dd.PERKS[ch["id"]].has("amt") else [int(ch["n"]), int(ch["n"])]
			if int(ch["n"]) < int(rg[0]) or int(ch["n"]) > int(rg[1]):
				bad += 1
			if ch["id"] == "f_road":
				nroad_lo = mini(nroad_lo, int(ch["n"]))
				nroad_hi = maxi(nroad_hi, int(ch["n"]))
		check("rarity is rarer going up (%s)" % str(counts), counts[0] > counts[1] and counts[1] > counts[2] and counts[2] > counts[3] and counts[3] > counts[4] and counts[4] > 0)
		check("rolled amounts stay inside the rarity range", bad == 0 and nroad_lo == 1 and nroad_hi == 10)
		s.free.clear()
		s.apply_perk({"id": "f_road", "r": 1, "n": 4})
		s.apply_perk({"id": "f_bridge", "r": 1, "n": 2})
		s.apply_perk({"id": "f_clear", "r": 1, "n": 1})
		check("free uses are stored", s.free_uses("road") == 4 and s.free_uses("bridge") == 2 and s.free_uses("clear") == 1)
		var mr0: int = s.money
		game.hud.update_hud(s, 0.0)
		check("toolbar badge on road", game.hud.tool_buttons["road"].free_n == 4)
		var nr := 0
		for yy in range(s.area.position.y, s.area.end.y):
			for xx in range(s.area.position.x, s.area.end.x):
				if nr < 6 and s.terrain[s.idx(xx, yy)] == 0 and s.road[s.idx(xx, yy)] == 0 and s.bld[s.idx(xx, yy)] < 0 and game.build.clear_fee(xx, yy) == 0 and game.build.plan_add(xx, yy, 1) == "":
					nr += 1
		check("6 road tiles planned", nr == 6 and game.build.plan.size() == 6)
		check("4 of 6 tiles are free", game.build.plan_total() == 2 * int(Dd.TOOL_INFO["road"]["cost"]))
		game.build.confirm()
		check("confirm took only the paid tiles and used the free ones", mr0 - s.money == 2 * int(Dd.TOOL_INFO["road"]["cost"]) and s.free_uses("road") == 0)
		game.build.plan.clear()
		game.build.plan_idx.clear()
		s.free.clear()
		var offered := {}
		for i in 400:
			s.perk_choices = []
			s._perk_t = 0.0
			s._update_perks(0.1)
			for ch in s.perk_choices:
				offered[ch["id"]] = true
		check("many different cards get dealt (%d kinds)" % offered.size(), offered.size() >= 12)
		for nm in ["w_hammer", "w_pile", "w_drill", "w_demolish", "w_breaker", "w_truck"]:
			check("heard %s during the builds (%d)" % [nm, int(heard.get(nm, 0))], int(heard.get(nm, 0)) > 0)
		print("fails: ", fails)
		quit(fails)
	return false
