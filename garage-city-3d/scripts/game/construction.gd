extends RefCounted
## Road planning + construction crews.
## The player first *plans* road tiles (blueprint), then confirms. A bulldozer, an asphalt truck and a roller
## then drive in one behind the other and build the planned tiles within a few seconds. Roads become usable
## (they are written into the sim) when the roller has passed over them.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const CArt = preload("res://scripts/game/construction_art.gd")
const COLS := D.COLS
const ROWS := D.ROWS
const CELL := D.CELL
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL
const GAP := 50.0              # px between the vehicles of a crew
const TreeLayer = preload("res://scripts/game/tree_layer.gd")
const S = preload("res://scripts/game/sprites.gd")
const Pics = preload("res://scripts/game/pics.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const BridgeArt = preload("res://scripts/game/bridge_art.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Show = preload("res://scripts/game/fit_show.gd")
const TREE_FEE := 5            # $ to fell and remove one tree / bush
const ROCK_FEE := 10           # $ to break up and haul away one rock
const TREE_TIME := 1.2         # seconds the excavator needs for a tree
const ROCK_TIME := 2.2         # a rock takes a little longer (hydraulic breaker)
const DIG_SPEED := 105.0       # px/s of the excavation machine between jobs
const VT := 120.0              # px/s while a crew only drives through (to the site and back out)
const BLOCK_MARGIN := 80.0     # px: the road crew stops this far before a tree / rock that is not cleared yet
const MACHINE_GAP := 78.0      # px: the road crew keeps this far behind the excavation machine
const VW := 60.0               # px/s while it works along the road (dozer, paver, roller creep along)

var sim
var plan: Array = []           # [{x, y, k, cost}] in the order they were drawn
var plan_idx: Dictionary = {}  # cell key -> index in plan
var _total := 0
var _total_key := ""
var plan_ver := 0              # bumps whenever the plan changes (the UI listens)
var jobs: Array = []
var reserved: Dictionary = {}  # cell key -> true while a crew is working on it
var cleared: Dictionary = {}   # cells the bulldozer already cleared (trees disappear)
var clear_ver := 0
var parts: Array = []
var sites: Array = []          # garages under construction: {type, x, y, t, dur, fx}
var site_cells: Dictionary = {} # cell key -> true while builders occupy it
var fixtures: Array = []       # signals, roundabouts, cameras, stations and trams being fitted: {x, y, c, t, dur, cost, free, fx}
const FIT := {"signal": 1, "round": 2, "radar": 4, "stop": 5, "tram": 6}      # tool -> kind (c) of a fixture
const FIT_TOOL := {1: "signal", 2: "round", 4: "radar", 5: "stop", 6: "tram", 14: "radar_off", 15: "stop_off", 16: "tram_off"}
const FIT_OFF := {"radar": 14, "stop": 15}      # taking them down again (16 = taking a tram away)
var leaving: Array = []        # crews of finished jobs on their way home
var p_rail: Dictionary = {}    # cells with a tram track that is planned or under construction (sim.rail_problem asks)
var p_road: Dictionary = {}    # the same for roads
var _job_rail: Dictionary = {} # the part of them the crews are working on
var _job_road: Dictionary = {}
var fixture_cells: Dictionary = {}
var closing: Array = []        # garages that are to be demolished as soon as their last car has left: {x, y, gtype, refund}
var rng := RandomNumberGenerator.new()
var t := 0.0


func setup(s) -> void:
	sim = s
	sim.claims = [plan_idx, reserved, site_cells, fixture_cells]
	rng.seed = 99 + int(s.st.get("id", 0))


func key_of(x: int, y: int) -> int:
	return y * COLS + x


# ------------------------------------------------------------------ planning
func plan_total() -> int:
	var key := "%d/%d" % [plan_ver, sim.free.hash()]
	if key != _total_key:                       # asked for every frame, worked out only when something changed
		_total_key = key
		_total = -int(plan_priced()["money"])
		for e in plan:
			_total += int(e["cost"])
	return _total


## The plan as it is now / back to an earlier state (undo, and strokes that are drawn back).
func plan_copy() -> Array:
	return plan.duplicate(true)


func plan_set(entries: Array) -> void:
	plan = entries.duplicate(true)
	_reindex()
	plan_ver += 1


## Applies the player's free uses (perk cards, kits) and the skill-tree discounts to the plan in drawing order.
## Returns {money: what is saved, fee_total: the clearing fees that remain, used: {tool: count}, entries: copies of the plan
## entries with their cost reduced accordingly}. A discount is spread over the tiles so the whole plan adds up (no rounding loss).
func plan_priced() -> Dictionary:
	var left := {"road": sim.free_uses("road"), "avenue": sim.free_uses("avenue"), "bridge": sim.free_uses("bridge"), "clear": sim.free_uses("clear")}
	var used := {"road": 0, "avenue": 0, "bridge": 0, "clear": 0}
	var carry := {"road": 0.0, "bridge": 0.0, "clear": 0.0}
	var saved := 0
	var fee_total := 0
	var entries: Array = []
	for e in plan:
		var c: Dictionary = e.duplicate(true)
		if not bool(c.get("demo", false)):
			var fee: int = int(c.get("fee", 0))
			var bridge: bool = bool(c.get("bridge", false))
			var base: int = int(c["cost"]) - fee
			if bool(c.get("rail", false)):                # tracks have one price; only the clearing can be cheaper
				if fee > 0 and int(left["clear"]) > 0:
					left["clear"] = int(left["clear"]) - 1
					used["clear"] = int(used["clear"]) + 1
					fee = 0
				fee = _scaled(fee, float(sim.price_k["clear"]), carry, "clear")
				saved += int(e["cost"]) - (base + fee)
				c["cost"] = base + fee
				c["fee"] = fee
				fee_total += fee
				entries.append(c)
				continue
			var key := "bridge" if bridge else ("road" if int(c["k"]) == 1 else "avenue")
			if fee > 0 and int(left["clear"]) > 0:
				left["clear"] = int(left["clear"]) - 1
				used["clear"] = int(used["clear"]) + 1
				fee = 0
			if base > 0 and int(left[key]) > 0:
				left[key] = int(left[key]) - 1
				used[key] = int(used[key]) + 1
				base = 0
			base = _scaled(base, float(sim.price_k["bridge" if bridge else "road"]), carry, "bridge" if bridge else "road")
			fee = _scaled(fee, float(sim.price_k["clear"]), carry, "clear")
			saved += int(e["cost"]) - (base + fee)
			c["cost"] = base + fee
			c["fee"] = fee
			fee_total += fee
		entries.append(c)
	return {"money": saved, "fee_total": fee_total, "used": used, "entries": entries}


func _scaled(v: int, k: float, carry: Dictionary, name: String) -> int:
	if v <= 0 or k >= 0.9999:
		return v
	carry[name] = float(carry[name]) + float(v) * k
	var r: int = int(floor(float(carry[name]) + 0.5))
	carry[name] = float(carry[name]) - float(r)
	return maxi(0, r)


func plan_has(x: int, y: int) -> bool:
	return plan_idx.has(key_of(x, y))


func is_cleared(x: int, y: int) -> bool:
	return cleared.has(key_of(x, y))


## Cleared cells among the cell numbers a..b-1 (the static map asks for them row by row).
func cleared_row(a: int, b: int) -> Array:
	var out: Array = []
	for k in range(a, b):
		if cleared.has(k):
			out.append(k)
	return out


## What stands in the way of a road on this cell: "rock", "tree" or "".
func obstacle(x: int, y: int) -> String:
	if not sim.inb(x, y):
		return ""
	if sim.terrain[y * COLS + x] == 2:
		return "rock"
	if not TreeLayer.spot(sim, str(sim.st.get("theme", "meadow")), self, x, y).is_empty():
		return "tree"
	return ""


func clear_fee(x: int, y: int) -> int:
	match obstacle(x, y):
		"rock":
			return ROCK_FEE
		"tree":
			return TREE_FEE
	return 0


## Total clearing fees inside the current plan (shown in the plan bar).
func plan_fees() -> int:
	return int(plan_priced()["fee_total"])


## Adds one tile to the plan (it may cost more than the player has: only building it needs the money). Returns "" on success, "skip" for a silent no-op, else an error key.
func plan_add(x: int, y: int, k: int) -> String:
	if not sim.inb(x, y):
		return "skip"
	var key := key_of(x, y)
	if reserved.has(key) or site_cells.has(key):
		return "skip"
	if plan_idx.has(key) and bool(plan[plan_idx[key]].get("rail", false)):
		return "err.plan_first"
	if fixture_cells.has(key) and sim.road[key] == 0:
		return "err.working"
	var r: Array = sim.plan_cell(x, y, k, self)
	var fee := 0
	if str(r[0]) == "":
		fee = clear_fee(x, y)
		r[1] = int(r[1]) + fee
	if plan_idx.has(key):
		var e: Dictionary = plan[plan_idx[key]]
		if k <= int(e["k"]):
			return "skip"
		if str(r[0]) != "":
			return str(r[0])
		e["k"] = k
		e["cost"] = int(r[1])
		e["fee"] = fee
		plan_ver += 1
		return ""
	if str(r[0]) != "":
		return str(r[0])
	plan.append({"x": x, "y": y, "k": k, "cost": int(r[1]), "fee": fee})
	plan_idx[key] = plan.size() - 1
	p_road[key] = true
	plan_ver += 1
	return ""


## Why no tram track can be planned here ("" = it can, "skip" = there is or will be one).
func rail_problem(x: int, y: int) -> String:
	if not sim.inb(x, y):
		return "skip"
	var key := key_of(x, y)
	if p_rail.has(key):
		return "skip"
	if plan_idx.has(key):
		return "err.plan_first"               # a road that is only planned: it has to be built before the track crosses it
	if reserved.has(key) or fixture_cells.has(key):
		return "err.working"
	for yy in range(y - 1, y + 2):
		for xx in range(x - 1, x + 2):
			if xx >= 0 and xx < COLS and site_cells.has(key_of(xx, yy)):
				return "err.rail_near"
	return sim.rail_problem(x, y, self)


## Adds a piece of tram track to the plan. Same return values as plan_add.
func plan_add_rail(x: int, y: int) -> String:
	var err := rail_problem(x, y)
	if err != "":
		return err
	var fee := clear_fee(x, y)
	var key := key_of(x, y)
	plan.append({"x": x, "y": y, "k": 0, "cost": int(D.TOOL_INFO["rail"]["cost"]) + fee, "fee": fee, "rail": true})
	plan_idx[key] = plan.size() - 1
	p_rail[key] = true
	plan_ver += 1
	return ""


func plan_is_rail(x: int, y: int) -> bool:
	var key := key_of(x, y)
	return plan_idx.has(key) and bool(plan[plan_idx[key]].get("rail", false))


## Adds a bridge tile to the plan (the bridge crew builds it). Same return values as plan_add.
func plan_add_bridge(x: int, y: int) -> String:
	if not sim.inb(x, y):
		return "skip"
	var key := key_of(x, y)
	if reserved.has(key) or site_cells.has(key) or fixture_cells.has(key):
		return "skip"
	var pr: String = sim.bridge_problem(x, y)
	if pr != "":
		return pr
	var cost: int = int(D.TOOL_INFO["bridge"]["cost"])
	if plan_idx.has(key):
		var e: Dictionary = plan[plan_idx[key]]
		if bool(e.get("bridge", false)):
			return "skip"
		if bool(e.get("rail", false)):
			return "err.plan_first"
		e["bridge"] = true
		e["cost"] = cost
		e["fee"] = 0
		plan_ver += 1
		return ""
	plan.append({"x": x, "y": y, "k": 1, "cost": cost, "fee": 0, "bridge": true})
	plan_idx[key] = plan.size() - 1
	p_road[key] = true
	plan_ver += 1
	return ""


## ------------------------------------------------------------------ garages are built on a site, slower than roads / bridges
## Is the 2x2 spot free of crews, planned roads and other building sites (the map itself is checked by the sim)?
func site_free(x: int, y: int) -> bool:
	for yy in range(y, y + 2):
		for xx in range(x, x + 2):
			var k := key_of(xx, yy)
			if site_cells.has(k) or reserved.has(k) or plan_idx.has(k) or fixture_cells.has(k):
				return false
	return not beside_planned_rail(x, y, 2, 2)


## Will there be a tram track right beside this spot?
func beside_planned_rail(x: int, y: int, w: int, h: int) -> bool:
	if p_rail.is_empty():
		return false
	for yy in range(y - 1, y + h + 1):
		for xx in range(maxi(0, x - 1), mini(COLS, x + w + 1)):
			if p_rail.has(key_of(xx, yy)):
				return true
	return false


func site_time(type: int) -> float:
	return clampf(10.0 + float(int(D.TYPES[type]["cost"]) - 100) * 0.1, 10.0, 16.0)


## What clearing the rocks on a garage spot costs (free clearing uses are counted). [number of rocks, dollars]
func site_rocks(x: int, y: int) -> Array:
	var n: int = sim.rocks_under(x, y).size()
	return [n, maxi(0, n - sim.free_uses("clear")) * sim.price("clear", ROCK_FEE)]


## Pays for a garage and starts its building site. Rocks on the spot are broken up first. Returns "" or an error key.
func start_site(type: int, x: int, y: int) -> String:
	if not sim.can_place_garage(x, y) or not site_free(x, y):
		return "err.space"
	var cost: int = sim.price("garage", int(D.TYPES[type]["cost"]))
	var gfree: bool = sim.free_uses("g%d" % type) > 0
	if gfree:
		cost = 0
	var rocks: Array = sim.rocks_under(x, y)
	var fee: int = int(site_rocks(x, y)[1])
	if sim.money < cost + fee:
		return "err.money"
	if gfree:
		sim.use_free("g%d" % type)
	for _r in rocks:
		sim.use_free("clear")
	sim.money -= cost + fee
	sites.append({"type": type, "x": x, "y": y, "t": 0.0, "dur": site_time(type), "fx": 0.0, "cost": cost, "free": gfree,
		"rocks": rocks, "fee_each": fee / maxi(1, rocks.size()), "dig": 0.0, "bays": 1, "turbo": 0, "extra": 0, "free_bay": 0, "free_turbo": 0})
	for yy in range(y, y + 2):
		for xx in range(x, x + 2):
			site_cells[key_of(xx, yy)] = true
	sim.sfx.emit("place")
	return ""


## The garage building site on this tile ({} when there is none; demolition sites do not count).
func site_at(x: int, y: int) -> Dictionary:
	for st in sites:
		if not bool(st.get("demo", false)) and x >= int(st["x"]) and x <= int(st["x"]) + 1 and y >= int(st["y"]) and y <= int(st["y"]) + 1:
			return st
	return {}


## Price of the next bay / turbo level for the garage or building site on this tile, or -1 when there is nothing to upgrade
## there or it is at its maximum.
func upgrade_cost(tool_id: String, x: int, y: int) -> int:
	var lvl := -1
	var g = sim.garage_at_cell(x, y)
	var is_bay: bool = tool_id == "bay"
	if g != null:
		lvl = g.bays - 1 if is_bay else g.turbo
	else:
		var st := site_at(x, y)
		if not st.is_empty():
			lvl = int(st["bays"]) - 1 if is_bay else int(st["turbo"])
	var steps: Array = D.BAY_COST if is_bay else D.TURBO_COST
	if lvl < 0 or lvl >= steps.size():
		return -1
	return 0 if sim.free_uses(tool_id) > 0 else sim.price(tool_id, int(steps[lvl]))


## Orders an extra bay / turbo level for a garage that is still being built: it is finished together with the garage.
func upgrade_site(tool_id: String, x: int, y: int) -> String:
	var st := site_at(x, y)
	if st.is_empty():
		return "err.tap_garage"
	var cost := upgrade_cost(tool_id, x, y)
	if cost < 0:
		return "err.max_bays" if tool_id == "bay" else "err.max_turbo"
	if sim.money < cost:
		return "err.money"
	if sim.use_free(tool_id):
		st["free_" + tool_id] = int(st["free_" + tool_id]) + 1
	sim.money -= cost
	st["extra"] = int(st["extra"]) + cost
	if tool_id == "bay":
		st["bays"] = int(st["bays"]) + 1
	else:
		st["turbo"] = int(st["turbo"]) + 1
	st["dur"] = float(st["dur"]) + 1.5                 # a little more work for the builders
	sim.sfx.emit("place")
	return ""


## Rocks on the spot come first: a breaker works on one after the other. True while it is still at it.
func _step_site_rocks(st: Dictionary, delta: float) -> bool:
	var rocks: Array = st.get("rocks", [])
	if rocks.is_empty():
		return false
	var before: float = float(st["dig"])
	st["dig"] = before + delta
	st["fx"] = float(st["fx"]) - delta
	var c := _centre(rocks[0])
	if before == 0.0 or (before < 1.1 and before + delta >= 1.1):
		sim.sfx.emit("w_rock")
	if float(st["fx"]) <= 0.0:
		st["fx"] = 0.09
		_puff(c, Color(0.62, 0.62, 0.66, 0.8), 3)
	if float(st["dig"]) >= ROCK_TIME:
		st["dig"] = 0.0
		sim.clear_rock(rocks[0].x, rocks[0].y)
		_puff(c, Color(0.55, 0.45, 0.32, 0.7), 8)
		rocks.pop_front()
		clear_ver += 1
	return true


func _step_sites(delta: float) -> void:
	var i := 0
	while i < sites.size():
		var st: Dictionary = sites[i]
		if _step_site_rocks(st, delta):
			i += 1
			continue
		st["t"] = float(st["t"]) + delta
		st["fx"] = float(st["fx"]) - delta
		var p: float = float(st["t"]) / float(st["dur"])
		st["sn"] = float(st.get("sn", 0.0)) - delta
		if float(st["sn"]) <= 0.0 and p < 1.0:                 # the sounds of the site
			if bool(st.get("demo", false)):
				sim.sfx.emit("w_demolish" if p < 0.65 else "w_truck")
				st["sn"] = rng.randf_range(1.2, 1.8)
			else:
				sim.sfx.emit("w_pile" if p < 0.22 else ("w_saw" if (p > 0.45 and p < 0.7 and rng.randf() < 0.4) else "w_hammer"))
				st["sn"] = rng.randf_range(0.8, 1.4)
		if p >= 1.0 and bool(st.get("demo", false)):
			sim.sfx.emit("w_demolish")                         # the last wall comes down
		var cx: float = (float(st["x"]) + 1.0) * CELL
		var cy: float = (float(st["y"]) + 1.0) * CELL
		if float(st["fx"]) <= 0.0 and p < 1.0:        # dust and sparks while the builders work
			st["fx"] = rng.randf_range(0.18, 0.4)
			var spark: bool = rng.randf() < 0.35
			parts.append({"pos": Vector2(cx + rng.randf_range(-30, 30), cy + rng.randf_range(-12, 30)), "vel": Vector2(rng.randf_range(-8, 8), rng.randf_range(-18, -6)),
				"age": 0.0, "life": rng.randf_range(0.5, 1.0), "r": rng.randf_range(2.0, 4.0),
				"col": Color(1.0, 0.8, 0.3, 0.8) if spark else Color(0.75, 0.68, 0.58, 0.5)})
		if p >= 1.0:
			for yy in range(int(st["y"]), int(st["y"]) + 2):
				for xx in range(int(st["x"]), int(st["x"]) + 2):
					site_cells.erase(key_of(xx, yy))
			if bool(st.get("demo", false)):
				pass                                   # rubble hauled away: the spot is free again
			elif not sim.place_garage_prepaid(int(st["type"]), int(st["x"]), int(st["y"]), int(st["cost"]) + int(st["extra"])):
				_refund_site(st)                       # the spot became unusable
			else:
				var g = sim.garage_at_cell(int(st["x"]), int(st["y"]))
				g.bays = int(st["bays"])               # the bays ordered during construction are ready with it
				g.turbo = int(st["turbo"])
			sites.remove_at(i)
			clear_ver += 1
		else:
			i += 1


## Everything that was paid for a building site comes back (rocks that are already gone stay paid).
func _site_back(st: Dictionary) -> int:
	var untouched: int = (st["rocks"] as Array).size() - (1 if float(st["dig"]) > 0.0 else 0)
	return int(st["cost"]) + int(st["extra"]) + maxi(0, untouched) * int(st["fee_each"])


func _refund_site(st: Dictionary) -> void:
	sim.money += _site_back(st)
	if bool(st.get("free", false)):
		sim._give("g%d" % int(st["type"]), 1)
	sim._give("bay", int(st["free_bay"]))
	sim._give("turbo", int(st["free_turbo"]))


## ------------------------------------------------------------------ garages waiting to be demolished
## A garage with cars in it can be marked too: it closes at once, and the crew comes when the last car has left.
func _step_closing() -> void:
	var i := 0
	while i < closing.size():
		var e: Dictionary = closing[i]
		var g = sim.garage_at_cell(int(e["x"]), int(e["y"]))
		if g == null:
			closing.remove_at(i)
		elif not sim.garage_busy(g):
			closing.remove_at(i)
			start_demo_site(e)
		else:
			i += 1


func is_closing(x: int, y: int) -> bool:
	return _closing_at(x, y) >= 0


func _closing_at(x: int, y: int) -> int:
	for i in closing.size():
		var e: Dictionary = closing[i]
		if x >= int(e["x"]) and x <= int(e["x"]) + 1 and y >= int(e["y"]) and y <= int(e["y"]) + 1:
			return i
	return -1


## ------------------------------------------------------------------ cancelling work that is under way
## What is being built or demolished on this tile right now? {} when nothing. Otherwise
## {kind: "job" | "site" | "fixture", what: "road" | "avenue" | "bridge" | "demo" | "garage" | "signal" | "round" | "garage_demo",
##  (also "rail", "radar", "stop", "tram"), type: garage type, back: money the player gets back (negative = must pay to restore), x, y, w: the tile / 2x2 spot that is worked on}.
func work_at(x: int, y: int) -> Dictionary:
	if not sim.inb(x, y):
		return {}
	for job in jobs:
		var cells: Array = job["cells"]
		for k in cells.size():
			var c: Dictionary = cells[k]
			if int(c["x"]) != x or int(c["y"]) != y or int(c["stage"]) >= 3 or bool(c.get("cancel", false)):
				continue
			var what := "demo" if bool(c["demo"]) else "rail" if bool(c["rail"]) else ("bridge" if bool(c["br"]) else ("road" if int(c["k"]) == 1 else "avenue"))
			var back: int = 0 if bool(c["demo"]) else int(c["cost"])
			if not bool(c["demo"]) and _dig_stays(job, k):
				back -= int(c.get("fee", 0))      # the excavator has done (or is doing) its part
			return {"kind": "job", "what": what, "type": 0, "back": maxi(0, back), "x": x, "y": y, "w": 1}
	for st in sites:
		if x >= int(st["x"]) and x <= int(st["x"]) + 1 and y >= int(st["y"]) and y <= int(st["y"]) + 1:
			if bool(st.get("demo", false)):
				return {"kind": "site", "what": "garage_demo", "type": int(st["type"]), "back": -int(st.get("back", 0)), "x": int(st["x"]), "y": int(st["y"]), "w": 2}
			return {"kind": "site", "what": "garage", "type": int(st["type"]), "back": _site_back(st), "x": int(st["x"]), "y": int(st["y"]), "w": 2}
	var ci := _closing_at(x, y)
	if ci >= 0:
		var ce: Dictionary = closing[ci]
		return {"kind": "closing", "what": "garage_closing", "type": int(ce["gtype"]), "back": 0, "x": int(ce["x"]), "y": int(ce["y"]), "w": 2}
	for f in fixtures:
		if int(f["x"]) == x and int(f["y"]) == y:
			if int(f["c"]) >= 14 and bool(f["begun"]):
				return {}                       # half taken apart: there is no way back
			return {"kind": "fixture", "what": FIT_TOOL[int(f["c"])], "type": 0, "back": int(f["cost"]), "x": x, "y": y, "w": 1}
	return {}


## Has the excavation crew already started on (or finished) the tree / rock of this tile? (then its fee is not refunded)
func _dig_stays(job: Dictionary, cell_k: int) -> bool:
	var dig: Array = job["dig"]
	for pos in dig.size():
		if int(dig[pos]["k"]) == cell_k:
			return pos <= int(job["dig_i"])
	return false


## Stops the work on this tile: the crew leaves it as it is, the money comes back. "" = done, else an error key.
func cancel_work(x: int, y: int) -> String:
	var w: Dictionary = work_at(x, y)
	if w.is_empty():
		return "err.cancel_done"
	var back: int = int(w["back"])
	if back < 0 and sim.money < -back:
		return "err.money"
	match str(w["kind"]):
		"job":
			for j in jobs.size():
				var job: Dictionary = jobs[j]
				var cells: Array = job["cells"]
				var left := 0
				for k in cells.size():
					var c: Dictionary = cells[k]
					if int(c["x"]) == x and int(c["y"]) == y and int(c["stage"]) < 3 and not bool(c.get("cancel", false)):
						c["cancel"] = true
						c["shown"] = true
						_free_cell(key_of(x, y))
						var dig: Array = job["dig"]
						for pos in range(dig.size() - 1, -1, -1):        # a tree / rock nobody has started on is left alone
							if int(dig[pos]["k"]) == k and pos > int(job["dig_i"]):
								dig.remove_at(pos)
					elif int(c["stage"]) < 3 and not bool(c.get("cancel", false)):
						left += 1
				sim.money += back
				if left == 0:
					for c2 in cells:
						if not bool(c2.get("cancel", false)):
							_free_cell(key_of(int(c2["x"]), int(c2["y"])))
					jobs.remove_at(j)             # nothing left to do: the crew packs up
				clear_ver += 1
				sim.net_ver += 1
				break
		"closing":
			var g0 = sim.garage_at_cell(x, y)
			if g0 != null:
				sim.reopen_garage(g0)
			closing.remove_at(_closing_at(x, y))
		"site":
			for i in sites.size():
				var st: Dictionary = sites[i]
				if int(st["x"]) != int(w["x"]) or int(st["y"]) != int(w["y"]):
					continue
				if bool(st.get("demo", false)):
					if not sim.place_garage_prepaid(int(st["type"]), int(st["x"]), int(st["y"]), int(st.get("paid", 0))):
						return "err.space"
					sim.money += back                  # (negative) the refund it had paid out is handed back
					var g = sim.garage_at_cell(int(st["x"]), int(st["y"]))
					if g != null:
						g.bays = int(st.get("bays", 1))
						g.turbo = int(st.get("turbo", 0))
				else:
					_refund_site(st)
				for yy in range(int(st["y"]), int(st["y"]) + 2):
					for xx in range(int(st["x"]), int(st["x"]) + 2):
						site_cells.erase(key_of(xx, yy))
				sites.remove_at(i)
				clear_ver += 1
				break
		"fixture":
			for i in fixtures.size():
				var f: Dictionary = fixtures[i]
				if int(f["x"]) != x or int(f["y"]) != y:
					continue
				sim.money += back
				_let_go(f, true)
				if bool(f["free"]):
					var ft: String = FIT_TOOL[int(f["c"])]
					sim.free[ft] = sim.free_uses(ft) + 1
				fixture_cells.erase(key_of(x, y))
				fixtures.remove_at(i)
				break
	sim.sfx.emit("click")
	return ""


## ------------------------------------------------------------------ signals and roundabouts: a quick job for a technician's truck
func fixture_busy(x: int, y: int) -> bool:
	return fixture_cells.has(key_of(x, y))


## Pays for a signal (c = 1) or roundabout (c = 2) and starts the quick fitting job. Returns "" / "skip" / an error key.
func start_fixture(c: int, x: int, y: int) -> String:
	if not sim.inb(x, y):
		return "skip"
	var i: int = sim.idx(x, y)
	if sim.road[i] == 0:
		return "err.junction_road"
	if sim.ctrl[i] == 3:
		return "err.not_bridge"
	if sim.ctrl[i] == c:
		return "skip"
	if sim.nbr_count(i) < 3:
		return "err.junction_3"
	if fixture_busy(x, y) or reserved.has(key_of(x, y)):
		return "err.working"
	var cost: int = int(D.TOOL_INFO["signal"]["cost"]) if c == 1 else int(D.TOOL_INFO["round"]["cost"])
	var ftool := "signal" if c == 1 else "round"
	var free: bool = sim.free_uses(ftool) > 0
	if free:
		cost = 0
	if sim.money < cost:
		return "err.money"
	if free:
		sim.use_free(ftool)
	sim.money -= cost
	fixtures.append({"x": x, "y": y, "c": c, "t": 0.0, "dur": 2.4 if c == 1 else 3.6, "cost": cost, "free": free, "fx": 0.0})
	fixture_cells[key_of(x, y)] = true
	sim.sfx.emit("place")
	return ""


## Pays for a speed camera, a station or a tram and sends the fitters. Returns "" or an error key.
func start_extra(tool_id: String, x: int, y: int) -> String:
	var err := extra_problem(tool_id, x, y)
	if err != "":
		return err
	var cost: int = int(D.TOOL_INFO[tool_id]["cost"])
	if sim.money < cost:
		return "err.money"
	sim.money -= cost
	var c: int = FIT[tool_id]
	_send_crew(c, x, y, cost)
	if tool_id == "stop":
		cleared[key_of(x, y)] = true
		clear_ver += 1
	sim.sfx.emit("place")
	return ""


## A crew sets off for a speed camera, a station or a tram (see fit_show.gd): c = 4..6 puts it up, 14..16 takes it away.
func _send_crew(c: int, x: int, y: int, cost: int, tr = null) -> void:
	var route: Array = _route(Vector2i(x, y), Vector2i(-1, -1), {})
	route.reverse()
	var f := {"x": x, "y": y, "c": c, "t": 0.0, "cost": cost, "free": false, "fx": 0.0, "begun": false}
	if c == 5:
		f["side"] = sim.stop_side(sim.idx(x, y))
	elif c == 15:
		f["side"] = int(sim.stop[sim.idx(x, y)]) - 1
	if tr != null:
		f["tram"] = tr
		tr.held = true
	Show.prepare(f, _edge_point(_centre(route[0])), route)
	fixtures.append(f)
	fixture_cells[key_of(x, y)] = true


## The crew has arrived: what has to happen on the map now?
func _begin(f: Dictionary) -> bool:
	f["begun"] = true
	var x: int = int(f["x"])
	var y: int = int(f["y"])
	match int(f["c"]):
		Show.TRAM:                                       # it already has its place on the track while it hangs on the hook
			if not sim.place_extra_prepaid("tram", x, y):
				return false
			var tr = sim.tram.trams.back()
			tr.held = true
			tr.shown = true
			f["tram"] = tr
			f["secs"] = _sections(tr)
		Show.TRAM_OFF:
			var tr2 = f["tram"]
			if not sim.tram.trams.has(tr2):
				return false
			f["secs"] = _sections(tr2)
			sim.tram.sell(sim, tr2)
		Show.RADAR_OFF, Show.STOP_OFF:
			if FIT_OFF.get(sim.extra_on(sim.idx(x, y)), 0) != int(f["c"]) or sim.build("erase", x, y) != "":
				return false
	return true


func _sections(tr) -> Array:
	var out: Array = []
	var back := 0.0
	for k in 3:
		var a: Vector2 = tr.at(back)
		var b: Vector2 = tr.at(back + sim.Tram.CARS[k])
		out.append([(a + b) * 0.5, (a - b).angle()])
		back += sim.Tram.CARS[k] + sim.Tram.JOINT
	return out


## The job is over (or cancelled): a tram that was held may drive.
func _let_go(f: Dictionary, cancelled: bool) -> void:
	var tr = f.get("tram")
	if tr == null:
		return
	tr.held = false
	tr.shown = false
	if cancelled and int(f["c"]) == Show.TRAM:           # its price comes back in full
		var had: int = sim.money
		sim.tram.sell(sim, tr)
		sim.money = had


func _crew_sound(f: Dictionary, p: float) -> void:
	f["sn"] = float(f.get("sn", 0.0)) - 1.0
	var c := int(f["c"])
	if p < 0.0:
		sim.sfx.emit("w_truck")
	elif c == Show.RADAR or c == Show.RADAR_OFF:
		sim.sfx.emit("w_screw" if (p > 0.45) == (c == Show.RADAR) else "w_clank")
	elif c == Show.TRAM or c == Show.TRAM_OFF:
		sim.sfx.emit("w_crane")
		sim.sfx.emit("w_beep")
	elif c == Show.STOP:
		sim.sfx.emit("w_drill" if p < 0.5 else "w_crane")
	else:
		sim.sfx.emit("w_crane" if p < 0.3 else ("w_clank" if p < 0.55 else "w_breaker"))


func extra_problem(tool_id: String, x: int, y: int) -> String:
	if not sim.inb(x, y):
		return "err.space"
	var key := key_of(x, y)
	if tool_id == "tram":
		var l = sim.tram.line_at.get(key)
		var ordered := 0
		for f in fixtures:
			if int(f["c"]) == 6 and l != null and sim.tram.line_at.get(key_of(int(f["x"]), int(f["y"]))) == l:
				ordered += 1
		return sim.tram.problem(sim, key, ordered)
	if fixture_cells.has(key) or reserved.has(key) or site_cells.has(key) or plan_idx.has(key):
		return "err.working"
	var err: String = sim.extra_problem(tool_id, x, y)
	return "err.stop_there" if err == "skip" else err


func _step_fixtures(delta: float) -> void:
	var i := 0
	while i < leaving.size():
		leaving[i]["gone"] = float(leaving[i]["gone"]) + delta
		if Show.left_map(leaving[i]):
			leaving.remove_at(i)
		else:
			i += 1
	i = 0
	while i < fixtures.size():
		var f: Dictionary = fixtures[i]
		var big: bool = int(f["c"]) >= 4
		if big:
			f["sn"] = float(f.get("sn", 0.0)) - delta
			if float(f["sn"]) <= 0.0:
				_crew_sound(f, Show.progress(f))
				f["sn"] = 0.6
		elif float(f["t"]) == 0.0:
			sim.sfx.emit("w_drill")
		elif float(f["t"]) < 1.2 and float(f["t"]) + delta >= 1.2:
			sim.sfx.emit("w_hammer")
		f["t"] = float(f["t"]) + delta
		if big and Show.progress(f) < 0.0:
			i += 1
			continue
		if big and not bool(f["begun"]) and not _begin(f):
			fixture_cells.erase(key_of(int(f["x"]), int(f["y"])))
			sim.money += int(f["cost"])                # the place no longer takes it (or somebody else took it away)
			_let_go(f, false)
			fixtures.remove_at(i)
			_go_home(f)
			continue
		f["fx"] = float(f["fx"]) - delta
		var cp := _centre(Vector2i(int(f["x"]), int(f["y"])))
		if float(f["fx"]) <= 0.0 and float(f["t"]) < float(f["dur"]):
			f["fx"] = rng.randf_range(0.1, 0.25)
			parts.append({"pos": cp + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6)), "vel": Vector2(rng.randf_range(-14, 14), rng.randf_range(-22, -8)),
				"age": 0.0, "life": rng.randf_range(0.3, 0.6), "r": rng.randf_range(1.2, 2.2), "col": Color(1.0, 0.85, 0.4, 0.9)})
		if float(f["t"]) >= float(f["dur"]):
			fixture_cells.erase(key_of(int(f["x"]), int(f["y"])))
			var what: String = FIT_TOOL[int(f["c"])]
			var fitted: bool = true
			_let_go(f, false)
			if big:
				_go_home(f)
			if int(f["c"]) == Show.TRAM or int(f["c"]) >= 14:
				sim.sfx.emit("tram_bell" if int(f["c"]) == Show.TRAM else "done")
			elif int(f["c"]) <= 2:
				fitted = sim.place_ctrl_prepaid(int(f["x"]), int(f["y"]), int(f["c"]))
			else:
				fitted = sim.place_extra_prepaid(what, int(f["x"]), int(f["y"]))
				if fitted:
					sim.sfx.emit("done")
			if not fitted:
				sim.money += int(f["cost"])            # the junction (or the track) is gone: refund
				if bool(f["free"]):
					sim.free[what] = sim.free_uses(what) + 1
			fixtures.remove_at(i)
		else:
			i += 1


func _go_home(f: Dictionary) -> void:
	f["gone"] = 0.0
	leaving.append(f)


## ------------------------------------------------------------------ demolition: the erase tool plans too, a crew breaks things up
func plan_is_demo(x: int, y: int) -> bool:
	var key := key_of(x, y)
	return plan_idx.has(key) and bool(plan[plan_idx[key]].get("demo", false))


func plan_all_demo() -> bool:
	if plan.is_empty():
		return false
	for e in plan:
		if not bool(e.get("demo", false)):
			return false
	return true


func plan_refund() -> int:
	var sum := 0
	for e in plan:
		sum += int(e.get("refund", 0))
	return sum


## Marks one tile (or a whole garage) for demolition. "" = marked, "skip" = nothing / already marked, else an error key.
## Marking an already marked tile with a tap (first = true) takes the mark off again.
func plan_add_demo(x: int, y: int, first: bool) -> String:
	if not sim.inb(x, y):
		return "skip"
	var info: Dictionary = sim.erase_info(x, y, first)
	var key := key_of(x, y)
	if bool(info.get("garage", false)):
		key = key_of(int(info["gx"]), int(info["gy"]))
	if plan_idx.has(key) and bool(plan[plan_idx[key]].get("demo", false)):
		if first:
			plan.remove_at(plan_idx[key])
			_reindex()
			plan_ver += 1
		return "skip"
	if reserved.has(key) or site_cells.has(key) or fixture_cells.has(key) or is_closing(x, y):
		return "skip"
	var err: String = str(info["err"])
	if err != "":
		return err
	if plan_idx.has(key):
		return "skip"          # a planned (not yet built) road on this tile: the erase tool removes that plan, see Game
	var gx: int = int(info.get("gx", x))
	var gy: int = int(info.get("gy", y))
	plan.append({"x": gx if info["garage"] else x, "y": gy if info["garage"] else y, "k": 1, "cost": 0, "fee": 0, "demo": true,
		"garage": bool(info["garage"]), "busy": bool(info.get("busy", false)), "refund": int(info["refund"]), "gtype": int(info.get("gtype", 0))})
	plan[plan.size() - 1]["what"] = "" if info["garage"] else sim.extra_on(sim.idx(x, y))
	if info.has("tram"):
		plan[plan.size() - 1]["tram_ref"] = weakref(info["tram"])
	plan_idx[key] = plan.size() - 1
	plan_ver += 1
	return ""


## A garage is torn down on a site: it leaves the sim at once (refund paid), the rubble site blocks the spot for a while.
func start_demo_site(e: Dictionary) -> String:
	var x: int = int(e["x"])
	var y: int = int(e["y"])
	var info: Dictionary = sim.erase_info(x, y)
	if str(info["err"]) != "" or not bool(info.get("garage", false)):
		return str(info["err"])
	var type: int = int(info["gtype"])
	var g = sim.garage_at_cell(x, y)
	var bays: int = g.bays if g != null else 1
	var turbo: int = g.turbo if g != null else 0
	var paid: int = g.paid if g != null else 0
	if g != null and sim.garage_busy(g):           # cars inside: it closes now and comes down when it is empty
		sim.close_garage(g)
		closing.append({"x": x, "y": y, "gtype": type, "refund": int(info["refund"])})
		return ""
	var r: String = sim.build("erase", x, y)
	if r != "":
		return r
	sites.append({"type": type, "x": x, "y": y, "t": 0.0, "dur": 6.0, "fx": 0.0, "cost": 0, "demo": true,
		"back": int(info["refund"]), "bays": bays, "turbo": turbo, "paid": paid})
	for yy in range(y, y + 2):
		for xx in range(x, x + 2):
			site_cells[key_of(xx, yy)] = true
	return ""


func plan_remove(x: int, y: int) -> void:
	var key := key_of(x, y)
	if not plan_idx.has(key):
		return
	plan.remove_at(plan_idx[key])
	_reindex()
	plan_ver += 1


func plan_clear() -> void:
	if plan.is_empty():
		return
	plan.clear()
	_reindex()
	plan_ver += 1


func _reindex() -> void:
	plan_idx.clear()
	p_rail = _job_rail.duplicate()
	p_road = _job_road.duplicate()
	for i in plan.size():
		var key := key_of(int(plan[i]["x"]), int(plan[i]["y"]))
		plan_idx[key] = i
		if bool(plan[i].get("rail", false)):
			p_rail[key] = true
		elif not bool(plan[i].get("demo", false)):
			p_road[key] = true


## A crew is done with this tile (or it was cancelled).
func _free_cell(key: int) -> void:
	reserved.erase(key)
	if _job_rail.erase(key) or _job_road.erase(key):
		_reindex()


## Approves the plan: pays for it and sends the crew. Returns "" or an error key.
func confirm() -> String:
	if plan.is_empty():
		return "skip"
	var pr: Dictionary = plan_priced()
	var total := plan_total()
	if total > sim.money:
		return "err.money"
	sim.money -= total
	var used: Dictionary = pr["used"]
	for k in used.keys():
		for _i in int(used[k]):
			sim.use_free(str(k))
	var entries: Array = []
	for e in pr["entries"]:
		if bool(e.get("garage", false)):
			start_demo_site(e)
		elif e.has("tram_ref"):
			var tr = (e["tram_ref"] as WeakRef).get_ref()
			if tr != null and sim.tram.trams.has(tr) and not tr.held:
				_send_crew(Show.TRAM_OFF, int(e["x"]), int(e["y"]), 0, tr)
		elif FIT_OFF.has(e.get("what", "")):
			_send_crew(FIT_OFF[e["what"]], int(e["x"]), int(e["y"]), 0)
		else:
			entries.append(e)
	# rails are lifted by a crew of their own, roads are broken up by another
	var groups: Array = [[], []]
	for e in entries:
		groups[1 if e.get("what", "") == "rail" else 0].append(e)
	for g in groups:
		if g.is_empty():
			continue
		var job := _make_job(g)
		jobs.append(job)
		for c in job["cells"]:
			var ck := key_of(int(c["x"]), int(c["y"]))
			reserved[ck] = true
			if bool(c["rail"]):
				_job_rail[ck] = true
			elif not bool(c["demo"]):
				_job_road[ck] = true
	plan.clear()
	_reindex()
	plan_ver += 1
	sim.sfx.emit("place")
	return ""


func busy() -> bool:
	return not jobs.is_empty() or not sites.is_empty() or not fixtures.is_empty() or not closing.is_empty()


# ------------------------------------------------------------------ crews
func _edge_point(p: Vector2) -> Vector2:
	var ar := Rect2(Vector2(sim.area.position) * CELL, Vector2(sim.area.size) * CELL)
	var dl := p.x - ar.position.x
	var dr := ar.end.x - p.x
	var dt := p.y - ar.position.y
	var db := ar.end.y - p.y
	var m := minf(minf(dl, dr), minf(dt, db))
	if m == dl:
		return Vector2(ar.position.x - 30.0, p.y)
	if m == dr:
		return Vector2(ar.end.x + 30.0, p.y)
	if m == dt:
		return Vector2(p.x, ar.position.y - 30.0)
	return Vector2(p.x, ar.end.y + 30.0)


## Passability of a grid cell for the crews: -1 = blocked (building, water, rock), otherwise the driving cost.
## They prefer existing roads, avoid trees, and never cross buildings.
func _cell_cost(x: int, y: int, ok: Dictionary) -> float:
	var i: int = y * COLS + x
	if sim.bld[i] >= 0 or sim.terrain[i] == 3 or site_cells.has(i):
		return -1.0
	if ok.has(i):
		return 1.0
	if sim.road[i] > 0:
		return 0.5
	if sim.terrain[i] == 1 and sim.ctrl[i] != 3:
		return -1.0
	if sim.terrain[i] == 2:
		return -1.0
	var extra := 0.0
	for d in 4:      # keep a cell away from walls where possible
		var nx: int = x + [1, -1, 0, 0][d]
		var ny: int = y + [0, 0, 1, -1][d]
		if nx >= 0 and ny >= 0 and nx < COLS and ny < ROWS and sim.bld[ny * COLS + nx] >= 0:
			extra = maxf(extra, 9.0 if d == 2 else 2.5)    # the cell just north of a building is covered by its tilted front
	if obstacle(x, y) == "tree":
		return 4.0 + extra
	return 1.0 + extra


## Cheapest path of cells from `from` to `goal` (Vector2i), or to the nearest border cell when goal is (-1, -1).
## Returns the cells including both ends; [from] alone if there is no route.
func _route(from: Vector2i, goal: Vector2i, ok: Dictionary) -> Array:
	# Dijkstra with one bucket per half cost unit; it stops as soon as the target is reached
	var ar: Rect2i = sim.area
	var start: int = from.y * COLS + from.x
	var target: int = goal.y * COLS + goal.x if goal.x >= 0 else -1
	var dist := {start: 0}
	var prev := {}
	var step := {}
	var buckets := {0: [start]}
	var now := 0
	var top := 0
	var found := -1
	while now <= top and found < 0:
		if buckets.has(now):
			var list: Array = buckets[now]
			var k := 0
			while k < list.size():
				var c: int = list[k]
				k += 1
				if int(dist[c]) != now:
					continue
				var cx: int = c % COLS
				var cy: int = c / COLS
				if c == target or target < 0 and (cx == ar.position.x or cy == ar.position.y or cx == ar.end.x - 1 or cy == ar.end.y - 1):
					found = c
					break
				for n in [c + 1, c - 1, c + COLS, c - COLS]:
					var nx: int = n % COLS
					if n < 0 or n >= COLS * ROWS or absi(nx - cx) > 1:
						continue
					if not step.has(n):
						step[n] = roundi(_cell_cost(nx, n / COLS, ok) * 2.0)
					if int(step[n]) < 0:
						continue
					var nd: int = now + int(step[n])
					if not dist.has(n) or nd < int(dist[n]):
						dist[n] = nd
						prev[n] = c
						if buckets.has(nd):
							buckets[nd].append(n)
						else:
							buckets[nd] = [n]
							top = maxi(top, nd)
		now += 1
	if found < 0:
		return [from]
	var out: Array = [Vector2i(found % COLS, found / COLS)]
	while found != start:
		found = prev[found]
		out.append(Vector2i(found % COLS, found / COLS))
	out.reverse()
	return out


func _centre(c: Vector2i) -> Vector2:
	return Vector2((float(c.x) + 0.5) * CELL, (float(c.y) + 0.5) * CELL)


func _make_job(entries: Array) -> Dictionary:
	var cells: Array = []
	var ok := {}
	for e in entries:
		cells.append({"x": int(e["x"]), "y": int(e["y"]), "k": int(e["k"]), "cost": int(e["cost"]), "fee": int(e.get("fee", 0)), "stage": 0, "shown": false, "ok": true, "ri": 0, "br": bool(e.get("bridge", false)), "rail": bool(e.get("rail", false)), "demo": bool(e.get("demo", false)), "lift": str(e.get("what", "")) == "rail"})
		ok[int(e["y"]) * COLS + int(e["x"])] = true
	# the crew's drive: in from the map edge on the cheapest way (roads first, never through buildings),
	# along the planned tiles (detours between separate pieces), and out again
	var first := Vector2i(int(cells[0]["x"]), int(cells[0]["y"]))
	var route: Array = _route(first, Vector2i(-1, -1), ok)
	route.reverse()
	cells[0]["ri"] = route.size() - 1
	for i in range(1, cells.size()):
		var pc := Vector2i(int(cells[i - 1]["x"]), int(cells[i - 1]["y"]))
		var cc := Vector2i(int(cells[i]["x"]), int(cells[i]["y"]))
		if absi(pc.x - cc.x) + absi(pc.y - cc.y) != 1:
			var seg: Array = _route(pc, cc, ok)
			for j in range(1, seg.size()):
				route.append(seg[j])
		else:
			route.append(cc)
		cells[i]["ri"] = route.size() - 1
	var lastc := Vector2i(int(cells[cells.size() - 1]["x"]), int(cells[cells.size() - 1]["y"]))
	var out_route: Array = _route(lastc, Vector2i(-1, -1), ok)
	for j in range(1, out_route.size()):
		route.append(out_route[j])
	var pts: Array = []
	var cum: Array = []
	var d := 0.0
	for i in route.size():
		var c := _centre(route[i])
		if i > 0:
			d += (pts[i - 1] as Vector2).distance_to(c)
		pts.append(c)
		cum.append(d)
	var all_br := true
	var all_demo := true
	var all_rail := true
	for c in cells:
		if not bool(c["rail"]):
			all_rail = false
		if not bool(c["br"]):
			all_br = false
		if not bool(c["demo"]):
			all_demo = false
	var dig: Array = []          # trees and rocks the excavation crew must clear before the road crew starts
	var wa: float = 1.0e9
	var wb: float = -1.0
	for i in cells.size():
		var ri: int = int(cells[i]["ri"])
		wa = minf(wa, float(cum[ri]))
		wb = maxf(wb, float(cum[ri]))
		var ob := obstacle(int(cells[i]["x"]), int(cells[i]["y"]))
		if ob != "":
			dig.append({"k": i, "ri": ri, "kind": ob})
	var entry := _edge_point(pts[0])
	var exitp := _edge_point(pts[pts.size() - 1])
	var la: float = entry.distance_to(pts[0])
	var lx: float = (pts[pts.size() - 1] as Vector2).distance_to(exitp)
	return {"bridge": all_br, "demo": all_demo, "rail": all_rail, "lift": bool(cells[0]["lift"]), "cells": cells, "pts": pts, "cum": cum, "ltot": d, "entry": entry, "exit": exitp, "la": la, "lx": lx, "t": 0.0,
		"lead": -la, "hist": [Vector2(0.0, -la)], "wa": wa, "wb": wb, "ca": _centre(first), "cb": _centre(lastc), "ok": ok,
		"u": [-9999.0, -9999.0, -9999.0], "bump": 0.0, "pend_road": false, "pend_clear": false,
		"dig": dig, "dig_i": 0, "dstate": 1 if not dig.is_empty() else 3, "dpos": Vector2.ZERO, "dang": 0.0, "dwork": 0.0, "dfx": 0.0,
		"dleg": [], "dleg_i": 0, "dleg_ready": false, "dfirst": true, "dcell": first}


func update(delta_real: float) -> void:
	var delta: float = delta_real * sim.perk_crew          # "Rush Crews" perk: construction works faster
	t += delta
	_step_closing()
	_step_sites(delta)
	_step_fixtures(delta)
	var i := 0
	while i < jobs.size():
		if _step_job(jobs[i], delta):
			for c in jobs[i]["cells"]:
				if not bool(c.get("cancel", false)):        # (a cancelled tile may already belong to a new job)
					_free_cell(key_of(int(c["x"]), int(c["y"])))
			if not bool(jobs[i]["demo"]):
				sim.sfx.emit("done")
			jobs.remove_at(i)
		else:
			i += 1
	var j := 0
	while j < parts.size():
		var p: Dictionary = parts[j]
		p["age"] += delta
		if p["age"] >= p["life"]:
			parts.remove_at(j)
		else:
			p["pos"] += p["vel"] * delta
			j += 1


## Moves the excavation machine along its leg (a list of points). True when it has arrived.
func _dig_move(job: Dictionary, delta: float) -> bool:
	var pts: Array = job["dleg"]
	var i: int = int(job["dleg_i"])
	var pos: Vector2 = job["dpos"]
	var step: float = DIG_SPEED * delta
	var want: float = float(job["dang"])
	while step > 0.0 and i < pts.size():
		var tp: Vector2 = pts[i]
		var dd: float = pos.distance_to(tp)
		if dd > 0.5:
			want = (tp - pos).angle()
		if dd <= step:
			pos = tp
			step -= dd
			i += 1
		else:
			pos += (tp - pos).normalized() * step
			step = 0.0
	job["dpos"] = pos
	job["dleg_i"] = i
	job["dang"] = lerp_angle(float(job["dang"]), want, minf(1.0, delta * 9.0))
	return i >= pts.size()


func _leg_points(route: Array) -> Array:
	var out: Array = []
	for c in route:
		out.append(_centre(c))
	return out


## Excavation phase: one machine visits every tree (excavator) and rock (hydraulic breaker) on the route.
func _step_dig(job: Dictionary, delta: float) -> void:
	var dig: Array = job["dig"]
	var pts: Array = job["pts"]
	var st: int = int(job["dstate"])
	if st == 2:                                   # finished: drive off the map while the road crew works
		if _dig_move(job, delta):
			job["dstate"] = 3
		return
	var tgt: Dictionary = dig[int(job["dig_i"])]
	var tc: Dictionary = job["cells"][int(tgt["k"])]
	var tcell := Vector2i(int(tc["x"]), int(tc["y"]))
	var tp: Vector2 = pts[int(tgt["ri"])]
	if not bool(job["dleg_ready"]):
		var route: Array
		if bool(job["dfirst"]):
			route = _route(tcell, Vector2i(-1, -1), job["ok"])
			route.reverse()
			job["dpos"] = _edge_point(_centre(route[0]))
			job["dang"] = ((_centre(route[0]) - (job["dpos"] as Vector2)).angle())
		else:
			route = _route(job["dcell"], tcell, job["ok"])
		if route.size() >= 2:
			route.pop_back()                      # stop one cell short of the tree / rock
		job["dleg"] = _leg_points(route)
		job["dleg_i"] = 0
		job["dcell"] = route[route.size() - 1]
		job["dleg_ready"] = true
	if not _dig_move(job, delta):
		return
	# working on the target
	job["dang"] = lerp_angle(float(job["dang"]), (tp - (job["dpos"] as Vector2)).angle(), minf(1.0, delta * 9.0))
	var total: float = ROCK_TIME if str(tgt["kind"]) == "rock" else TREE_TIME
	var dw0: float = float(job["dwork"])
	if dw0 == 0.0:
		sim.sfx.emit("w_rock" if str(tgt["kind"]) == "rock" else "w_tree")
	elif str(tgt["kind"]) == "rock" and dw0 < 1.1 and dw0 + delta >= 1.1:
		sim.sfx.emit("w_rock")                                  # a rock takes longer: a second round of blows
	job["dwork"] = float(job["dwork"]) + delta
	job["dfx"] = float(job["dfx"]) - delta
	var ri: int = int(tgt["ri"])
	if float(job["dfx"]) <= 0.0:
		job["dfx"] = 0.09
		if str(tgt["kind"]) == "rock":
			_burst(job, ri, Color(0.62, 0.62, 0.66, 0.8), 3)
			_burst(job, ri, Color(0.5, 0.45, 0.4, 0.6), 2)
		else:
			_burst(job, ri, Color(0.3, 0.55, 0.22, 0.8), 2)
			_burst(job, ri, Color(0.45, 0.34, 0.22, 0.7), 2)
	if float(job["dwork"]) >= total:
		var cx: int = tcell.x
		var cy: int = tcell.y
		if str(tgt["kind"]) == "rock":
			sim.clear_rock(cx, cy)
		cleared[key_of(cx, cy)] = true
		clear_ver += 1
		_burst(job, ri, Color(0.55, 0.45, 0.32, 0.7), 8)
		sim.sfx.emit("place")
		job["dwork"] = 0.0
		job["dleg_ready"] = false
		job["dfirst"] = false
		job["dig_i"] = int(job["dig_i"]) + 1
		if int(job["dig_i"]) >= dig.size():
			var leave: Array = _route(job["dcell"], Vector2i(-1, -1), job["ok"])
			var lp: Array = _leg_points(leave)
			lp.append(_edge_point(lp[lp.size() - 1]))
			job["dleg"] = lp
			job["dleg_i"] = 0
			job["dstate"] = 2


## Position of the lead vehicle `tq` seconds after the crew arrived (the followers replay its drive later).
func _hist_at(job: Dictionary, tq: float) -> float:
	if tq < 0.0:
		return -9999.0
	var h: Array = job["hist"]
	for i in range(h.size() - 1, -1, -1):
		var a: Vector2 = h[i]
		if a.x <= tq:
			if i + 1 < h.size():
				var b: Vector2 = h[i + 1]
				return lerpf(a.y, b.y, clampf((tq - a.x) / maxf(b.x - a.x, 0.0001), 0.0, 1.0))
			return a.y
	return -9999.0


## How far along its route the road crew's lead vehicle may drive right now. The excavation machine works ahead
## of it on the same route: the road crew sets off at once, but waits behind the machine (and short of any tree or
## rock that has not been cleared yet) until the way is free.
func _lead_cap(job: Dictionary) -> float:
	var ds: int = int(job["dstate"])
	if ds == 3:
		return 1.0e9
	var dig: Array = job["dig"]
	var di: int = int(job["dig_i"])
	var cum: Array = job["cum"]
	var cap := 1.0e9
	if ds == 1 and di < dig.size():
		var ri: int = int(dig[di]["ri"])
		cap = float(cum[ri]) - BLOCK_MARGIN                 # never reach an uncleared tree / rock
		# and keep a gap behind the machine itself while it drives to or works at that spot
		var pts: Array = job["pts"]
		var best := 1.0e18
		var bu := 0.0
		for k in range(0, ri + 1):
			var dd: float = (pts[k] as Vector2).distance_squared_to(job["dpos"])
			if dd < best:
				best = dd
				bu = float(cum[k])
		cap = minf(cap, bu - MACHINE_GAP)
	elif ds == 2:
		# the machine is leaving: do not run into its back if it drives the same way as the crew
		var pts2: Array = job["pts"]
		var best2 := 1.0e18
		var bu2 := 0.0
		for k2 in pts2.size():
			var d2: float = (pts2[k2] as Vector2).distance_squared_to(job["dpos"])
			if d2 < best2:
				best2 = d2
				bu2 = float(cum[k2])
		if bu2 > float(job["lead"]) and best2 < 60.0 * 60.0:
			cap = bu2 - MACHINE_GAP
	return cap


func _step_job(job: Dictionary, delta: float) -> bool:
	var ds0: int = int(job["dstate"])
	if ds0 == 1 or ds0 == 2:
		_step_dig(job, delta)               # the excavation machine works while the road crew already drives in
	job["t"] += delta
	# the lead vehicle creeps along the road works and drives faster through the rest of the route
	var lead: float = float(job["lead"])
	var sp: float = VW if (lead >= float(job["wa"]) - 6.0 and lead <= float(job["wb"])) else VT
	lead = minf(lead + sp * delta, maxf(_lead_cap(job), lead))      # waits (never backs up) while the way is not clear
	var cap_now: float = _lead_cap(job)
	job["lead"] = lead
	job["sn"] = float(job.get("sn", 0.0)) - delta
	if float(job["sn"]) <= 0.0:
		var on_site: bool = lead > -float(job["la"]) and lead < float(job["ltot"]) + float(job["lx"])
		if on_site or ds0 == 1 or ds0 == 2:
			job["sn"] = rng.randf_range(0.7, 1.1)
			var working := false
			for c0 in job["cells"]:
				if int(c0["stage"]) == 1 or int(c0["stage"]) == 2:
					working = true
			if lead >= cap_now - 0.5 and cap_now < 1.0e8:
				sim.sfx.emit("w_brake")                          # the crew waits behind the excavator
			elif working and bool(job.get("lift", false)):
				sim.sfx.emit("w_clank")
				sim.sfx.emit("w_crane")
			elif working and bool(job.get("demo", false)):
				sim.sfx.emit("w_breaker")
			elif working and bool(job.get("rail", false)):
				sim.sfx.emit("w_hammer")
			elif working and bool(job.get("bridge", false)):
				sim.sfx.emit("w_pile" if rng.randf() < 0.5 else "w_hammer")
			sim.sfx.emit("w_truck")
	(job["hist"] as Array).append(Vector2(float(job["t"]), lead))
	var lag: float = GAP / VW
	var ups: Array = [lead, _hist_at(job, float(job["t"]) - lag), _hist_at(job, float(job["t"]) - 2.0 * lag)]
	job["u"] = ups
	var cum: Array = job["cum"]
	var cells: Array = job["cells"]
	for k in cells.size():
		var c: Dictionary = cells[k]
		if int(c["stage"]) >= 3 or bool(c.get("cancel", false)):
			continue
		var st := 0
		for q in 3:
			if float(ups[q]) >= float(cum[int(c["ri"])]):
				st += 1
		if st == int(c["stage"]):
			continue
		if st >= 1 and int(c["stage"]) < 1 and not bool(c["demo"]):
			cleared[key_of(int(c["x"]), int(c["y"]))] = true
			job["pend_clear"] = true
			_burst(job, int(c["ri"]), Color(0.55, 0.42, 0.28, 0.7), 6)
		c["stage"] = st
		c["since"] = float(job["t"])
		if st >= 3:
			var laid: bool
			if bool(c["demo"]):
				laid = sim.build("erase", int(c["x"]), int(c["y"])) == ""      # the crew has broken it up: now it is gone
			elif bool(c["br"]):
				laid = sim.place_bridge_prepaid(int(c["x"]), int(c["y"]))
			elif bool(c["rail"]):
				laid = sim.place_extra_prepaid("rail", int(c["x"]), int(c["y"]), false)
			else:
				laid = sim.place_road_prepaid(int(c["x"]), int(c["y"]), int(c["k"]), false)
			if laid:
				job["pend_road"] = true
				_burst(job, int(c["ri"]), Color(0.85, 0.85, 0.85, 0.5), 4)
			else:
				c["ok"] = false
				sim.money += int(c["cost"])        # the tile became unusable (e.g. a house appeared) - refund
				c["shown"] = true
	# batch the expensive map redraws
	job["bump"] = float(job["bump"]) - delta
	var done: bool = float(ups[2]) > float(job["ltot"]) + float(job["lx"])
	if float(job["bump"]) <= 0.0 or done:
		if job["pend_road"]:
			sim.net_ver += 1
			job["pend_road"] = false
			for c in cells:
				if int(c["stage"]) >= 3:
					c["shown"] = true
		if job["pend_clear"]:
			clear_ver += 1
			job["pend_clear"] = false
		job["bump"] = 0.45
	# exhaust, dust and steam from the vehicles
	for q in 3:
		var u: float = float(ups[q])
		if u < -float(job["la"]) or u > float(job["ltot"]) + float(job["lx"]):
			continue
		var pos := _path_pos(job, u)
		var ang := _path_ang(job, u)
		var back := Vector2.from_angle(ang) * -1.0
		if rng.randf() < delta * (22.0 if q == 0 else (14.0 if q == 1 else 9.0)):
			var col := Color(0.6, 0.48, 0.32, 0.55) if q == 0 else (Color(0.95, 0.95, 0.97, 0.4) if q == 1 else Color(0.7, 0.85, 1.0, 0.35))
			parts.append({"pos": pos + back * 14.0 + Vector2(rng.randf_range(-4, 4), rng.randf_range(-3, 3)), "vel": Vector2(rng.randf_range(-6, 6), rng.randf_range(-14, -6)),
				"age": 0.0, "life": rng.randf_range(0.6, 1.2), "r": rng.randf_range(1.8, 3.4), "col": col})
	if parts.size() > 140:
		parts = parts.slice(parts.size() - 140)
	return done


func _burst(job: Dictionary, k: int, col: Color, n: int) -> void:
	_puff(job["pts"][k], col, n)


func _puff(p: Vector2, col: Color, n: int) -> void:
	for q in n:
		parts.append({"pos": p + Vector2(rng.randf_range(-12, 12), rng.randf_range(-10, 10)), "vel": Vector2(rng.randf_range(-12, 12), rng.randf_range(-16, -4)),
			"age": 0.0, "life": rng.randf_range(0.5, 1.0), "r": rng.randf_range(2.0, 4.0), "col": col})


func _path_pos(job: Dictionary, u: float) -> Vector2:
	var pts: Array = job["pts"]
	var cum: Array = job["cum"]
	if u <= 0.0:
		var la: float = float(job["la"])
		return (job["entry"] as Vector2).lerp(pts[0], clampf((u + la) / maxf(la, 1.0), 0.0, 1.0))
	var ltot: float = float(job["ltot"])
	if u >= ltot:
		var lx: float = float(job["lx"])
		return (pts[pts.size() - 1] as Vector2).lerp(job["exit"], clampf((u - ltot) / maxf(lx, 1.0), 0.0, 1.0))
	var k := 0
	while k < cum.size() - 2 and float(cum[k + 1]) < u:
		k += 1
	var seg: float = float(cum[k + 1]) - float(cum[k])
	return (pts[k] as Vector2).lerp(pts[k + 1], clampf((u - float(cum[k])) / maxf(seg, 0.001), 0.0, 1.0))


func _path_ang(job: Dictionary, u: float) -> float:
	var a := _path_pos(job, u)
	var b := _path_pos(job, u + 4.0)
	if a.distance_to(b) < 0.05:
		b = a
		a = _path_pos(job, u - 4.0)
	if a.distance_to(b) < 0.05:
		return 0.0
	return (b - a).angle()


# ------------------------------------------------------------------ drawing
func _live(x: int, y: int) -> bool:
	if not sim.inb(x, y):
		return false
	var key := key_of(x, y)
	return sim.road[key] > 0 or ((plan_idx.has(key) or reserved.has(key)) and not p_rail.has(key))


func _horizontal(x: int, y: int) -> bool:
	var h: int = int(_live(x - 1, y)) + int(_live(x + 1, y))
	var v: int = int(_live(x, y - 1)) + int(_live(x, y + 1))
	return h >= v


## Direction (0 = east-west, 1 = north-south) a planned / unfinished bridge tile will have once everything around it is built.
## The same rules as sim.bridge_axis, but planned roads and bridges count too.
func bridge_dir(x: int, y: int) -> int:
	var i: int = sim.idx(x, y)
	if sim.terrain[i] != 1:
		return sim.bridge_axis(i)
	var h: int = int(_live(x - 1, y)) + int(_live(x + 1, y))
	var v: int = int(_live(x, y - 1)) + int(_live(x, y + 1))
	if h != v:
		return 0 if h > v else 1
	return sim.bridge_axis(i)


func draw_ground(ci: CanvasItem, at: float) -> void:
	for job in jobs:
		for c in job["cells"]:
			if bool(c["shown"]):
				continue
			var x: int = int(c["x"])
			var y: int = int(c["y"])
			var o := Vector2(x * CELL, y * CELL)
			var stage: int = int(c["stage"])
			if bool(c["lift"]):
				_lift_cell(ci, x, y, stage, float(job["t"]) - float(c.get("since", 0.0)), at)
			elif bool(c["demo"]):
				_demo_cell(ci, o, x, y, stage, at)
			elif bool(c["rail"]):
				if stage == 0 or sim.road[sim.idx(x, y)] > 0:
					TramArt.blueprint(ci, sim, self, x, y, 0.42, false)
				else:
					_dirt(ci, o, x, y)
					if stage >= 2:
						TramArt.works(ci, sim, self, x, y)
			elif bool(c["br"]):
				var ax := bridge_dir(x, y)
				if stage == 0:
					_ghost_bridge(ci, x, y, ax, Color(0.45, 0.62, 0.7))
				elif stage == 1:
					BridgeArt.works_steel(ci, sim, sim.idx(x, y), ax)
				else:
					BridgeArt.works_slab(ci, sim, sim.idx(x, y), ax)
			elif stage == 0 or (stage == 1 and sim.road[sim.idx(x, y)] > 0):
				_blueprint(ci, x, y, int(c["k"]), 0.42, false)
			elif stage == 1:
				_dirt(ci, o, x, y)
			else:
				_fresh(ci, o, x, y, int(c["k"]), at)
	if plan.is_empty():
		return
	var live: float = 0.72 + 0.12 * sin(at * 4.0)
	var short: bool = plan_total() > sim.money
	for e in plan:
		var px: int = int(e["x"])
		var py: int = int(e["y"])
		var o2 := Vector2(px * CELL, py * CELL)
		if e.has("tram_ref"):
			var tr = (e["tram_ref"] as WeakRef).get_ref()
			if tr != null:
				var mp: Vector2 = tr.middle()
				S.ring(ci, mp, 34.0 + 2.0 * sin(at * 5.0), 3.0, Color(1.0, 0.3, 0.2, 0.95))
				S.glow(ci, mp, 52.0, Color(1.0, 0.2, 0.15, 0.4))
			continue
		if bool(e.get("demo", false)):
			if str(e.get("what", "")) == "":
				_demo_cell(ci, o2, px, py, -1, at)
			else:
				_mark_extra(ci, px, py, at)
			continue
		if bool(e.get("rail", false)):
			TramArt.blueprint(ci, sim, self, px, py, live, short)
		elif bool(e.get("bridge", false)):
			_ghost_bridge(ci, px, py, bridge_dir(px, py), Color(1.0, 0.35, 0.28) if short else Color(0.2, 0.75, 0.8))
		else:
			_blueprint(ci, px, py, int(e["k"]), live, short)
		var fee: int = int(e.get("fee", 0))
		if fee > 0:                          # a tree or rock that has to go first
			var rock: bool = fee >= ROCK_FEE
			var tag := Rect2(o2 + Vector2(CELL * 0.5 - 14.0, CELL * 0.5 - 8.0), Vector2(28.0, 16.0))
			S.rr(ci, tag, Color(0.85, 0.28, 0.12) if rock else Color(0.85, 0.5, 0.08), 7)
			ci.draw_set_transform(tag.position + Vector2(0, 12.5), 0.0, Vector2(0.4, 0.4))
			ci.draw_string(ThemeDB.fallback_font, Vector2.ZERO, "$%d" % sim.price("clear", fee), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x * 2.5, 30, Color(1, 1, 1))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ghost_bridge(ci: CanvasItem, x: int, y: int, axis: int, col: Color) -> void:
	var d := Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)
	BridgeArt.ghost(ci, sim.center(sim.idx(x, y)), axis, col, [_live(x - d.x, y - d.y), _live(x + d.x, y + d.y)])


## A planned road tile: a see-through ribbon that already joins its neighbours, so the plan reads like the finished road.
func _blueprint(ci: CanvasItem, x: int, y: int, k: int, alpha: float, short: bool) -> void:
	var base := Color(1.0, 0.3, 0.25) if short else (Color(0.2, 0.56, 1.0) if k == 1 else Color(1.0, 0.68, 0.12))
	var fill := Color(base.r, base.g, base.b, alpha)
	var edge := Color(1, 1, 1, minf(1.0, alpha + 0.2))
	var h: float = 13.0 if k == 1 else 14.5              # half width of the ribbon
	var c := Vector2((float(x) + 0.5) * CELL, (float(y) + 0.5) * CELL)
	var arm: float = CELL * 0.5 - h
	S.fill(ci, Rect2(c - Vector2(h, h), Vector2(h, h) * 2.0), fill)
	for d in 4:
		var dv: Vector2 = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)][d]
		var pv := Vector2(absf(dv.y), absf(dv.x))
		var a: Vector2 = c + dv * h
		var b: Vector2 = c + dv * (CELL * 0.5)
		if _live(x + int(dv.x), y + int(dv.y)):
			var tl := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - pv * h
			S.fill(ci, Rect2(tl, dv.abs() * arm + pv * h * 2.0), fill)
			for q in [-h, h - 1.6]:
				S.fill(ci, Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)) + pv * float(q), dv.abs() * arm + pv * 1.6), edge)
			var m0 := c + dv * 3.0                       # centre line towards the neighbour
			if k == 2:
				S.line(ci, m0, b, Color(1, 1, 1, edge.a), 2.6)
			else:
				S.line(ci, c + dv * 5.0, c + dv * 12.0, Color(1, 1, 1, edge.a * 0.9), 1.6)
				S.line(ci, c + dv * 16.0, b, Color(1, 1, 1, edge.a * 0.9), 1.6)
		else:
			var tl2 := a - pv * h - Vector2(maxf(dv.x, 0.0), maxf(dv.y, 0.0)) * 1.6
			S.fill(ci, Rect2(tl2, dv.abs() * 1.6 + pv * h * 2.0), edge)


## Demolition marks and works on one tile. stage -1 = planned (red hatching), 0 = waiting, 1 = being broken up, 2+ = rubble.
func _demo_cell(ci: CanvasItem, o: Vector2, x: int, y: int, stage: int, at: float) -> void:
	var r := Rect2(o, Vector2(CELL, CELL))
	var pulse: float = 0.5 + 0.5 * sin(at * 5.0)
	if stage <= 0:
		S.fill(ci, r, Color(1.0, 0.2, 0.15, (0.22 + 0.1 * pulse) if stage < 0 else 0.18))
		for k in 5:     # diagonal hazard hatching
			var a: float = float(k) * (CELL / 4.0)
			S.line(ci, o + Vector2(a, 0), o + Vector2(0, a), Color(1, 1, 1, 0.55), 1.6)
			S.line(ci, o + Vector2(CELL, a), o + Vector2(a, CELL), Color(1, 1, 1, 0.55), 1.6)
		S.fill(ci, r.grow(-1.0), Color(1.0, 0.3, 0.2, 0.9), false, 2.0)
		return
	var dust := Color(0.45, 0.44, 0.46)
	S.fill(ci, r, dust.darkened(0.25))
	for k in 7:        # cracked slabs and chunks
		var cx: float = o.x + 3.0 + Art.hash2(x, y, 800 + k) * (CELL - 8.0)
		var cy: float = o.y + 3.0 + Art.hash2(x, y, 820 + k) * (CELL - 8.0)
		S.fill(ci, Rect2(cx, cy, 5.0 + float(k % 3) * 2.0, 4.0 + float(k % 2) * 2.0), dust.lightened(0.15 * float(k % 3)))
	if stage == 1:
		for k in 3:
			var p0 := o + Vector2(4.0 + Art.hash2(x, y, 840 + k) * (CELL - 8.0), 4.0 + Art.hash2(x, y, 860 + k) * (CELL - 8.0))
			S.line(ci, p0, p0 + Vector2(9.0, 6.0 * (1.0 if k % 2 == 0 else -1.0)), Color(0.1, 0.1, 0.12), 1.4)
		S.fill(ci, r.grow(-1.0), Color(1.0, 0.8, 0.3, 0.35 + 0.2 * pulse), false, 2.0)


## A track, station or camera that is going to be taken away: a red frame and a little cross, the ground underneath stays.
func _mark_extra(ci: CanvasItem, x: int, y: int, at: float) -> void:
	var r := Rect2(x * CELL, y * CELL, CELL, CELL)
	S.fill(ci, r, Color(1.0, 0.2, 0.15, 0.16 + 0.08 * sin(at * 5.0)))
	S.fill(ci, r.grow(-1.0), Color(1.0, 0.3, 0.2, 0.9), false, 2.0)
	var c := r.get_center()
	S.dot(ci, c, 8.0, Color(1, 1, 1, 0.95))
	S.dot(ci, c, 6.8, Color(0.88, 0.2, 0.15))
	S.seg(ci, c + Vector2(-3, -3), c + Vector2(3, 3), Color.WHITE, 1.8)
	S.seg(ci, c + Vector2(-3, 3), c + Vector2(3, -3), Color.WHITE, 1.8)


## Rails being lifted. First the crane takes the two tracks off in one piece, then the sleepers and the ballast go and the soil is
## levelled. On a level crossing the road stays as it is: only the plates come out and the gap is filled with asphalt.
func _lift_cell(ci: CanvasItem, x: int, y: int, stage: int, since: float, at: float) -> void:
	var i: int = sim.idx(x, y)
	var o := Vector2(x, y) * CELL
	var c := o + Vector2(CELL, CELL) * 0.5
	if stage <= 0:
		S.fill(ci, Rect2(o, Vector2(CELL, CELL)).grow(-1.0), Color(1.0, 0.45, 0.2, 0.7), false, 1.6)
		return
	var up: float = smoothstep(0.0, 1.0, clampf(since / 1.1, 0.0, 1.0)) if stage == 1 else 1.0
	var ax: int = sim.rail_axis(i)
	if sim.road[i] > 0:
		var along: bool = ax == 0
		for off in [-7.6, 7.6]:                          # two strips of fresh asphalt where the tracks were
			var strip := Rect2(o.x, c.y + off - 7.3, CELL, 14.6) if along else Rect2(c.x + off - 7.3, o.y, 14.6, CELL)
			S.fill(ci, strip, Color(0.17, 0.17, 0.19))
			if stage == 2:
				S.fill(ci, strip.grow(-1.2), Color(0.115, 0.115, 0.13))
		if stage == 2:                                   # still steaming
			for k in 2:
				var ph: float = fposmod(at * 0.5 + k * 0.5, 1.0)
				S.dot(ci, c + Vector2(-8.0 + k * 15.0, 6.0 - ph * 20.0), 2.0 + ph * 3.5, Color(1, 1, 1, 0.16 * (1.0 - ph)))
	elif stage == 1:
		TramArt.works(ci, sim, self, x, y, false)
	else:
		var lv: float = clampf(since / 0.8, 0.0, 1.0)
		S.fill(ci, Rect2(o, Vector2(CELL, CELL)), Color(0.5, 0.48, 0.46).lerp(Color(0.46, 0.37, 0.25), lv))
		for k in 14:                                     # stones on the way out, then the first tufts of grass
			var q := o + Vector2(3.0 + Art.hash2(x, y, 600 + k) * (CELL - 6.0), 3.0 + Art.hash2(x, y, 620 + k) * (CELL - 6.0))
			if k < int(14.0 * (1.0 - lv)):
				S.dot(ci, q, 1.4, Color(0.68, 0.66, 0.62))
			else:
				S.dot(ci, q, 1.1, Color(0.4, 0.55, 0.26) if k % 2 == 0 else Color(0.36, 0.28, 0.18))
		for k in 2:
			S.fill(ci, Rect2(o.x if ax != 1 else o.x + 10.0 + k * 15.0, o.y + 10.0 + k * 15.0 if ax != 1 else o.y, CELL if ax != 1 else 1.8, 1.8 if ax != 1 else CELL), Color(0, 0, 0, 0.12))
	if stage == 1 and up < 1.0:                          # the panel of rails in the air
		var h: float = up * 26.0
		var a: float = 1.0 - clampf((up - 0.75) / 0.25, 0.0, 1.0)
		for s in ([[Vector2(-1, 0), Vector2(1, 0)]] if ax != 1 else [[Vector2(0, -1), Vector2(0, 1)]]):
			var side: Vector2 = Vector2(0, 1) if ax != 1 else Vector2(1, 0)
			for off in [-12.0, -3.2, 3.2, 12.0]:
				var p0: Vector2 = c + s[0] * 18.0 + side * off
				var p1: Vector2 = c + s[1] * 18.0 + side * off
				S.seg(ci, p0 + Vector2(4, 5) * up, p1 + Vector2(4, 5) * up, Color(0, 0, 0, 0.25 * a), 1.8)
				S.seg(ci, p0 - Vector2(0, h), p1 - Vector2(0, h), Color(0.3, 0.3, 0.33, a), 2.4)
				S.seg(ci, p0 - Vector2(0.3, h + 0.4), p1 - Vector2(0.3, h + 0.4), Color(0.85, 0.87, 0.9, a), 1.1)
			for e in [-1.0, 1.0]:
				S.line(ci, c + s[1] * 12.0 * e - Vector2(0, h), c - Vector2(0, h + 16.0), Color(0.1, 0.1, 0.12, a), 0.9)


func _dirt(ci: CanvasItem, o: Vector2, x: int, y: int) -> void:
	var r := Rect2(o, Vector2(CELL, CELL))
	var dirt := Color(0.47, 0.36, 0.24)
	S.fill(ci, r, dirt)
	var horiz := _horizontal(x, y)
	# raised berms on both sides, compacted tyre tracks in the middle
	for sgn in [0, 1]:
		if horiz:
			S.fill(ci, Rect2(o.x, o.y + (0.0 if sgn == 0 else CELL - 5.0), CELL, 5.0), dirt.lightened(0.12))
			S.fill(ci, Rect2(o.x, o.y + (4.0 if sgn == 0 else CELL - 6.0), CELL, 1.6), Color(0, 0, 0, 0.18))
		else:
			S.fill(ci, Rect2(o.x + (0.0 if sgn == 0 else CELL - 5.0), o.y, 5.0, CELL), dirt.lightened(0.12))
			S.fill(ci, Rect2(o.x + (4.0 if sgn == 0 else CELL - 6.0), o.y, 1.6, CELL), Color(0, 0, 0, 0.18))
	for k in 2:
		var off: float = 12.0 + float(k) * 14.0
		if horiz:
			S.line(ci, o + Vector2(0, off), o + Vector2(CELL, off), dirt.darkened(0.25), 2.0)
		else:
			S.line(ci, o + Vector2(off, 0), o + Vector2(off, CELL), dirt.darkened(0.25), 2.0)
	for k in 9:
		var p := o + Vector2(3.0 + Art.hash2(x, y, 600 + k) * (CELL - 6.0), 3.0 + Art.hash2(x, y, 620 + k) * (CELL - 6.0))
		S.dot(ci, p, 0.9 + Art.hash2(x, y, 640 + k) * 0.9, dirt.lightened(0.25) if k % 2 == 0 else dirt.darkened(0.35))


func _fresh(ci: CanvasItem, o: Vector2, x: int, y: int, k: int, at: float) -> void:
	var r := Rect2(o, Vector2(CELL, CELL))
	S.fill(ci, r, Color(0.065, 0.065, 0.08) if k == 1 else Color(0.05, 0.05, 0.065))
	S.fill(ci, Rect2(o + Vector2(0, 0), Vector2(CELL, CELL * 0.35)), Color(1, 1, 1, 0.04))
	for q in 3:
		var yy: float = o.y + 6.0 + float(q) * 12.0
		S.line(ci, Vector2(o.x + 2, yy), Vector2(o.x + CELL - 2, yy + 1.5), Color(0.3, 0.3, 0.4, 0.15), 1.0)
	S.fill(ci, r.grow(-1.0), Color(1.0, 0.4, 0.1, 0.07 + 0.03 * sin(at * 3.0 + float(x))), false, 2.0)   # heat glow
	for q in 2:
		var ph: float = fposmod(at * 0.45 + Art.hash2(x, y, 650 + q) * 3.0, 1.0)
		var p := o + Vector2(10.0 + float(q) * 16.0 + sin(ph * 6.0) * 2.0, CELL - 6.0 - ph * 22.0)
		S.dot(ci, p, 2.0 + ph * 3.5, Color(1, 1, 1, 0.16 * (1.0 - ph)))


## Signals / roundabouts being fitted: cones round the junction, a technician's pickup, the post or ring growing, welding sparks.
func draw_fixtures(ci: CanvasItem, at: float) -> void:
	for f in leaving:
		Show.draw(ci, sim, f, at)
	for f in fixtures:
		if int(f["c"]) >= 4:
			Show.draw(ci, sim, f, at)
			var pr: float = Show.progress(f)
			if pr >= 0.0:
				var b := Rect2(int(f["x"]) * CELL + 3, int(f["y"]) * CELL + CELL + 3.0, CELL - 6, 4.0)
				S.fill(ci, b, Color(0, 0, 0, 0.55))
				S.fill(ci, Rect2(b.position + Vector2(0.5, 0.5), Vector2((b.size.x - 1.0) * pr, 3.0)), Color(0.4, 0.9, 0.5) if int(f["c"]) < 14 else Color(1.0, 0.62, 0.25))
			continue
		var o := Vector2(int(f["x"]) * CELL, int(f["y"]) * CELL)
		var cp := o + Vector2(CELL * 0.5, CELL * 0.5)
		var p: float = clampf(float(f["t"]) / float(f["dur"]), 0.0, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(at * 8.0)
		S.fill(ci, Rect2(o, Vector2(CELL, CELL)).grow(-1.0), Color(1.0, 0.7, 0.2, 0.16 + 0.1 * pulse))
		S.fill(ci, Rect2(o, Vector2(CELL, CELL)).grow(-1.0), Color(1.0, 0.7, 0.2, 0.9), false, 2.0)
		if int(f["c"]) == 2:
			ci.draw_arc(cp, 12.0, -PI * 0.5, -PI * 0.5 + TAU * p, 28, Color(0.95, 0.95, 1.0, 0.95), 3.0)
			S.dot(ci, cp, 5.0 * p, Color(0.3, 0.6, 0.3, 0.9))
		else:
			var h: float = 15.0 * clampf(p / 0.6, 0.0, 1.0)
			S.fill(ci, Rect2(cp.x + 9.0, cp.y - h + 6.0, 3.0, h), Color(0.18, 0.18, 0.2))
			if p > 0.6:
				var bx := Rect2(cp.x + 6.0, cp.y - 13.0, 9.0, 14.0)
				S.fill(ci, bx, Color(0.08, 0.08, 0.1))
				var ph: int = int(at * 3.0) % 3
				for k in 3:
					S.dot(ci, Vector2(bx.position.x + 4.5, bx.position.y + 3.0 + float(k) * 4.0), 1.6,
						[Color(1, 0.2, 0.2), Color(1, 0.8, 0.2), Color(0.3, 1, 0.4)][k] if k == ph else Color(0.25, 0.25, 0.28))
		CArt.cone(ci, o + Vector2(2, CELL - 2))
		CArt.cone(ci, o + Vector2(CELL - 2, 2))
		CArt.pickup(ci, o + Vector2(CELL * 0.5 - 6.0, CELL - 6.0), 0.0, at)
		var bar := Rect2(o.x + 3, o.y - 7.0, CELL - 6, 4.0)
		S.fill(ci, bar, Color(0, 0, 0, 0.55))
		S.fill(ci, Rect2(bar.position + Vector2(0.5, 0.5), Vector2((bar.size.x - 1.0) * p, bar.size.y - 1.0)), Color(0.4, 0.9, 0.5))


## Garages under construction: fenced site, concrete slab, the building rising behind scaffolding, a tower crane, a material truck.
func draw_sites(ci: CanvasItem, at: float, font: Font) -> void:
	for st in sites:
		var x0: float = float(st["x"]) * CELL
		var y0: float = float(st["y"]) * CELL
		var w: float = CELL * 2.0
		var p: float = clampf(float(st["t"]) / float(st["dur"]), 0.0, 1.0)
		var type: int = int(st["type"])
		if bool(st.get("demo", false)):
			_draw_demo_site(ci, st, at, font, x0, y0, w, p, type)
			continue
		var r := Rect2(x0 + 1, y0 + 1, w - 4, w - 4)
		if not (st["rocks"] as Array).is_empty():
			_draw_rock_site(ci, st, at, x0, y0, w)
			continue
		# ground: dug earth, then the concrete slab with rebar
		S.fill(ci, r, Color(0.47, 0.36, 0.24))
		var slab_p: float = clampf(p / 0.22, 0.0, 1.0)
		if slab_p > 0.0:
			S.fill(ci, Rect2(r.position + Vector2(4, 4), (r.size - Vector2(8, 8)) * Vector2(slab_p, 1.0)), Color(0.66, 0.67, 0.7))
			if slab_p < 1.0:
				for k in 6:
					S.line(ci, r.position + Vector2(6 + k * 11, 6), r.position + Vector2(6 + k * 11, r.size.y - 6), Color(0.3, 0.3, 0.34), 1.0)
		# the garage rises (anchored at its base)
		if p > 0.2:
			var g: float = clampf((p - 0.2) / 0.8, 0.0, 1.0)
			var hgt: float = lerpf(0.16, 1.0, g)
			Pics.garage(ci, Vector2(x0, y0 + w), type, hgt)
			S.fill(ci, Rect2(x0 + 1, y0 + w - 4 - (w - 8) * hgt, w - 4, (w - 8) * hgt + 2), Color(1.0, 0.9, 0.6, 0.12 * (1.0 - g)))
			if g < 0.92:      # scaffolding in front of the walls
				var top: float = y0 + w - 4 - (w - 8) * hgt
				for k in 5:
					var sx: float = x0 + 4.0 + float(k) * (w - 12.0) / 4.0
					S.line(ci, Vector2(sx, y0 + w - 4), Vector2(sx, top), Color(0.55, 0.45, 0.3, 0.9), 2.0)
				for k in 3:
					var sy: float = y0 + w - 8.0 - float(k) * (w - 12.0) / 2.0 * hgt
					S.line(ci, Vector2(x0 + 4, sy), Vector2(x0 + w - 8, sy), Color(0.62, 0.5, 0.32, 0.9), 2.4)
		# safety fence with posts and hazard stripes
		var fc := Color(1.0, 0.55, 0.1, 0.95)
		S.dashes(ci, Vector2(x0 - 2, y0 - 2), Vector2(x0 + w + 1, y0 - 2), fc, 2.0, 7.0)
		S.dashes(ci, Vector2(x0 - 2, y0 + w + 1), Vector2(x0 + w + 1, y0 + w + 1), fc, 2.0, 7.0)
		S.dashes(ci, Vector2(x0 - 2, y0 - 2), Vector2(x0 - 2, y0 + w + 1), fc, 2.0, 7.0)
		S.dashes(ci, Vector2(x0 + w + 1, y0 - 2), Vector2(x0 + w + 1, y0 + w + 1), fc, 2.0, 7.0)
		for cp in [Vector2(x0 - 4, y0 - 4), Vector2(x0 + w + 3, y0 - 4), Vector2(x0 - 4, y0 + w + 3), Vector2(x0 + w + 3, y0 + w + 3)]:
			CArt.cone(ci, cp)
		# tower crane beside the site: mast base, swinging jib, hanging load
		var spots: Array = _site_sides(st)
		var base := Vector2(x0 + w + 12.0, y0 + 10.0)
		if not spots.has(0):
			base.x = x0 - 12.0 if spots.has(2) else x0 + w - 6.0
		S.fill(ci, Rect2(base - Vector2(5, 5), Vector2(10, 10)), Color(0.98, 0.78, 0.1))
		S.fill(ci, Rect2(base - Vector2(5, 5), Vector2(10, 10)), Color(0.35, 0.25, 0.05), false, 1.5)
		var jib: float = PI * 0.5 + sin(at * 0.7 + x0) * 0.9
		var tip: Vector2 = base + Vector2.from_angle(jib) * 56.0
		S.line(ci, base - Vector2.from_angle(jib) * 14.0, tip, Color(0.3, 0.24, 0.06), 4.0)
		S.line(ci, base - Vector2.from_angle(jib) * 14.0, tip, Color(0.98, 0.78, 0.1), 2.4)
		S.dot(ci, base - Vector2.from_angle(jib) * 14.0, 3.5, Color(0.4, 0.4, 0.44))     # counterweight
		S.dot(ci, base, 3.0, Color(0.2, 0.2, 0.24))
		S.line(ci, tip, tip + Vector2(0, 6), Color(0.1, 0.1, 0.12), 1.0)
		S.fill(ci, Rect2(tip + Vector2(-3, 5), Vector2(6, 3)), Color(0.5, 0.52, 0.58))
		# material truck parked beside the fence until the walls are up
		if p < 0.85 and not spots.is_empty():
			var park: int = 1 if spots.has(1) else int(spots[spots.size() - 1])
			CArt.flatbed(ci, _side_pos(park, x0, y0, w), 0.0 if park % 2 == 1 else PI * 0.5, at, 0 if p < 0.5 else 1)
		# progress bar above the site
		var bar := Rect2(x0 + 2, y0 - 12.0, w - 4, 6.0)
		S.fill(ci, bar, Color(0, 0, 0, 0.55))
		S.fill(ci, Rect2(bar.position + Vector2(1, 1), Vector2((bar.size.x - 2.0) * p, bar.size.y - 2.0)), Color(0.4, 0.9, 0.5))
		S.fill(ci, bar, Color(1, 1, 1, 0.8), false, 1.0)
		# what was ordered on top: extra bays and turbo levels
		var bx: float = x0 + 10.0
		for q in [["bay", int(st["bays"]) - 1], ["turbo", int(st["turbo"])]]:
			for _k in int(q[1]):
				S.dot(ci, Vector2(bx, y0 + w + 10.0), 7.5, Color(0.12, 0.15, 0.22, 0.95))
				S.icon(ci, q[0], Vector2(bx, y0 + w + 10.0), 5.0)
				bx += 17.0


## Before anything can be built on a rocky spot a breaker smashes the rocks one by one (the rocks themselves are part of the map).
func _draw_rock_site(ci: CanvasItem, st: Dictionary, at: float, x0: float, y0: float, w: float) -> void:
	var fc := Color(1.0, 0.55, 0.1, 0.95)
	S.dashes(ci, Vector2(x0, y0), Vector2(x0 + w, y0), fc, 2.0, 7.0)
	S.dashes(ci, Vector2(x0, y0 + w), Vector2(x0 + w, y0 + w), fc, 2.0, 7.0)
	S.dashes(ci, Vector2(x0, y0), Vector2(x0, y0 + w), fc, 2.0, 7.0)
	S.dashes(ci, Vector2(x0 + w, y0), Vector2(x0 + w, y0 + w), fc, 2.0, 7.0)
	var c := _centre(st["rocks"][0])
	var left: bool = c.x < x0 + w * 0.5
	CArt.breaker(ci, c + Vector2(-34.0 if left else 34.0, 4.0), 0.0 if left else PI, at, true)
	var bar := Rect2(x0 + 2, y0 - 12.0, w - 4, 6.0)
	S.fill(ci, bar, Color(0, 0, 0, 0.55))
	S.fill(ci, Rect2(bar.position + Vector2(1, 1), Vector2((bar.size.x - 2.0) * clampf(float(st["dig"]) / ROCK_TIME, 0.0, 1.0), bar.size.y - 2.0)), Color(0.98, 0.7, 0.25))
	S.fill(ci, bar, Color(1, 1, 1, 0.8), false, 1.0)


## The sides of a 2x2 site where a machine can stand (0 right, 1 below, 2 left, 3 above): not in water, not on a building.
func _site_sides(st: Dictionary) -> Array:
	if st.has("sides"):
		return st["sides"]
	var x: int = int(st["x"])
	var y: int = int(st["y"])
	var out: Array = []
	for k in 4:
		var cells: Array = [[Vector2i(x + 2, y), Vector2i(x + 2, y + 1)], [Vector2i(x, y + 2), Vector2i(x + 1, y + 2)],
			[Vector2i(x - 1, y), Vector2i(x - 1, y + 1)], [Vector2i(x, y - 1), Vector2i(x + 1, y - 1)]][k]
		var ok := true
		for c in cells:
			if c.x < 0 or c.y < 0 or c.x >= COLS or c.y >= ROWS or site_cells.has(key_of(c.x, c.y)):
				ok = false
				break
			var i: int = c.y * COLS + c.x
			if sim.bld[i] >= 0 or sim.terrain[i] != 0 and sim.road[i] == 0:
				ok = false
		if ok:
			out.append(k)
	st["sides"] = out
	return out


func _side_pos(side: int, x0: float, y0: float, w: float) -> Vector2:
	return Vector2(x0, y0) + Vector2(w * 0.5, w * 0.5) + Vector2.from_angle(PI * 0.5 * side) * (w * 0.5 + 20.0)


## A garage being torn down: the walls come down behind the fence, a breaker and a dump truck work, rubble is left and carted away.
func _draw_demo_site(ci: CanvasItem, st: Dictionary, at: float, font: Font, x0: float, y0: float, w: float, p: float, type: int) -> void:
	var spots: Array = _site_sides(st)
	var stand: int = 0 if spots.has(0) or not spots.has(2) else 2
	var r := Rect2(x0 + 1, y0 + 1, w - 4, w - 4)
	S.fill(ci, r, Color(0.47, 0.36, 0.24))
	var slab_left: float = 1.0 - clampf((p - 0.68) / 0.32, 0.0, 1.0)
	S.fill(ci, Rect2(r.position + Vector2(4, 4), (r.size - Vector2(8, 8)) * Vector2(slab_left, 1.0)), Color(0.55, 0.56, 0.6))
	var down: float = clampf(p / 0.66, 0.0, 1.0)
	var roof: Color = D.TYPES[type]["color"]
	for k in 34:        # rubble gathers where the walls came down, and is carted away with the slab
		var hx: float = Art.hash2(int(x0), int(y0), 700 + k)
		var from_side: float = 1.0 - hx if stand == 0 else hx
		if down < 0.12 + from_side * 0.7 or slab_left < float(k) / 34.0:
			continue
		var rx: float = x0 + 5.0 + hx * (w - 18.0)
		var ry: float = y0 + 12.0 + Art.hash2(int(x0), int(y0), 740 + k) * (w - 24.0)
		var sz := Vector2(4.0 + float(k % 4) * 1.8, 3.0 + float(k % 3) * 1.6)
		var rc: Color = [Color(0.6, 0.6, 0.62), Color(0.5, 0.5, 0.53), Color(0.62, 0.38, 0.28), roof.darkened(0.15)][k % 4]
		S.fill(ci, Rect2(Vector2(rx + 1.2, ry + 1.6), sz), Color(0, 0, 0, 0.25))
		S.fill(ci, Rect2(Vector2(rx, ry), sz), rc)
	if down < 1.0:
		Pics.garage_ruin(ci, Vector2(x0, y0 + w), type, down, 1.0 if stand == 0 else -1.0)
		var dust: float = x0 + w * (1.0 - down if stand == 0 else down)
		for k in 5:
			var ph: float = fposmod(at * 0.9 + k * 0.2, 1.0)
			S.dot(ci, Vector2(dust + sin(k * 2.4) * 12.0, y0 + w * (0.25 + 0.16 * k) - ph * 12.0), 5.0 + ph * 9.0, Color(0.78, 0.72, 0.64, 0.38 * (1.0 - ph) * minf(1.0, p * 12.0)))
	var fc := Color(1.0, 0.25, 0.15, 0.95)
	S.dashes(ci, Vector2(x0 - 2, y0 - 2), Vector2(x0 + w + 1, y0 - 2), fc, 2.0, 7.0)
	S.dashes(ci, Vector2(x0 - 2, y0 + w + 1), Vector2(x0 + w + 1, y0 + w + 1), fc, 2.0, 7.0)
	S.dashes(ci, Vector2(x0 - 2, y0 - 2), Vector2(x0 - 2, y0 + w + 1), fc, 2.0, 7.0)
	S.dashes(ci, Vector2(x0 + w + 1, y0 - 2), Vector2(x0 + w + 1, y0 + w + 1), fc, 2.0, 7.0)
	for cp in [Vector2(x0 - 4, y0 - 4), Vector2(x0 + w + 3, y0 - 4), Vector2(x0 - 4, y0 + w + 3), Vector2(x0 + w + 3, y0 + w + 3)]:
		CArt.cone(ci, cp)
	if p < 0.9:
		var bp := _side_pos(stand, x0, y0, w)
		if not spots.has(stand):              # no room beside it: the machine works its way in from the edge
			bp.x -= 42.0 * down + 10.0
		if spots.has(stand) or down > 0.35:
			CArt.breaker(ci, bp, PI if stand == 0 else 0.0, at, p < 0.65)
	for park in [1, 3, 2, 0]:
		if p > 0.5 and park != stand and spots.has(park):
			CArt.flatbed(ci, _side_pos(park, x0, y0, w), 0.0 if park % 2 == 1 else PI * 0.5, at, 2)
			break
	var bar := Rect2(x0 + 2, y0 - 12.0, w - 4, 6.0)
	S.fill(ci, bar, Color(0, 0, 0, 0.55))
	S.fill(ci, Rect2(bar.position + Vector2(1, 1), Vector2((bar.size.x - 2.0) * p, bar.size.y - 2.0)), Color(0.95, 0.45, 0.3))
	S.fill(ci, bar, Color(1, 1, 1, 0.8), false, 1.0)


func draw_vehicles(ci: CanvasItem, at: float) -> void:
	for job in jobs:
		var ds: int = int(job["dstate"])
		if ds == 1 or ds == 2:
			var dg: Array = job["dig"]
			var di: int = mini(int(job["dig_i"]), dg.size() - 1)
			var rock: bool = str(dg[di]["kind"]) == "rock"
			var working: bool = ds == 1 and float(job["dwork"]) > 0.0
			if rock:
				CArt.breaker(ci, job["dpos"], float(job["dang"]), at, working)
			else:
				CArt.excavator(ci, job["dpos"], float(job["dang"]), at, working)
			if ds == 1:
				CArt.cone(ci, (job["pts"][int(dg[di]["ri"])] as Vector2) + Vector2(-17, 17))
		# cones at both ends while the crew is on site
		var a: Vector2 = job["ca"]
		var b: Vector2 = job["cb"]
		CArt.cone(ci, a + Vector2(-15, 15))
		CArt.cone(ci, b + Vector2(15, 15))
		# draw back-to-front: roller, paver, dozer (the dozer leads, so it ends up on top)
		var ups: Array = job["u"]
		for q in [2, 1, 0]:
			var u: float = float(ups[q])
			if u < -float(job["la"]) or u > float(job["ltot"]) + float(job["lx"]):
				continue
			var pos := _path_pos(job, u)
			var ang := _path_ang(job, u)
			if bool(job.get("lift", false)):
				match q:
					0:
						CArt.crane(ci, pos, ang, at)
					1:
						CArt.flatbed(ci, pos, ang, at, 1 if u > float(job["wa"]) + 20.0 else 3)      # takes the rails along
					_:
						CArt.dozer(ci, pos, ang, at)
				continue
			if bool(job.get("demo", false)):
				match q:
					0:
						CArt.breaker(ci, pos, ang, at, true)
					1:
						CArt.dozer(ci, pos, ang, at)
					_:
						CArt.flatbed(ci, pos, ang, at, 2)       # carts the rubble away
				continue
			if bool(job.get("rail", false)):
				match q:
					0:
						CArt.dozer(ci, pos, ang, at)
					1:
						CArt.flatbed(ci, pos, ang, at, 1)       # the rails
					_:
						CArt.crane(ci, pos, ang, at)
				continue
			if bool(job.get("bridge", false)):
				match q:
					0:
						CArt.crane(ci, pos, ang, at)
					1:
						CArt.flatbed(ci, pos, ang, at, 0)       # planks
					_:
						CArt.flatbed(ci, pos, ang, at, 1)       # steel beams
				continue
			match q:
				0:
					CArt.dozer(ci, pos, ang, at)
				1:
					CArt.paver(ci, pos, ang, at)
				_:
					CArt.roller(ci, pos, ang, at)
	for p in parts:
		var f: float = float(p["age"]) / float(p["life"])
		var col: Color = p["col"]
		S.dot(ci, p["pos"], float(p["r"]) * (0.8 + f * 1.4), Color(col.r, col.g, col.b, col.a * (1.0 - f)))
