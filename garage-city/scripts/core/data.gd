extends RefCounted
## Static game data: grid constants, service types, stage definitions.

const COLS := 32
const ROWS := 16
const CELL := 38

# Service types -------------------------------------------------------------
const T_REPAIR := 0
const T_FUEL := 1
const T_CHARGE := 2
const T_BODY := 3
const T_WASH := 4
const T_ER := 5

const TYPES := [
	{"name": "Repair", "short": "R", "color": Color(0.31, 0.55, 1.0), "time": 6.0, "pay": 12, "cost": 110},
	{"name": "Fuel", "short": "F", "color": Color(1.0, 0.64, 0.23), "time": 3.5, "pay": 8, "cost": 90},
	{"name": "Charge", "short": "C", "color": Color(0.24, 0.81, 0.48), "time": 9.0, "pay": 18, "cost": 130},
	{"name": "Body", "short": "B", "color": Color(0.94, 0.36, 0.36), "time": 12.0, "pay": 28, "cost": 150},
	{"name": "Wash", "short": "W", "color": Color(0.24, 0.78, 0.85), "time": 4.5, "pay": 11, "cost": 100},
	{"name": "Emergency", "short": "+", "color": Color(0.96, 0.96, 0.98), "time": 5.0, "pay": 40, "cost": 160},
]

# Tool ids ------------------------------------------------------------------
# "road", "avenue", "signal", "round", "bridge", "erase", "bay", "turbo", "g0".."g5"
const TOOL_INFO := {
	"road": {"name": "Road", "cost": 2},
	"avenue": {"name": "Avenue", "cost": 5},
	"signal": {"name": "Signal", "cost": 25},
	"round": {"name": "Roundabt", "cost": 50},
	"bridge": {"name": "Bridge", "cost": 60},
	"erase": {"name": "Erase", "cost": 0},
	"bay": {"name": "+Bay", "cost": 70},
	"turbo": {"name": "Turbo", "cost": 80},
}

const BAY_COST := [70, 110, 160]
const TURBO_COST := [80, 120, 160]
const MAX_BAYS := 4
const MAX_TURBO := 3

const STAGES := [
	{
		"id": 1, "name": "Quiet District",
		"tip": "Cars appear at houses and need a garage of the SAME colour.\nDrag to draw roads from each house to the blue Repair garage.\nYellow triangles mark junctions where cars can CRASH - keep them simple.\nKeep cars moving - patient drivers don't last forever!",
		"duration": 240, "goal": 32, "max_acc": 4, "max_angry": 8, "max_cars": 40,
		"money": 150, "weather": "clear", "events": false, "rush": false, "spawn": 22.0,
		"types": [0], "weights": {0: 1},
		"tools": ["road", "erase"],
		"houses": [[3, 3], [4, 12], [9, 7]],
		"garages": [[0, 24, 6, 2]],
		"grow": {"first": 45, "every": 38, "max": 6},
		"water": [], "rocks": [[12, 3], [13, 11], [18, 8], [7, 9]],
		"star_wait": 28.0,
	},
	{
		"id": 2, "name": "Market Street",
		"tip": "Fuel cars are quick, repair cars slow. Junctions without signals can cause CRASHES.\nPlace a Signal on a busy junction. Use +Bay and Turbo to speed up garages.",
		"duration": 300, "goal": 75, "max_acc": 3, "max_angry": 8, "max_cars": 44,
		"money": 220, "weather": "clear", "events": false, "rush": true, "spawn": 20.0,
		"types": [0, 1], "weights": {0: 55, 1: 45},
		"tools": ["road", "signal", "erase", "bay", "turbo", "g0", "g1"],
		"houses": [[3, 3], [3, 12], [8, 8], [12, 2]],
		"garages": [[0, 21, 3], [1, 21, 10]],
		"grow": {"first": 40, "every": 34, "max": 7},
		"water": [], "rocks": [[15, 6], [16, 6], [15, 12], [26, 7], [9, 13]],
		"star_wait": 28.0,
	},
	{
		"id": 3, "name": "River Crossing",
		"tip": "A river splits the city! Build BRIDGES over water.\nA bridge also lets one road cross another with no crash risk.\nRain makes roads slippery - be careful.",
		"duration": 330, "goal": 115, "max_acc": 3, "max_angry": 8, "max_cars": 46,
		"money": 380, "weather": "rain", "events": false, "rush": true, "spawn": 20.0,
		"types": [0, 1, 2], "weights": {0: 40, 1: 35, 2: 25},
		"tools": ["road", "signal", "bridge", "erase", "bay", "turbo", "g0", "g1", "g2"],
		"houses": [[3, 3], [4, 10], [9, 5], [10, 13], [24, 3], [26, 12]],
		"garages": [[0, 6, 7], [1, 22, 6], [2, 21, 11]],
		"grow": {"first": 40, "every": 36, "max": 8},
		"water": [[15, 0, 2, 16]], "rocks": [[12, 8], [20, 3], [27, 8]],
		"star_wait": 30.0,
	},
	{
		"id": 4, "name": "Foggy Night",
		"tip": "Low visibility: accidents are more likely. ROUNDABOUTS never crash and keep traffic flowing.\nRoadworks may block a street - plan a second route!",
		"duration": 360, "goal": 115, "max_acc": 4, "max_angry": 8, "max_cars": 48,
		"money": 400, "weather": "nightfog", "events": true, "rush": true, "spawn": 19.0,
		"types": [0, 1, 2, 3], "weights": {0: 30, 1: 30, 2: 20, 3: 20},
		"tools": ["road", "signal", "round", "bridge", "erase", "bay", "turbo", "g0", "g1", "g2", "g3"],
		"houses": [[3, 4], [3, 11], [9, 8], [15, 4], [15, 12]],
		"garages": [[0, 5, 7], [1, 14, 7], [2, 24, 3], [3, 24, 11]],
		"grow": {"first": 40, "every": 34, "max": 9},
		"water": [], "rocks": [[11, 2], [11, 13], [20, 7], [20, 8], [28, 7]],
		"star_wait": 30.0,
	},
	{
		"id": 5, "name": "Express Lane",
		"tip": "AVENUES are fast roads. Plan long express routes around the lake.\nA second garage of a busy colour beats an overloaded one!",
		"duration": 420, "goal": 170, "max_acc": 4, "max_angry": 9, "max_cars": 52,
		"money": 460, "weather": "clear", "events": true, "rush": true, "spawn": 18.0,
		"types": [0, 1, 2, 3, 4], "weights": {0: 25, 1: 25, 2: 18, 3: 14, 4: 18},
		"tools": ["road", "avenue", "signal", "round", "bridge", "erase", "bay", "turbo", "g0", "g1", "g2", "g3", "g4"],
		"houses": [[3, 3], [3, 12], [9, 8], [24, 2], [27, 13], [22, 8]],
		"garages": [[0, 5, 6], [1, 8, 12], [2, 26, 5], [3, 26, 10], [4, 14, 13]],
		"grow": {"first": 35, "every": 32, "max": 10},
		"water": [[12, 5, 6, 5]], "rocks": [[8, 3], [21, 12], [20, 3], [29, 2]],
		"star_wait": 32.0,
	},
	{
		"id": 6, "name": "Rush Hour",
		"tip": "EMERGENCY cars (white) have right of way at signals but very little patience - missing one costs 2 strikes.\nAll garages, rain, roadworks and rush hours. Good luck!",
		"duration": 480, "goal": 210, "max_acc": 4, "max_angry": 9, "max_cars": 56,
		"money": 560, "weather": "rain", "events": true, "rush": true, "spawn": 17.0,
		"types": [0, 1, 2, 3, 4, 5], "weights": {0: 22, 1: 22, 2: 16, 3: 12, 4: 16, 5: 8},
		"tools": ["road", "avenue", "signal", "round", "bridge", "erase", "bay", "turbo", "g0", "g1", "g2", "g3", "g4", "g5"],
		"houses": [[3, 3], [3, 12], [10, 8], [18, 3], [18, 13], [28, 4]],
		"garages": [[0, 6, 6], [1, 6, 11], [2, 14, 7], [3, 24, 3], [4, 25, 11], [5, 14, 12]],
		"grow": {"first": 35, "every": 30, "max": 11},
		"water": [[21, 0, 2, 6]], "rocks": [[12, 3], [9, 14], [27, 8], [17, 8]],
		"star_wait": 34.0,
	},
]

const ENDLESS := {
	"id": 0, "name": "Endless City",
	"tip": "No goal - survive as long as you can! Every car served scores a point.",
	"duration": 0, "goal": 0, "max_acc": 4, "max_angry": 8, "max_cars": 60,
	"money": 520, "weather": "clear", "events": true, "rush": true, "spawn": 15.0,
	"types": [0, 1, 2, 3, 4, 5], "weights": {0: 22, 1: 22, 2: 16, 3: 12, 4: 16, 5: 6},
	"tools": ["road", "avenue", "signal", "round", "bridge", "erase", "bay", "turbo", "g0", "g1", "g2", "g3", "g4", "g5"],
	"houses": [[4, 4], [4, 11], [12, 8], [22, 4]],
	"garages": [[0, 8, 5], [1, 8, 11], [2, 16, 6], [3, 24, 9], [4, 24, 3], [5, 17, 12]],
	"grow": {"first": 40, "every": 28, "max": 14},
	"water": [], "rocks": [[13, 3], [20, 12], [28, 7]],
	"star_wait": 34.0,
}


static func stage_by_id(id: int) -> Dictionary:
	if id <= 0:
		return ENDLESS
	for s in STAGES:
		if s["id"] == id:
			return s
	return STAGES[0]
