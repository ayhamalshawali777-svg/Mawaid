extends RefCounted
## The skill tree: permanent upgrades bought with the coins earned at the end of every stage (win or lose).
## Pure data and rules (no UI, no save access) so the tree, the stages and the tests all agree.
##
## Five branches grow from the Garage HQ in the middle: Traffic, Economy, Garages, Crews and Luck.
## A node has several levels; every level costs more than the one before, and deeper nodes cost more than shallow ones.
## A node unlocks once ALL of its `req` nodes have at least one level.

const BRANCHES := [
	{"key": "traffic", "color": Color(0.36, 0.64, 1.0), "icon": "signal"},
	{"key": "economy", "color": Color(1.0, 0.8, 0.28), "icon": "coin"},
	{"key": "garages", "color": Color(0.38, 0.86, 0.5), "icon": "garage"},
	{"key": "crews", "color": Color(1.0, 0.58, 0.25), "icon": "gear"},
	{"key": "luck", "color": Color(0.78, 0.5, 1.0), "icon": "star"},
]

const TIER_COST := [20, 35, 60, 95, 140]          # price of the first level at depth 1..5
const LEVEL_MULT := [1.0, 1.4, 1.9, 2.6, 3.5]      # every further level costs more

## x, y: place in the picture (x in node widths, y in rows, the HQ is at 0,0). unit: how the value is written.
## per: the value of ONE level (percent points / pieces / seconds / dollars).
const NODES := {
	# ---------------------------------------------------------------- traffic
	"t_pat": {"br": 0, "icon": "clock", "tier": 1, "max": 5, "per": 4.0, "unit": "pct", "x": -5.2, "y": 1.0, "req": []},
	"t_green": {"br": 0, "icon": "signal", "tier": 2, "max": 3, "per": 0.3, "unit": "sec", "x": -5.8, "y": 2.0, "req": ["t_pat"]},
	"t_safe": {"br": 0, "icon": "crash", "tier": 2, "max": 5, "per": 5.0, "unit": "pct", "x": -4.6, "y": 2.0, "req": ["t_pat"]},
	"t_calm": {"br": 0, "icon": "house", "tier": 3, "max": 4, "per": 3.0, "unit": "pct", "x": -5.8, "y": 3.0, "req": ["t_green"]},
	"t_ins": {"br": 0, "icon": "check", "tier": 3, "max": 3, "per": 1.0, "unit": "num", "x": -4.6, "y": 3.0, "req": ["t_safe"]},
	"t_fuse": {"br": 0, "icon": "angry", "tier": 5, "max": 2, "per": 1.0, "unit": "num", "x": -5.2, "y": 4.2, "req": ["t_calm", "t_ins"]},
	# ---------------------------------------------------------------- economy
	"e_cash": {"br": 1, "icon": "coin", "tier": 1, "max": 5, "per": 30.0, "unit": "usd", "x": -3.2, "y": 1.0, "req": []},
	"e_pay": {"br": 1, "icon": "vip", "tier": 1, "max": 5, "per": 3.0, "unit": "pct", "x": -2.0, "y": 1.0, "req": []},
	"e_road": {"br": 1, "icon": "road", "tier": 2, "max": 4, "per": 8.0, "unit": "pct", "x": -3.2, "y": 2.0, "req": ["e_cash"]},
	"e_coin": {"br": 1, "icon": "star", "tier": 2, "max": 5, "per": 5.0, "unit": "pct", "x": -2.0, "y": 2.0, "req": ["e_pay"]},
	"e_clear": {"br": 1, "icon": "erase", "tier": 3, "max": 4, "per": 10.0, "unit": "pct", "x": -3.2, "y": 3.0, "req": ["e_road"]},
	"e_bridge": {"br": 1, "icon": "bridge", "tier": 3, "max": 4, "per": 8.0, "unit": "pct", "x": -2.6, "y": 4.0, "req": ["e_road"]},
	"e_int": {"br": 1, "icon": "combo", "tier": 4, "max": 4, "per": 6.0, "unit": "min", "x": -2.0, "y": 3.0, "req": ["e_coin"]},
	# ---------------------------------------------------------------- garages
	"g_speed": {"br": 2, "icon": "bolt", "tier": 1, "max": 5, "per": 4.0, "unit": "pct", "x": 0.0, "y": 1.0, "req": []},
	"g_lot": {"br": 2, "icon": "car", "tier": 2, "max": 2, "per": 1.0, "unit": "num", "x": -0.6, "y": 2.0, "req": ["g_speed"]},
	"g_gdisc": {"br": 2, "icon": "t1", "tier": 2, "max": 4, "per": 5.0, "unit": "pct", "x": 0.6, "y": 2.0, "req": ["g_speed"]},
	"g_bay": {"br": 2, "icon": "bay", "tier": 3, "max": 4, "per": 8.0, "unit": "pct", "x": -0.6, "y": 3.0, "req": ["g_lot"]},
	"g_turbo": {"br": 2, "icon": "turbo", "tier": 4, "max": 4, "per": 8.0, "unit": "pct", "x": -0.6, "y": 4.0, "req": ["g_bay"]},
	"g_grant": {"br": 2, "icon": "garage", "tier": 4, "max": 2, "per": 1.0, "unit": "num", "x": 0.6, "y": 3.2, "req": ["g_gdisc"]},
	# ---------------------------------------------------------------- crews
	"b_crew": {"br": 3, "icon": "play", "tier": 1, "max": 5, "per": 6.0, "unit": "pct", "x": 3.2, "y": 1.0, "req": []},
	"b_road": {"br": 3, "icon": "road", "tier": 2, "max": 5, "per": 2.0, "unit": "num", "x": 2.6, "y": 2.0, "req": ["b_crew"]},
	"b_clear": {"br": 3, "icon": "erase", "tier": 2, "max": 4, "per": 1.0, "unit": "num", "x": 3.8, "y": 2.0, "req": ["b_crew"]},
	"b_sig": {"br": 3, "icon": "signal", "tier": 3, "max": 4, "per": 1.0, "unit": "num", "x": 2.6, "y": 3.0, "req": ["b_road"]},
	"b_bridge": {"br": 3, "icon": "bridge", "tier": 3, "max": 3, "per": 1.0, "unit": "num", "x": 3.8, "y": 3.0, "req": ["b_clear"]},
	"b_round": {"br": 3, "icon": "round", "tier": 4, "max": 3, "per": 1.0, "unit": "num", "x": 2.6, "y": 4.0, "req": ["b_sig"]},
	# ---------------------------------------------------------------- luck (perk cards appear from stage 7 on)
	"p_luck": {"br": 4, "icon": "party", "tier": 1, "max": 5, "per": 15.0, "unit": "pct", "x": 5.8, "y": 1.0, "req": []},
	"p_boost": {"br": 4, "icon": "flag", "tier": 2, "max": 4, "per": 5.0, "unit": "pct", "x": 5.2, "y": 2.0, "req": ["p_luck"]},
	"p_freq": {"br": 4, "icon": "moon", "tier": 2, "max": 4, "per": 6.0, "unit": "pct", "x": 6.4, "y": 2.0, "req": ["p_luck"]},
	"p_choice": {"br": 4, "icon": "vip", "tier": 5, "max": 1, "per": 1.0, "unit": "num", "x": 5.8, "y": 3.2, "req": ["p_boost", "p_freq"]},
}

## Draw / save order (stable).
const ORDER := ["t_pat", "t_green", "t_safe", "t_calm", "t_ins", "t_fuse",
	"e_cash", "e_pay", "e_road", "e_coin", "e_clear", "e_bridge", "e_int",
	"g_speed", "g_lot", "g_gdisc", "g_bay", "g_turbo", "g_grant",
	"b_crew", "b_road", "b_clear", "b_sig", "b_bridge", "b_round",
	"p_luck", "p_boost", "p_freq", "p_choice"]


static func has(id: String) -> bool:
	return NODES.has(id)


static func max_level(id: String) -> int:
	return int(NODES[id]["max"])


## Price of the NEXT level for a node that is at level `cur` (0 = not bought yet). Rounded to 5.
static func cost(id: String, cur: int) -> int:
	var n: Dictionary = NODES[id]
	var base: float = float(TIER_COST[clampi(int(n["tier"]) - 1, 0, TIER_COST.size() - 1)])
	var raw: float = base * float(LEVEL_MULT[clampi(cur, 0, LEVEL_MULT.size() - 1)])
	return int(round(raw / 5.0)) * 5


## Every coin needed to buy the whole tree.
static func total_cost() -> int:
	var sum := 0
	for id in ORDER:
		for l in max_level(id):
			sum += cost(id, l)
	return sum


## Is the node open for buying, i.e. do all the nodes before it have a level?
static func unlocked(id: String, levels: Dictionary) -> bool:
	for r in NODES[id]["req"]:
		if int(levels.get(r, 0)) < 1:
			return false
	return true


## The effect of `lvl` levels as a number (percent points, pieces, seconds or dollars).
static func amount(id: String, lvl: int) -> float:
	return float(NODES[id]["per"]) * float(lvl)


## The effect written for the player: "+12%", "+2", "+0.6 s", "+$90", "+$12/min".
static func amount_text(id: String, lvl: int) -> String:
	var v: float = amount(id, lvl)
	match str(NODES[id]["unit"]):
		"pct":
			return "+%d%%" % int(round(v))
		"sec":
			return "+%.1f s" % v
		"usd":
			return "+$%d" % int(round(v))
		"min":
			return "+$%d/min" % int(round(v))
	return "+%d" % int(round(v))


## Number of levels bought in the whole tree and the most possible.
static func progress(levels: Dictionary) -> Vector2i:
	var have := 0
	var most := 0
	for id in ORDER:
		have += clampi(int(levels.get(id, 0)), 0, max_level(id))
		most += max_level(id)
	return Vector2i(have, most)


# ------------------------------------------------------------------ coins earned at the end of a stage
## What a finished stage pays. Needs the sim's final numbers and the stage dictionary.
## Returns {total, time, stars, served, quality, scale, bonus} (the parts are coins; `scale` and `bonus` are factors).
static func coins_for(sim, stage: Dictionary, levels: Dictionary) -> Dictionary:
	var time_c: int = clampi(int(sim.time / 20.0), 0, 25)                  # 1 coin per 20 s on the clock
	var star_c: int = [0, 6, 12, 20][clampi(sim.stars(), 0, 3)]
	var served_c: int = clampi(int(sim.served / 6), 0, 15)
	var qual_c: int = maxi(0, 8 - sim.accidents * 3 - sim.angry)           # clean driving
	var sid: int = int(stage["level"]) if stage.has("level") else absi(int(stage.get("id", 1)))
	var scale: float = 1.0 + 0.035 * float(sid)                            # later stages pay more
	var bonus: float = 1.0 + amount("e_coin", int(levels.get("e_coin", 0))) / 100.0
	var raw: float = float(time_c + star_c + served_c + qual_c)
	var total: int = maxi(1, int(round(raw * scale * bonus)))
	return {"total": total, "time": time_c, "stars": star_c, "served": served_c, "quality": qual_c, "scale": scale, "bonus": bonus}
