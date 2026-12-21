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
const PERKS := {
	"patience": {"icon": "clock", "color": Color(0.3, 0.8, 0.95)},
	"wallet": {"icon": "coin", "color": Color(1.0, 0.82, 0.25)},
	"hands": {"icon": "turbo", "color": Color(1.0, 0.55, 0.2)},
	"safety": {"icon": "crash", "color": Color(0.95, 0.4, 0.4)},
	"cash": {"icon": "coin", "color": Color(0.4, 0.9, 0.5)},
	"signals": {"icon": "signal", "color": Color(0.5, 0.9, 0.6)},
	"green": {"icon": "signal", "color": Color(0.45, 0.85, 0.35)},
	"lot": {"icon": "garage", "color": Color(0.55, 0.65, 1.0)},
	"calm": {"icon": "house", "color": Color(0.85, 0.7, 1.0)},
	"insurance": {"icon": "check", "color": Color(0.6, 0.85, 1.0)},
	"pardon": {"icon": "angry", "color": Color(1.0, 0.6, 0.7)},
}

const Levels = preload("res://scripts/core/levels.gd")


static func stage_by_id(id: int) -> Dictionary:
	return Levels.get_level(id)
