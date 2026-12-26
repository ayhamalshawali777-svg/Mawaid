extends RefCounted
## Static game data: grid constants, service types, stage definitions.

const COLS := 36
const ROWS := 18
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
	"bridge": {"name": "Bridge", "cost": 45},
	"erase": {"name": "Erase", "cost": 0},
	"oneway": {"name": "One-way", "cost": 1},
	"bay": {"name": "+Bay", "cost": 70},
	"turbo": {"name": "Turbo", "cost": 80},
}

const BAY_COST := [70, 110, 160]
const TURBO_COST := [80, 120, 160]
const MAX_BAYS := 4
const MAX_TURBO := 3

# Perk cards offered during a level (pick 1 of 3) ------------------------------
## Every card has a rarity: white (common) < green < blue < purple < gold (legendary). The rarer, the bigger the reward and
## the less often it is dealt ("w" = weight in the draw). Amounts are rolled at random inside the range of the card's rarity.
const RARITY := [
	{"key": "common", "color": Color(0.93, 0.94, 0.97), "w": 60.0},
	{"key": "uncommon", "color": Color(0.36, 0.86, 0.42), "w": 25.0},
	{"key": "rare", "color": Color(0.33, 0.62, 1.0), "w": 10.0},
	{"key": "epic", "color": Color(0.72, 0.42, 0.96), "w": 4.0},
	{"key": "legendary", "color": Color(1.0, 0.78, 0.2), "w": 1.0},
]

## "tool": the toolbar tool a free-item card hands out (the card is only dealt if the stage has that tool),
## "min": the lowest rarity it can appear at, "amt": [lo, hi] per rarity, "val": fixed value per rarity.
const PERKS := {
	# free things to build (the toolbar shows the count on the tool)
	"f_road": {"icon": "road", "color": Color(0.6, 0.7, 0.85), "tool": "road", "amt": [[8, 12], [14, 20], [24, 34], [40, 55], [70, 100]]},
	"f_avenue": {"icon": "avenue", "color": Color(1.0, 0.85, 0.3), "tool": "avenue", "amt": [[5, 7], [9, 13], [15, 21], [25, 34], [40, 55]]},
	"f_signal": {"icon": "signal", "color": Color(0.5, 0.9, 0.6), "tool": "signal", "amt": [[1, 2], [2, 3], [4, 5], [6, 8], [10, 14]]},
	"f_round": {"icon": "round", "color": Color(0.3, 0.8, 0.9), "tool": "round", "amt": [[1, 1], [1, 2], [2, 3], [3, 5], [6, 8]]},
	"f_bridge": {"icon": "bridge", "color": Color(0.75, 0.55, 0.3), "tool": "bridge", "amt": [[2, 3], [4, 6], [7, 10], [12, 16], [20, 28]]},
	"f_bay": {"icon": "bay", "color": Color(0.55, 0.6, 1.0), "tool": "bay", "amt": [[1, 1], [1, 2], [2, 3], [3, 4], [5, 6]]},
	"f_turbo": {"icon": "turbo", "color": Color(1.0, 0.6, 0.2), "tool": "turbo", "min": 1, "amt": [[0, 0], [1, 1], [1, 2], [2, 3], [4, 5]]},
	"f_garage": {"icon": "garage", "color": Color(0.45, 0.75, 1.0), "tool": "garage", "min": 1, "amt": [[0, 0], [1, 1], [1, 1], [2, 2], [3, 3]]},
	"f_clear": {"icon": "crash", "color": Color(0.6, 0.85, 0.4), "tool": "road", "amt": [[4, 6], [8, 12], [14, 20], [24, 34], [40, 60]]},
	"bundle": {"icon": "star", "color": Color(1.0, 0.8, 0.3), "tool": "road", "min": 3, "amt": [[0, 0], [0, 0], [0, 0], [1, 1], [1, 1]]},
	# boosts for the rest of the level
	"patience": {"icon": "clock", "color": Color(0.3, 0.8, 0.95), "val": [10, 15, 20, 30, 45]},
	"wallet": {"icon": "coin", "color": Color(1.0, 0.82, 0.25), "val": [10, 15, 25, 40, 60]},
	"hands": {"icon": "turbo", "color": Color(1.0, 0.55, 0.2), "val": [10, 15, 20, 30, 45]},
	"safety": {"icon": "crash", "color": Color(0.95, 0.4, 0.4), "val": [15, 22, 30, 42, 60]},
	"cash": {"icon": "coin", "color": Color(0.4, 0.9, 0.5), "val": [90, 140, 200, 320, 600]},
	"green": {"icon": "signal", "color": Color(0.45, 0.85, 0.35), "val": [5, 10, 15, 25, 40]},       # tenths of a second
	"lot": {"icon": "garage", "color": Color(0.55, 0.65, 1.0), "val": [1, 1, 2, 2, 3]},
	"calm": {"icon": "house", "color": Color(0.85, 0.7, 1.0), "val": [8, 12, 18, 25, 38]},
	"insurance": {"icon": "check", "color": Color(0.6, 0.85, 1.0), "val": [1, 2, 3, 4, 6]},
	"pardon": {"icon": "angry", "color": Color(1.0, 0.6, 0.7), "val": [1, 2, 3, 4, 6]},
	"crew": {"icon": "turbo", "color": Color(1.0, 0.7, 0.25), "val": [20, 35, 55, 85, 130]},          # % faster construction crews
}

## What a Builder's Bundle holds at epic (index 0) and legendary (index 1): free tool uses (tool id -> count).
const BUNDLES := [
	{"road": 40, "signal": 3, "bridge": 6, "bay": 2, "clear": 10},
	{"road": 80, "avenue": 20, "signal": 6, "round": 3, "bridge": 14, "bay": 4, "turbo": 2, "clear": 25},
]

const Levels = preload("res://scripts/core/levels.gd")


static func stage_by_id(id: int) -> Dictionary:
	return Levels.get_level(id)
