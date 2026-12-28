extends RefCounted
## Core simulation: grid, roads, cars, garages, accidents, win/lose rules.
## No rendering or input in here, so it can be driven headless by the test bot.

const Venues = preload("res://scripts/core/venues.gd")
const D = preload("res://scripts/core/data.gd")
const Sk = preload("res://scripts/core/skills.gd")
const Tram = preload("res://scripts/core/tram.gd")
const Emergency = preload("res://scripts/core/emergency.gd")
const Commute = preload("res://scripts/core/commute.gd")
const COLS := D.COLS
const ROWS := D.ROWS
const CELL := D.CELL
const NCELLS := D.COLS * D.ROWS
const DX := [1, -1, 0, 0]   # direction index: 0=E 1=W 2=S 3=N  (opposite = d ^ 1, axis = d >> 1)
const DY := [0, 0, 1, -1]
const DI := [1, -1, COLS, -COLS]   # the same steps as cell index offsets
const LANE := 6.0
const PULL := 5.5           # how far a car moves over for the ambulance
const BIG := 1 << 28
const REFUND := 0.75        # demolition is free and gives back three quarters of what was paid
const FINE := 10             # $ a speeding driver pays when a camera catches them
const SPEEDERS := 1.0 / 12.0 # share of the drivers who speed
const ROCK_FEE := 10        # $ to break up and haul away one rock
const STAR2_ANGRY := 6        # two stars: at most this many people lost their patience
const STAR3_ANGRY := 3        # three stars: the same
const COST_PER_SEC := 25.0  # pathfinding cost units a car covers in one second on a street (10 per tile)

signal popup(pos: Vector2, text: String, color: Color)
signal sfx(sfx_name: String)
signal toast(text: String)
signal crashed(pos: Vector2)
signal ended(win: bool)


class Req:
	var type := 0
	var em := false
	var vip := false
	var then := -1      # second service type for combo requests (-1 = none)
	var p := 52.0
	var pm := 52.0
	var born := 0.0
	var mult := 1.0     # pay multiplier (landmark fleet jobs)


class Building:
	var kind := "house"      # house | garage | landmark | service
	var lm := ""             # landmark kind: depot | clinic | venue; service: hospital | firestation
	var vid := 0             # venue: which featured building (1..30, see venues.gd)
	var need := -1            # clinic: garage type that must be built nearby
	var unlocked := true      # landmark requirement met (roads may connect)
	var x := 0
	var y := 0
	var w := 1
	var h := 1
	var type := 0
	var bays := 1
	var lot := 2
	var turbo := 0
	var removed := false
	var build_t := 0.0       # seconds of building work still to do (new houses are built, they do not just appear)
	var build_dur := 0.0
	var snd_t := 0.0         # next sound of the building site
	var active: Array = []
	var parked: Array = []
	var incoming := 0
	var pending: Array = []
	var out: Array = []      # finished first-stage combo cars waiting for a free door
	var spawn_t := 4.0
	var disp_t := 0.0
	var doors := PackedInt32Array()
	var door_ver := -1
	var flash := 0.0
	var closing := false      # the player ordered its demolition: no new cars, the crew comes when it is empty
	var front := -1           # hospital, fire station: the side its vehicle leaves from (-1 = no road yet)
	var paid := 0             # what the player spent on it (demolition gives most of it back)
	# a house that asks for a tram station (see tram.gd)
	var ask_t := 0.0          # seconds left to serve the request (0 = none)
	var ask_max := 1.0
	var ask_ok := 0.0         # the request was served: a tick shows until this time
	var ask_cool := 0.0       # may ask again from this time on
	var asked := false
	func used() -> int:
		return active.size() + parked.size()
	func cap() -> int:
		return bays + lot


class Car:
	var id := 0
	var type := 0
	var em := false
	var vip := false
	var then := -1
	var stage2 := false
	var cur := 0
	var nxt := -1
	var dir := 0
	var ndir := 0
	var t := 0.0
	var released := false
	var path: Array = []
	var garage: Building = null
	var p := 52.0
	var pm := 52.0
	var born := 0.0
	var wait := 0.0
	var honked := false      # this car already sounded its horn in the current jam
	var mult := 1.0
	var ver := -1
	var crash_until := -1.0
	var pos := Vector2.ZERO
	var angle := 0.0
	var off_from := Vector2.ZERO
	var off_to := Vector2.ZERO
	var ang_from := 0.0
	var ang_to := 0.0
	var cd := 0.0
	var speeder := false     # drives too fast; a speed camera fines it once
	var goal: Building = null   # a private car in the rush hour: just drives there and is gone (no service, no patience)
	var pull := 0.0          # 0..1 pulled over to the side for the ambulance
	var v := 0.0             # current speed (cells/s): cars accelerate, brake for a blocked road and slow in turns


var st: Dictionary = {}
var terrain := PackedByteArray()   # 0 land, 1 water, 2 rock, 3 outside the stage area
var area := Rect2i(0, 0, COLS, ROWS)   # the playable part of the world (grows with the stage)
var core := Rect2i(0, 0, COLS, ROWS)   # the part of it where buildings may appear: a free margin runs all around it
var road := PackedByteArray()      # 0 none, 1 street, 2 avenue
var ctrl := PackedByteArray()      # 0 none, 1 signal, 2 roundabout, 3 bridge
var bld := PackedInt32Array()
var blocked := PackedFloat32Array()
var oneway := PackedByteArray()    # 0 none, 1+dir = cars may only travel in dir
var fixed := PackedByteArray()     # 1 = pre-built by the level, the road itself cannot be erased
var base_ctrl := PackedByteArray() # junction/bridge the level itself built on a fixed road (0 = none); anything else on it is the player's and can be removed
var base_ow := PackedByteArray()   # one-way arrows the level itself painted (the player cannot change them)
var rail := PackedByteArray()      # 1 = tram track (on a road cell: a level crossing)
var stop := PackedByteArray()      # tram station: 1 + direction of its track, 0 none
var radar := PackedByteArray()     # 1 = speed camera
var radar_flash := {}              # camera cell -> time of its last flash
var radar_count := 0
var fines := 0
var tram := Tram.new()
var amb := Emergency.new("amb")
var fire := Emergency.new("fire")
var services: Array = [amb, fire]
var commute := Commute.new()
var tally := {}                    # what the player had built: tool id -> how often (for the challenges)
var upset := 0                     # people who lost their patience waiting for a garage (what the stars look at)
var heat := PackedFloat32Array()   # traffic of the last while on every cell: 0 = flows, 1 = jammed
var _heat_t := 0.0
var _drng := RandomNumberGenerator.new()      # who speeds (its own dice, so cameras do not change the rest of the stage)
var slot_car: Array = []
var buildings: Array = []
var garages: Array = []            # the standing garages (also in `buildings`)
var cars: Array = []
## Cell sets (cell index -> true) the construction crews have claimed: planned road tiles, tiles a crew is working on,
## building sites, fitted junctions. Nothing may spawn there: a theatre or house popping up on a road the player is
## building would wipe that road out.
var claims: Array = []
var rng := RandomNumberGenerator.new()

var time := 0.0
var money := 0
var served := 0
var accidents := 0
var angry := 0
var wait_sum := 0.0
var over := false
var win := false
var lose_reason := ""
var net_ver := 0
var tools: Array = []
var types: Array = []
var weather := "clear"
var speed_mul := 1.0
var crash_mul := 1.0
var _next_id := 1
var _grow_t := 0.0
var _lm_t := 0.0
var _venue_t := -1.0              # the stage's featured building opens when this runs out
const LM_RANGE := 5               # clinic: a matching garage must sit within this many cells
var _event_t := 40.0
var _house_count := 0
var req_count := 0
var vip_served := 0
var combo_served := 0
var blackout_until := -1.0         # signals are dark until this time
var has_generator := false         # bought in this stage: the power never cuts again
const POWER_FIX_COST := 30         # end the current power cut at once
const GENERATOR_COST := 230        # no more power cuts for the rest of the stage
var festival_until := -1.0         # demand spike until this time
var perk_pay := 1.0
var perk_patience := 1.0
var perk_speed := 1.0
var perk_crash := 1.0
var perk_calm := 1.0
var perk_green := 0.0
## Free uses the player holds from perk cards: tool id ("road", "avenue", "signal", "round", "bridge", "bay", "turbo", "g0".."g5")
## or "clear" (tree / rock clearing) -> how many are left.
var free: Dictionary = {}
var perk_crew := 1.0               # construction crews' speed factor
var free_signals: int:
	get:
		return int(free.get("signal", 0))
	set(v):
		free["signal"] = maxi(0, v)
## Bought skills {id: level}, set by the game before setup(); every effect is applied once in _apply_skills().
var skills: Dictionary = {}
var price_k := {"road": 1.0, "clear": 1.0, "bridge": 1.0, "garage": 1.0, "bay": 1.0, "turbo": 1.0}   # skill discounts
var lot_bonus := 0                 # extra waiting spaces for every garage
var perk_luck := 0.0               # better rarity odds for perk cards
var perk_freq := 1.0               # perk cards come this much sooner (factor of the gap)
var perk_boost := 1.0              # boost cards are this much stronger
var perk_extra := 0                # extra cards in a hand
var interest := 0.0                # $ per second earned from the bank skill
var _int_acc := 0.0
var shields := 0                   # crashes absorbed by Insurance
var perks_taken: Array = []
var perk_choices: Array = []       # non-empty = the player should pick one
var _perk_t := 0.0
var _perk_n := 0

# road network derived from the grid, rebuilt only when net_ver changes (see _refresh_net)
var _net_seen := -1
var _nb := PackedByteArray()       # number of road neighbours
var _adj := PackedInt32Array()     # cell * 4 + dir -> the cell a car may drive to in that direction, or -1
var _step := PackedInt32Array()    # cost of driving onto the cell
var _comp := PackedInt32Array()    # connected piece of the road network the cell belongs to (-1 = no road)
var _load := PackedByteArray()     # cars on each cell, refreshed when the clock has moved
var _load_t := -1.0
# traffic counted at every junction, per axis: decides where a signal is really needed
var _flow := PackedFloat32Array()
var _flow_t := PackedFloat32Array()
var busy_cells: Array = []         # junctions where crossing traffic is heavy enough to crash (shown with a warning)
var _busy := PackedByteArray()
var _busy_t := 0.0
const HEAT_TAU := 14.0             # seconds until the traffic view forgets
const FLOW_TAU := 40.0             # seconds until counted traffic fades
const BUSY_ON := 7.0               # crossing traffic (cars on one axis times cars on the other) that calls for a signal
const BUSY_OFF := 3.5

var _dist := PackedInt32Array()
var _prev := PackedInt32Array()
var _hk := PackedInt32Array()
var _hv := PackedInt32Array()
var _hn := 0
var _pk := 0
var _pv := 0
var last_cost := 0
var last_start := 0                # the start state the last found path began at


# ---------------------------------------------------------------- setup
func setup(stage: Dictionary, seed_val: int = 7) -> void:
	st = stage
	var ar: Array = st.get("area", [0, 0, COLS, ROWS])
	area = Rect2i(int(ar[0]), int(ar[1]), int(ar[2]), int(ar[3]))
	var co: Array = st.get("core", ar)
	core = Rect2i(int(co[0]), int(co[1]), int(co[2]), int(co[3]))
	rng.seed = seed_val
	terrain.resize(NCELLS)
	terrain.fill(0)
	road.resize(NCELLS)
	road.fill(0)
	ctrl.resize(NCELLS)
	ctrl.fill(0)
	bld.resize(NCELLS)
	bld.fill(-1)
	blocked.resize(NCELLS)
	blocked.fill(0.0)
	oneway.resize(NCELLS)
	oneway.fill(0)
	fixed.resize(NCELLS)
	fixed.fill(0)
	base_ctrl.resize(NCELLS)
	base_ctrl.fill(0)
	base_ow.resize(NCELLS)
	base_ow.fill(0)
	for a in [rail, stop, radar]:
		a.resize(NCELLS)
		a.fill(0)
	slot_car.resize(NCELLS * 4)
	slot_car.fill(null)
	_nb.resize(NCELLS)
	_adj.resize(NCELLS * 4)
	_step.resize(NCELLS)
	_comp.resize(NCELLS)
	_load.resize(NCELLS)
	_flow.resize(NCELLS * 2)
	_flow.fill(0.0)
	_flow_t.resize(NCELLS * 2)
	_flow_t.fill(0.0)
	_busy.resize(NCELLS)
	_busy.fill(0)
	_dist.resize(NCELLS * 4)
	_prev.resize(NCELLS * 4)
	_hk.resize(256)
	_hv.resize(256)
	for yy in ROWS:                       # ground outside the stage's playable area is not part of the town yet
		for xx in COLS:
			if not area.has_point(Vector2i(xx, yy)):
				terrain[yy * COLS + xx] = 3
	for w in st["water"]:
		for yy in range(w[1], w[1] + w[3]):
			for xx in range(w[0], w[0] + w[2]):
				terrain[yy * COLS + xx] = 1
	for r in st["rocks"]:
		terrain[r[1] * COLS + r[0]] = 2
	for r in st.get("roads", []):
		road[r[1] * COLS + r[0]] = r[2]
		fixed[r[1] * COLS + r[0]] = 1
	for r in st.get("oneways", []):
		oneway[r[1] * COLS + r[0]] = 1 + int(r[2])
		base_ow[r[1] * COLS + r[0]] = 1 + int(r[2])
	for r in st.get("bridges", []):
		road[r[1] * COLS + r[0]] = 1
		ctrl[r[1] * COLS + r[0]] = 3
		base_ctrl[r[1] * COLS + r[0]] = 3
		fixed[r[1] * COLS + r[0]] = 1
	money = st["money"]
	tools = st["tools"]
	_drng.seed = seed_val * 31 + 3
	tram.setup(self, seed_val)
	for e in services:
		e.setup(self, seed_val)
	commute.setup(seed_val)
	heat.resize(NCELLS)
	heat.fill(0.0)
	types = st["types"]
	weather = st["weather"]
	match weather:
		"rain":
			speed_mul = 0.82
			crash_mul = 1.3
		"night":
			speed_mul = 0.95
			crash_mul = 1.25
		"fog":
			speed_mul = 0.9
			crash_mul = 1.25
		"nightfog":
			speed_mul = 0.88
			crash_mul = 1.4
		"snow":
			speed_mul = 0.85
			crash_mul = 1.35
		"storm":
			speed_mul = 0.8
			crash_mul = 1.5
		"sand":
			speed_mul = 0.9
			crash_mul = 1.3
		_:
			speed_mul = 1.0
			crash_mul = 1.0
	for g in st["garages"]:
		var gb := _add_garage(g[0], g[1], g[2])
		if g.size() > 3:
			gb.bays = g[3]
	for h in st["houses"]:
		_add_house(h[0], h[1])
	for sv in st.get("services", []):
		_add_service(str(sv))
	_grow_t = float(st["grow"]["first"])
	_lm_t = 55.0
	_venue_t = 14.0 if int(st.get("venue", 0)) > 0 else -1.0
	_event_t = 45.0
	_apply_skills()
	_perk_t = _perk_gap()


## Level of a bought skill (0 when none).
func sk(id: String) -> int:
	return int(skills.get(id, 0))


## A price after the skill discounts, never below $1 (kind: road, clear, bridge, garage, bay, turbo).
func price(kind: String, base: int) -> int:
	return maxi(1, int(round(float(base) * float(price_k.get(kind, 1.0))))) if base > 0 else 0


## Applies every bought skill once, when a stage starts.
func _apply_skills() -> void:
	if skills.is_empty():
		return
	perk_patience *= 1.0 + Sk.amount("t_pat", sk("t_pat")) / 100.0
	perk_green += Sk.amount("t_green", sk("t_green"))
	perk_crash *= 1.0 - Sk.amount("t_safe", sk("t_safe")) / 100.0
	perk_calm *= 1.0 - Sk.amount("t_calm", sk("t_calm")) / 100.0
	shields += sk("t_ins")
	money += int(Sk.amount("e_cash", sk("e_cash")))
	perk_pay *= 1.0 + Sk.amount("e_pay", sk("e_pay")) / 100.0
	price_k["road"] = 1.0 - Sk.amount("e_road", sk("e_road")) / 100.0
	price_k["clear"] = 1.0 - Sk.amount("e_clear", sk("e_clear")) / 100.0
	price_k["bridge"] = 1.0 - Sk.amount("e_bridge", sk("e_bridge")) / 100.0
	interest = Sk.amount("e_int", sk("e_int")) / 60.0
	perk_speed *= 1.0 + Sk.amount("g_speed", sk("g_speed")) / 100.0
	lot_bonus = sk("g_lot")
	price_k["garage"] = 1.0 - Sk.amount("g_gdisc", sk("g_gdisc")) / 100.0
	price_k["bay"] = 1.0 - Sk.amount("g_bay", sk("g_bay")) / 100.0
	price_k["turbo"] = 1.0 - Sk.amount("g_turbo", sk("g_turbo")) / 100.0
	perk_crew *= 1.0 + Sk.amount("b_crew", sk("b_crew")) / 100.0
	_kit("road", sk("b_road") * int(Sk.NODES["b_road"]["per"]))
	_kit("clear", sk("b_clear"))
	_kit("signal", sk("b_sig"))
	_kit("bridge", sk("b_bridge"))
	_kit("round", sk("b_round"))
	if sk("g_grant") > 0 and not types.is_empty():
		_kit("g%d" % int(types[0]), sk("g_grant"))
	perk_luck = Sk.amount("p_luck", sk("p_luck")) / 100.0
	perk_boost = 1.0 + Sk.amount("p_boost", sk("p_boost")) / 100.0
	perk_freq = 1.0 - Sk.amount("p_freq", sk("p_freq")) / 100.0
	perk_extra = sk("p_choice")
	for gb in buildings:
		if gb.kind == "garage":
			gb.lot += lot_bonus


## Free starting tools from the skill tree (only for tools this stage has; clearing is always possible).
func _kit(tool_id: String, n: int) -> void:
	if n > 0 and (tool_id == "clear" or tools.has(tool_id)):
		free[tool_id] = int(free.get(tool_id, 0)) + n


func _add_garage(type: int, x: int, y: int) -> Building:
	var b := Building.new()
	b.lot += lot_bonus
	b.kind = "garage"
	b.type = type
	b.x = x
	b.y = y
	b.w = 2
	b.h = 2
	b.paid = int(D.TYPES[type]["cost"])
	buildings.append(b)
	garages.append(b)
	var bi := buildings.size() - 1
	for yy in range(y, y + 2):
		for xx in range(x, x + 2):
			bld[yy * COLS + xx] = bi
	net_ver += 1
	return b


func _add_house(x: int, y: int) -> Building:
	var b := Building.new()
	b.kind = "house"
	b.x = x
	b.y = y
	b.spawn_t = rng.randf_range(3.0, 8.0)
	buildings.append(b)
	bld[y * COLS + x] = buildings.size() - 1
	_house_count += 1
	net_ver += 1
	return b


func _add_landmark(kind: String, x: int, y: int, need: int = -1) -> Building:
	var b := Building.new()
	b.kind = "landmark"
	b.lm = kind
	b.need = need
	b.unlocked = kind == "depot"
	b.x = x
	b.y = y
	b.w = 2
	b.h = 2
	b.spawn_t = rng.randf_range(6.0, 10.0)
	buildings.append(b)
	var bi := buildings.size() - 1
	for yy in range(y, y + 2):
		for xx in range(x, x + 2):
			bld[yy * COLS + xx] = bi
	net_ver += 1
	return b


## The hospital or the fire station: stands in the town from the start, in the free spot that is nearest to the middle and leaves
## the most room around it. The player only has to connect it.
func _add_service(kind: String) -> void:
	var best := Vector2i(-1, -1)
	var top := -1.0e9
	var mid := Vector2(core.position) + Vector2(core.size) * 0.5
	for y in range(core.position.y + 1, core.end.y - 2):
		for x in range(core.position.x + 1, core.end.x - 2):
			var ok := true
			for yy in range(y - 1, y + 3):
				for xx in range(x - 1, x + 3):
					var i := idx(xx, yy)
					var inside: bool = xx >= x and xx < x + 2 and yy >= y and yy < y + 2
					if terrain[i] != 0 or bld[i] >= 0 or (inside and road[i] > 0):
						ok = false
						break
				if not ok:
					break
			if not ok:
				continue
			var room := 9.0                        # to the next building
			for b in buildings:
				var dx := maxi(maxi(b.x - (x + 1), x - (b.x + b.w - 1)), 0)
				var dy := maxi(maxi(b.y - (y + 1), y - (b.y + b.h - 1)), 0)
				room = minf(room, float(dx + dy) if b.kind != "service" else float(dx + dy) * 0.5)
			var score := minf(room, 4.0) * 3.0 - Vector2(x + 1, y + 1).distance_to(mid) * 0.8
			for d in 4:                            # a street of the old town in front of the door
				var a := Vector2i(x, y) + ([Vector2i(2, 0), Vector2i(-1, 0), Vector2i(0, 2), Vector2i(0, -1)][d] as Vector2i)
				var c := a + (Vector2i(0, 1) if d < 2 else Vector2i(1, 0))
				if road[idx(a.x, a.y)] > 0 and road[idx(c.x, c.y)] > 0:
					score += 6.0
			if score > top:
				top = score
				best = Vector2i(x, y)
	if best.x < 0:
		return                                     # no room at all: the emergency garages do its work
	var b := Building.new()
	b.kind = "service"
	b.lm = kind
	b.x = best.x
	b.y = best.y
	b.w = 2
	b.h = 2
	buildings.append(b)
	for yy in range(b.y, b.y + 2):
		for xx in range(b.x, b.x + 2):
			bld[yy * COLS + xx] = buildings.size() - 1
	net_ver += 1


func service(kind: String) -> Building:
	for b in buildings:
		if b.kind == "service" and b.lm == kind and not b.removed:
			return b
	return null


## The emergency that is going on, or null (there is never more than one).
func emergency():
	for e in services:
		if e.on:
			return e
	return null


## Is there a garage of `type` close enough to unlock a clinic at (x,y)?
func garage_near(x: int, y: int, type: int) -> bool:
	for g in garages:
		if g.type != type or g.closing:
			continue
		if absi(g.x - x) <= LM_RANGE and absi(g.y - y) <= LM_RANGE:
			return true
	return false


## Which road a building accepts at its door: 0 = any, 1 = only a street, 2 = only an avenue. Roads can be built in front of
## every building at any time; one of the wrong kind simply does not connect it, and a locked building opens later.
func access_kind(b: Building) -> int:
	if b.kind != "landmark":
		return 0
	if b.lm == "depot":
		return 2
	if b.lm == "venue":
		match str(Venues.def(b.vid)["rule"]):
			"avenue":
				return 2
			"road":
				return 1
	return 0


func landmark_count() -> int:
	var n := 0
	for b in buildings:
		if b.kind == "landmark" and b.lm != "venue" and not b.removed:
			n += 1
	return n


func _update_landmarks(dt: float) -> void:
	var kinds: Array = st.get("landmarks", [])
	if kinds.is_empty():
		return
	# a clinic opens for good as soon as a matching garage stands nearby
	for b in buildings:
		if b.kind == "landmark" and b.lm == "clinic" and not b.unlocked and not b.removed:
			if garage_near(b.x, b.y, b.need):
				b.unlocked = true
				b.flash = 1.0
				net_ver += 1
				toast.emit("toast.clinic_open")
				popup.emit(center(idx(b.x, b.y)), "pop.open", Color(0.5, 1.0, 0.6))
				sfx.emit("ding")
	_lm_t -= dt
	if _lm_t > 0.0:
		return
	_lm_t = 75.0 * rng.randf_range(0.85, 1.2)
	if landmark_count() >= int(st.get("lm_max", 2)):
		return
	var kind: String = kinds[rng.randi() % kinds.size()]
	for spot in _landmark_spots(12):
		var x: int = spot.x
		var y: int = spot.y
		var need := -1
		if kind == "clinic":
			var opts: Array = []
			for t in types:
				if not garage_near(x, y, t):
					opts.append(t)
			if opts.is_empty():
				continue
			need = opts[rng.randi() % opts.size()]
		var b := _add_landmark(kind, x, y, need)
		toast.emit("toast.landmark_" + kind)
		popup.emit(center(idx(x, y)), "pop.landmark", Color(1.0, 0.85, 0.4))
		sfx.emit("place")
		b.flash = 1.0
		return


## How many free uses of a tool the player holds (perk cards).
func free_uses(tool_id: String) -> int:
	return int(free.get(tool_id, 0))


## Takes one free use of a tool if the player has one. True = it was free.
func use_free(tool_id: String) -> bool:
	if int(free.get(tool_id, 0)) <= 0:
		return false
	free[tool_id] = int(free[tool_id]) - 1
	return true


func is_claimed(i: int) -> bool:
	for c in claims:
		if (c as Dictionary).has(i):
			return true
	return false


## Up to `n` random free 2x2 spots with a clear one-cell ring for roads (the map is scanned only once).
func _landmark_spots(n: int) -> Array:
	var cands := _free_lots(core)
	if cands.is_empty():
		cands = _free_lots(area)                   # the old town is full: at its edge, then
	var out: Array = []
	while out.size() < n and not cands.is_empty():
		var k: int = rng.randi() % cands.size()
		out.append(cands[k])
		cands[k] = cands[cands.size() - 1]
		cands.pop_back()
	return out


func _free_lots(part: Rect2i) -> Array:
	var cands: Array = []
	for y in range(part.position.y + 1, part.end.y - 2):
		for x in range(part.position.x + 1, part.end.x - 2):
			if bld[y * COLS + x] >= 0 or road[y * COLS + x] != 0 or terrain[y * COLS + x] != 0:
				continue
			var ok := true
			var open_edge := 0
			for yy in range(y - 1, y + 3):
				if not ok:
					break
				for xx in range(x - 1, x + 3):
					var i := idx(xx, yy)
					if bld[i] >= 0 or road[i] != 0 or rail[i] != 0 or stop[i] != 0 or is_claimed(i):
						ok = false
						break
					var inside: bool = xx >= x and xx < x + 2 and yy >= y and yy < y + 2
					if inside:
						if terrain[i] != 0:
							ok = false
							break
					else:
						var corner: bool = (xx < x or xx >= x + 2) and (yy < y or yy >= y + 2)
						if not corner and terrain[i] == 0:
							open_edge += 1
			if ok and open_edge >= 4:
				cands.append(Vector2i(x, y))
	return cands


## The stage's own featured building: opens soon after the start (and again at once if it was never placed).
func _update_venue(dt: float) -> void:
	var vid: int = int(st.get("venue", 0))
	# venues that wait for something open for good as soon as it is met
	for b in buildings:
		if b.kind == "landmark" and b.lm == "venue" and not b.unlocked and not b.removed:
			var rule: String = Venues.def(b.vid)["rule"]
			if (rule == "garage" and garage_near(b.x, b.y, b.need)) or (rule == "served" and served >= b.need):
				b.unlocked = true
				b.flash = 1.0
				net_ver += 1
				toast.emit("toast.venue_open")
				popup.emit(center(idx(b.x, b.y)), "pop.open", Color(0.5, 1.0, 0.6))
				sfx.emit("ding")
	if vid <= 0 or _venue_t < 0.0:
		return
	_venue_t -= dt
	if _venue_t > 0.0:
		return
	for spot in _landmark_spots(1):
		var d: Dictionary = Venues.def(vid)
		var rule: String = d["rule"]
		var need := -1
		var locked := false
		if rule == "garage":
			var opts: Array = []
			for t in types:
				if t != D.T_ER and not garage_near(spot.x, spot.y, t):
					opts.append(t)
			if not opts.is_empty():
				need = opts[rng.randi() % opts.size()]
				locked = true
		elif rule == "served":
			need = served + 6 + vid / 3
			locked = true
		var b := _add_landmark("venue", spot.x, spot.y, need)
		b.vid = vid
		b.unlocked = not locked
		b.spawn_t = rng.randf_range(3.0, 6.0)
		_venue_t = -1.0
		toast.emit("toast.venue_new")
		popup.emit(center(idx(spot.x, spot.y)), "pop.newvenue", Color(1.0, 0.85, 0.4))
		sfx.emit("place")
		b.flash = 1.0
		return
	_venue_t = 8.0       # no room just now: try again shortly


# ---------------------------------------------------------------- helpers
func idx(x: int, y: int) -> int:
	return y * COLS + x


func inb(x: int, y: int) -> bool:
	return x >= area.position.x and x < area.end.x and y >= area.position.y and y < area.end.y


func cell_x(i: int) -> int:
	return i % COLS


@warning_ignore("integer_division")
func cell_y(i: int) -> int:
	return i / COLS


func center(i: int) -> Vector2:
	return Vector2((cell_x(i) + 0.5) * CELL, (cell_y(i) + 0.5) * CELL)


func dir_vec(d: int) -> Vector2:
	return Vector2(DX[d], DY[d])


func lane_off(d: int) -> Vector2:
	var v := dir_vec(d)
	return Vector2(-v.y, v.x) * LANE


func nbr_count(i: int) -> int:
	var c := 0
	var x := cell_x(i)
	var y := cell_y(i)
	for d in 4:
		var nx: int = x + DX[d]
		var ny: int = y + DY[d]
		if nx >= 0 and nx < COLS and ny >= 0 and ny < ROWS and road[ny * COLS + nx] > 0:
			c += 1
	return c


func is_junction(i: int) -> bool:
	return road[i] > 0 and ctrl[i] != 3 and nbr_count(i) >= 3


func dir_between(a: int, b: int) -> int:
	match b - a:
		1:
			return 0 if a % COLS != COLS - 1 else -1
		-1:
			return 1 if b % COLS != COLS - 1 else -1
		COLS:
			return 2
		-COLS:
			return 3
	return -1


func hour() -> float:
	var day: float = float(st["duration"]) if st["duration"] > 0 else 320.0
	return 6.0 + 16.0 * (fposmod(time, day) / day)


func rush_mult() -> float:
	if not st["rush"]:
		return 1.0
	var h := hour()
	var a := exp(-pow((h - 8.5) / 1.1, 2.0))
	var b := exp(-pow((h - 17.5) / 1.3, 2.0))
	return 1.0 + 0.32 * maxf(a, b)


func ramp() -> float:
	var day: float = float(st["duration"]) if st["duration"] > 0 else 600.0
	return 1.0 + 0.55 * minf(time / day, 1.6)


func is_blackout() -> bool:
	return time < blackout_until


## Can this stage lose power at all?
func has_power_cuts() -> bool:
	return bool(st.get("events", false)) and bool(st.get("power_cut", false))


## Pays to end the running power cut. False = no cut, or not enough money.
func fix_power() -> bool:
	if not is_blackout() or money < POWER_FIX_COST:
		return false
	money -= POWER_FIX_COST
	_restore_power("toast.powerfixed")
	return true


## Pays for a generator: ends a running cut and no new one happens in this stage.
func buy_generator() -> bool:
	if has_generator or not has_power_cuts() or money < GENERATOR_COST:
		return false
	money -= GENERATOR_COST
	has_generator = true
	_restore_power("toast.generator")
	return true


func _restore_power(msg: String) -> void:
	blackout_until = -1.0
	toast.emit(msg)
	popup.emit(Vector2((area.position.x + area.size.x * 0.5) * CELL, (area.position.y + 1) * CELL), "pop.power", Color(0.6, 1.0, 0.7))


func is_festival() -> bool:
	return time < festival_until


func signal_state(i: int) -> int:
	# 0 = horizontal green, 1 = vertical green, 2 = all red
	var ph := fposmod(time + float(i % 13) * 0.7, 9.0 + perk_green * 2.0)
	if ph < 4.0 + perk_green:
		return 0
	if ph >= 4.5 + perk_green and ph < 8.5 + perk_green * 2.0:
		return 1
	return 2


## Does the signal at this cell currently control traffic? (False during a power cut.)
func signal_live(i: int) -> bool:
	return ctrl[i] == 1 and time >= blackout_until


func green(i: int, axis: int) -> bool:
	return signal_state(i) == axis


func avg_wait() -> float:
	var by_car: int = served - tram.riders
	return wait_sum / float(by_car) if by_car > 0 else 0.0


func stars() -> int:
	if not win:
		return 0
	var s := 1
	if accidents == 0 and upset <= STAR2_ANGRY:
		s = 2
		if upset <= STAR3_ANGRY and avg_wait() <= float(st["star_wait"]):
			s = 3
	return maxi(1, s - amb.missed - fire.missed)          # everybody whom the ambulance or the fire engine did not reach costs a star


## Cars that count for the traffic limit (private cars in the rush hour do not).
func traffic() -> int:
	return cars.size() - commute.on_road


func _built(tool_id: String) -> void:
	tally[tool_id] = int(tally.get(tool_id, 0)) + 1


func garage_at_cell(x: int, y: int) -> Building:
	if not inb(x, y):
		return null
	var bi := bld[idx(x, y)]
	if bi < 0:
		return null
	var b: Building = buildings[bi]
	return b if b.kind == "garage" and not b.removed else null


# ---------------------------------------------------------------- building actions
## Returns "" on success, "skip" for a silent no-op, otherwise an error message.
func build(tool: String, x: int, y: int) -> String:
	if over or not inb(x, y):
		return "skip"
	match tool:
		"road":
			return _place_road(x, y, 1)
		"avenue":
			return _place_road(x, y, 2)
		"signal":
			return _place_ctrl(x, y, 1)
		"round":
			return _place_ctrl(x, y, 2)
		"bridge":
			return _place_bridge(x, y)
		"erase":
			return _erase(x, y)
		"oneway":
			return set_oneway(x, y, -1)
		"bay":
			return _upgrade(x, y, true)
		"turbo":
			return _upgrade(x, y, false)
		"radar", "rail", "stop", "tram":
			return _build_extra(tool, x, y)
	if tool.begins_with("g"):
		return _place_garage(int(tool.substr(1)), x, y)
	return "skip"


func _place_road(x: int, y: int, k: int) -> String:
	var i := idx(x, y)
	if bld[i] >= 0 or terrain[i] == 3:
		return "skip"
	if terrain[i] == 2:
		return "err.rock"
	if terrain[i] == 1 and ctrl[i] != 3:
		return "err.water"
	if road[i] == k or ctrl[i] == 3:
		return "skip"
	if road[i] > 0 and k < road[i]:
		return "skip"
	var on_rail := road_problem(i)
	if on_rail != "":
		return on_rail
	var cost: int = D.TOOL_INFO["avenue"]["cost"] - 2 if road[i] > 0 else D.TOOL_INFO["road"]["cost"] if k == 1 else D.TOOL_INFO["avenue"]["cost"]
	if money < cost:
		return "err.money"
	money -= cost
	road[i] = k
	net_ver += 1
	return ""


## Dry run of a road placement for the planning mode: returns [error_or_skip_or_empty, cost].
func plan_cell(x: int, y: int, k: int, look = null) -> Array:
	if over or not inb(x, y):
		return ["skip", 0]
	var i := idx(x, y)
	if bld[i] >= 0:
		return ["skip", 0]
	# a rock is no longer a wall: the excavation crew breaks it up first (the fee is added by Construction)
	if terrain[i] == 1 and ctrl[i] != 3:
		return ["err.water", 0]
	if road[i] == k or ctrl[i] == 3:
		return ["skip", 0]
	if road[i] > 0 and k < road[i]:
		return ["skip", 0]
	var on_rail := road_problem(i, look)
	if on_rail != "":
		return [on_rail, 0]
	var cost: int = D.TOOL_INFO["avenue"]["cost"] - 2 if road[i] > 0 else D.TOOL_INFO["road"]["cost"] if k == 1 else D.TOOL_INFO["avenue"]["cost"]
	return ["", cost]


## The excavation crew broke the rock in this cell: it becomes ordinary ground.
func clear_rock(x: int, y: int) -> void:
	if inb(x, y) and terrain[idx(x, y)] == 2:
		terrain[idx(x, y)] = 0
		net_ver += 1


## Lays a road that was already paid for (construction crews finish it). Returns false if the cell is no longer valid.
## `bump` = false lets the crew batch the network-version change so the map is not redrawn for every tile.
func place_road_prepaid(x: int, y: int, k: int, bump: bool = true) -> bool:
	if not inb(x, y):
		return false
	var i := idx(x, y)
	if bld[i] >= 0 or terrain[i] >= 2 or (terrain[i] == 1 and ctrl[i] != 3):
		return false
	if road[i] >= k:
		return true
	if road_problem(i) != "":
		return false
	road[i] = k
	_built("road" if k == 1 else "avenue")
	if bump:
		net_ver += 1
	return true


func _place_ctrl(x: int, y: int, c: int) -> String:
	var i := idx(x, y)
	if road[i] == 0:
		return "err.junction_road"
	if ctrl[i] == 3:
		return "err.not_bridge"
	if ctrl[i] == c:
		return "skip"
	if nbr_count(i) < 3:
		return "err.junction_3"
	var cost: int = D.TOOL_INFO["signal"]["cost"] if c == 1 else D.TOOL_INFO["round"]["cost"]
	var free := c == 1 and free_signals > 0
	if free:
		cost = 0
	var refund := 0
	if ctrl[i] == 1:
		refund = ctrl_refund(1)
	elif ctrl[i] == 2:
		refund = ctrl_refund(2)
	if money + refund < cost:
		return "err.money"
	if free:
		free_signals -= 1
	money += refund - cost
	ctrl[i] = c
	_built("signal" if c == 1 else "round")
	net_ver += 1
	sfx.emit("place")
	return ""


## A signal / roundabout that was already paid for (the technicians finish it). Returns false if the tile no longer takes one.
func place_ctrl_prepaid(x: int, y: int, c: int) -> bool:
	if not inb(x, y):
		return false
	var i := idx(x, y)
	if road[i] == 0 or ctrl[i] == 3 or nbr_count(i) < 3:
		return false
	if ctrl[i] == c:
		return true
	if ctrl[i] == 1:
		money += ctrl_refund(1)
	elif ctrl[i] == 2:
		money += ctrl_refund(2)
	ctrl[i] = c
	_built("signal" if c == 1 else "round")
	net_ver += 1
	sfx.emit("place")
	return true


## Can a bridge go on this cell? "" = yes, "skip" = nothing to do there, otherwise an error key. Changes nothing.
func bridge_problem(x: int, y: int) -> String:
	if not inb(x, y):
		return "skip"
	var i := idx(x, y)
	if bld[i] >= 0 or terrain[i] == 3:
		return "skip"
	if terrain[i] == 2:
		return "err.rock"
	if road[i] == 0 and terrain[i] == 0:
		return "err.bridge_where"
	if ctrl[i] == 3:
		return "skip"
	if rail[i] > 0 or stop[i] > 0:
		return "err.bridge_rail"
	if road[i] > 0:
		var n := nbr_count(i)
		var hz := 0
		var vt := 0
		for d in 4:
			var nx: int = x + DX[d]
			var ny: int = y + DY[d]
			if inb(nx, ny) and road[idx(nx, ny)] > 0:
				if d < 2:
					hz += 1
				else:
					vt += 1
		if n <= 1 or (n == 2 and hz == 1 and vt == 1):
			return "err.bridge_shape"
	return ""


func _place_bridge(x: int, y: int) -> String:
	var i := idx(x, y)
	var problem := bridge_problem(x, y)
	if problem != "":
		return problem
	var cost: int = D.TOOL_INFO["bridge"]["cost"]
	var refund := 0
	if ctrl[i] == 1:
		refund = ctrl_refund(1)
	elif ctrl[i] == 2:
		refund = ctrl_refund(2)
	if money + refund < cost:
		return "err.money"
	money += refund - cost
	if road[i] == 0:
		road[i] = 1
	ctrl[i] = 3
	net_ver += 1
	sfx.emit("place")
	return ""


## A bridge that was already paid for (the bridge crew finishes it). Returns false if the tile can no longer take one.
func place_bridge_prepaid(x: int, y: int) -> bool:
	if not inb(x, y):
		return false
	var i := idx(x, y)
	var pr := bridge_problem(x, y)
	if pr == "skip":
		return ctrl[i] == 3 and bld[i] < 0
	if pr != "":
		return false
	if ctrl[i] == 1:
		money += ctrl_refund(1)
	elif ctrl[i] == 2:
		money += ctrl_refund(2)
	if road[i] == 0:
		road[i] = 1
	ctrl[i] = 3
	_built("bridge")
	return true


# ---------------------------------------------------------------- tram tracks, stations and speed cameras
## `look` (Construction) knows what is planned or being built and not on the map yet; null = only what stands.

## The neighbouring cell in direction d, or -1 at the edge of the world.
func step_cell(i: int, d: int) -> int:
	var x := i % COLS
	if (d == 0 and x == COLS - 1) or (d == 1 and x == 0):
		return -1
	var n: int = i + DI[d]
	return n if n >= 0 and n < NCELLS else -1


func rail_at(i: int, look = null) -> bool:
	return i >= 0 and (rail[i] > 0 or (look != null and look.p_rail.has(i)))


func road_at(i: int, look = null) -> bool:
	return i >= 0 and (road[i] > 0 or (look != null and look.p_road.has(i)))


## Directions in which a cell has rails (or roads).
func _arms(i: int, rails: bool, look) -> Array:
	var out: Array = []
	for d in 4:
		var n := step_cell(i, d)
		if (rail_at(n, look) if rails else road_at(n, look)):
			out.append(d)
	return out


## The direction things run through a cell: 0 east-west, 1 north-south, -1 nothing there, 2 a bend or a junction.
static func _axis(arms: Array) -> int:
	var ax := -1
	for d in arms:
		if ax >= 0 and ax != d >> 1:
			return 2
		ax = d >> 1
	return ax


## The direction of the rails on a cell; on a crossing without neighbours the road tells.
func rail_axis(i: int, look = null) -> int:
	var ax := _axis(_arms(i, true, look))
	if ax < 0 and road_at(i, look):
		ax = _axis(_arms(i, false, look))
		return 1 - ax if ax == 0 or ax == 1 else -1
	return ax


## Is there a building right beside this cell (corners count too)?
func beside_building(x: int, y: int) -> bool:
	for yy in range(maxi(0, y - 1), mini(ROWS, y + 2)):
		for xx in range(maxi(0, x - 1), mini(COLS, x + 2)):
			if bld[yy * COLS + xx] >= 0:
				return true
	return false


## Is there a tram track right beside this w x h spot?
func beside_rail(x: int, y: int, w: int, h: int) -> bool:
	for yy in range(maxi(0, y - 1), mini(ROWS, y + h + 1)):
		for xx in range(maxi(0, x - 1), mini(COLS, x + w + 1)):
			if rail[yy * COLS + xx] > 0:
				return true
	return false


## What a new road on cell i would do to the tram tracks ("" = nothing): it may only cross them straight.
func road_problem(i: int, look = null) -> String:
	if road[i] > 0:
		return ""
	if stop[i] > 0:
		return "err.road_stop"
	if rail_at(i, look):
		var ax := rail_axis(i, look)
		if ax != 0 and ax != 1:
			return "err.road_curve"
		for d in _arms(i, false, look):
			if d >> 1 == ax:
				return "err.road_along"
		for d in 4:
			var n := step_cell(i, d)
			if n >= 0 and stop[n] == 1 + (d ^ 1):
				return "err.road_stop"
	for d in 4:
		var n := step_cell(i, d)
		if rail_at(n, look) and road_at(n, look) and rail_axis(n, look) == d >> 1:
			return "err.road_along"
	return ""


## Why no track can go here ("" = it can, "skip" = there is one already). Rocks and trees are cleared by the crew.
func rail_problem(x: int, y: int, look = null) -> String:
	if not inb(x, y):
		return "skip"
	var i := idx(x, y)
	if terrain[i] == 3 or rail[i] > 0:
		return "skip"
	if bld[i] >= 0 or beside_building(x, y):
		return "err.rail_near"
	if ctrl[i] == 3:
		return "err.rail_bridge"
	if terrain[i] == 1:
		return "err.rail_water"
	if stop[i] > 0:
		return "err.rail_stop"
	var arms := _arms(i, true, look)
	if arms.size() > 2:
		return "err.rail_branch"
	for d in arms:                      # (a station left over from an earlier track)
		for e in [d, d ^ 1]:
			var m := step_cell(i, e)
			if m >= 0 and stop[m] == 1 + (e ^ 1):
				return "err.rail_stop"
	if road_at(i, look):
		var ra := _axis(_arms(i, false, look))
		if ctrl[i] != 0 or radar[i] > 0 or (ra != 0 and ra != 1):
			return "err.rail_cross"
		for d in arms:
			if d >> 1 == ra:
				return "err.rail_along"
	for d in arms:
		var q := step_cell(i, d)
		var on := _arms(q, true, look)
		on.erase(d ^ 1)
		if on.size() > 1:
			return "err.rail_branch"
		if road_at(q, look):
			var qa := rail_axis(q, look)
			if qa >= 0 and qa != d >> 1:
				return "err.rail_along"
		for e in 4:
			var n := step_cell(q, e)
			if n >= 0 and n != i and stop[n] == 1 + (e ^ 1) and e >> 1 == d >> 1:
				return "err.rail_stop"
	return ""


## The side on which a station on this cell would have its (straight) track, or -1.
func stop_side(i: int) -> int:
	for d in 4:
		var q := step_cell(i, d)
		if q >= 0 and rail[q] > 0 and road[q] == 0:
			var ax := _axis(_arms(q, true, null))
			if (ax == 0 or ax == 1) and ax != d >> 1:
				return d
	return -1


func stop_problem(x: int, y: int) -> String:
	if not inb(x, y):
		return "skip"
	var i := idx(x, y)
	if stop[i] > 0:
		return "skip"
	if rail[i] > 0:
		return "err.stop_on"
	if bld[i] >= 0 or road[i] > 0 or terrain[i] == 1 or terrain[i] == 3:
		return "err.stop_free"
	if stop_side(i) < 0:
		return "err.stop_rail"
	return "err.rock" if terrain[i] == 2 else ""


func radar_problem(x: int, y: int) -> String:
	if not inb(x, y):
		return "skip"
	var i := idx(x, y)
	if road[i] == 0:
		return "err.radar_road"
	if radar[i] > 0:
		return "err.radar_there"
	return "err.radar_rail" if rail[i] > 0 else ""


func extra_problem(tool: String, x: int, y: int) -> String:
	match tool:
		"rail":
			return rail_problem(x, y)
		"stop":
			return stop_problem(x, y)
		"radar":
			return radar_problem(x, y)
	return tram.problem(self, idx(x, y)) if inb(x, y) else "skip"


## Puts up a track, station, camera or tram that is already paid for. False = the place no longer takes it.
func place_extra_prepaid(tool: String, x: int, y: int, bump: bool = true) -> bool:
	if extra_problem(tool, x, y) != "" or (tool == "rail" and terrain[idx(x, y)] != 0):
		return false
	var i := idx(x, y)
	_built(tool)
	match tool:
		"rail":
			rail[i] = 1
		"stop":
			stop[i] = 1 + stop_side(i)
		"radar":
			radar[i] = 1
			radar_count += 1
		"tram":
			if not tram.add(self, i):
				return false
	if bump:
		net_ver += 1
	return true


func _build_extra(tool: String, x: int, y: int) -> String:
	var err := extra_problem(tool, x, y)
	if err != "":
		return err
	if tool == "rail" and terrain[idx(x, y)] == 2:
		return "err.rock"
	var cost: int = D.TOOL_INFO[tool]["cost"]
	if money < cost:
		return "err.money"
	if not place_extra_prepaid(tool, x, y):
		return "err.tram_full"
	money -= cost
	sfx.emit("place")
	return ""


func extra_refund(tool: String) -> int:
	return int(float(D.TOOL_INFO[tool]["cost"]) * REFUND)


## What the player built on (or instead of) the road here, the first thing demolition takes away: "stop", "radar",
## "rail" or "" when there is only a road.
func extra_on(i: int) -> String:
	if stop[i] > 0:
		return "stop"
	if radar[i] > 0:
		return "radar"
	if rail[i] > 0:
		return "rail"
	return ""


func _erase_extra(i: int) -> void:
	var what := extra_on(i)
	match what:
		"stop":
			stop[i] = 0
		"radar":
			radar[i] = 0
			radar_count -= 1
		"rail":
			rail[i] = 0
	money += extra_refund(what)
	net_ver += 1
	sfx.emit("place")


## Is a car on this cell, or not quite off it yet?
func car_on(i: int) -> bool:
	if amb.at_cell(i) or fire.at_cell(i):
		return true
	for d in 4:
		if slot_car[i * 4 + d] != null:
			return true
	return false


## A car passes a speed camera.
func _check_speed(c: Car) -> void:
	if not c.speeder or radar[c.cur] == 0:
		return
	c.speeder = false
	money += FINE
	fines += 1
	radar_flash[c.cur] = time
	popup.emit(center(c.cur) + Vector2(0, -22), "+$%d" % FINE, Color(1.0, 0.85, 0.35))
	sfx.emit("cash")


## What demolition pays back for a signal (1), roundabout (2) or bridge (3).
func ctrl_refund(c: int) -> int:
	var tool_id: String = ["", "signal", "round", "bridge"][c]
	return int(float(price(tool_id, int(D.TOOL_INFO[tool_id]["cost"]))) * REFUND)


func road_refund(k: int) -> int:
	return int(float(price("road", int(D.TOOL_INFO["road" if k == 1 else "avenue"]["cost"]))) * REFUND)


func garage_refund(b: Building) -> int:
	return int(float(b.paid) * REFUND)


## Dry run of the erase tool for the demolition planner: {err, refund, garage, gx, gy}. err "" = can be demolished now,
## "skip" = nothing there, otherwise an error key. "busy" = a garage that must empty first (see close_garage).
## Mirrors _erase() without changing anything. With `tap` a tram standing on the cell is meant ("tram" in the answer).
func erase_info(x: int, y: int, tap: bool = false) -> Dictionary:
	if not inb(x, y):
		return {"err": "skip"}
	var i := idx(x, y)
	var bi := bld[i]
	if bi >= 0:
		var b: Building = buildings[bi]
		if b.kind != "garage":
			return {"err": "err.house"}
		return {"err": "", "refund": garage_refund(b), "garage": true, "gx": b.x, "gy": b.y, "gtype": b.type, "busy": garage_busy(b)}
	if tap and rail[i] > 0:
		var tr = tram.tram_on(i)
		if tr != null:
			return {"err": "", "refund": Tram.tram_refund(), "garage": false, "tram": tr}
	if extra_on(i) != "":
		return {"err": "", "refund": extra_refund(extra_on(i)), "garage": false}
	if road[i] == 0:
		return {"err": "skip"}
	if ctrl[i] != base_ctrl[i] and not (ctrl[i] == 3 and terrain[i] == 1):
		var back := 0
		if ctrl[i] == 1:
			back = ctrl_refund(1)
		elif ctrl[i] == 2:
			back = ctrl_refund(2)
		elif ctrl[i] == 3:
			back = ctrl_refund(3)
		return {"err": "", "refund": back, "garage": false}
	if fixed[i] == 1:
		return {"err": "err.fixed"}
	var refund: int = road_refund(road[i])
	if ctrl[i] == 1:
		refund += ctrl_refund(1)
	elif ctrl[i] == 2:
		refund += ctrl_refund(2)
	elif ctrl[i] == 3:
		refund += ctrl_refund(3)
	return {"err": "", "refund": refund, "garage": false}


## Cars inside, on their way or waiting to come out again.
func garage_busy(b: Building) -> bool:
	return b.used() + b.incoming > 0 or not b.out.is_empty()


## Demolition ordered for a garage that is still working: it takes no new cars, cars on their way look for another garage,
## and the crew starts as soon as it is empty.
func close_garage(b: Building) -> void:
	b.closing = true
	for c in cars:
		if c.garage == b:
			c.ver = -1
			c.cd = minf(c.cd, 0.2)


func reopen_garage(b: Building) -> void:
	b.closing = false


func _erase(x: int, y: int) -> String:
	var i := idx(x, y)
	var bi := bld[i]
	if bi >= 0:
		var b: Building = buildings[bi]
		if b.kind != "garage":
			return "err.house"
		if garage_busy(b):
			return "err.busy"
		money += garage_refund(b)
		b.removed = true
		garages.erase(b)
		for yy in range(b.y, b.y + b.h):
			for xx in range(b.x, b.x + b.w):
				bld[yy * COLS + xx] = -1
		net_ver += 1
		sfx.emit("place")
		return ""
	if extra_on(i) != "":
		_erase_extra(i)
		return ""
	if road[i] == 0:
		return "skip"
	# First press: take off whatever was built ON the road (signal, roundabout, bridge over a road), the road stays.
	# Second press: the road itself (built-in roads are never removable). A bridge over water IS the road there.
	if ctrl[i] != base_ctrl[i] and not (ctrl[i] == 3 and terrain[i] == 1):
		var back := 0
		if ctrl[i] == 1:
			back = ctrl_refund(1)
		elif ctrl[i] == 2:
			back = ctrl_refund(2)
		elif ctrl[i] == 3:
			back = ctrl_refund(3)
		money += back
		for d in 4:
			var c2 = slot_car[i * 4 + d]
			if c2 != null:
				_remove_car(c2)
		ctrl[i] = base_ctrl[i]
		net_ver += 1
		sfx.emit("place")
		return ""
	if fixed[i] == 1:
		return "err.fixed"
	var refund: int = road_refund(road[i])
	if ctrl[i] == 1:
		refund += ctrl_refund(1)
	elif ctrl[i] == 2:
		refund += ctrl_refund(2)
	elif ctrl[i] == 3:
		refund += ctrl_refund(3)
	money += refund
	for d in 4:
		var c = slot_car[i * 4 + d]
		if c != null:
			_remove_car(c)
	road[i] = 0
	ctrl[i] = 0
	oneway[i] = 0
	net_ver += 1
	return ""


## Paint a one-way arrow on an existing road cell (dir 0..3), or clear it with dir < 0.
func set_oneway(x: int, y: int, dir: int) -> String:
	if not inb(x, y):
		return "skip"
	var i := idx(x, y)
	if road[i] == 0:
		return "skip"
	if base_ow[i] > 0:
		return "err.fixed"            # the arrows the city itself painted stay
	if dir >= 0 and ctrl[i] == 3 and not bridge_axis_ok(i, dir >> 1):
		return "err.bridge_axis"      # a bridge is straight: its arrow can only point along it
	var v := 0 if dir < 0 else 1 + dir
	if oneway[i] == v:
		return "skip"
	if v > 0 and money < 1:
		return "err.money"
	if v > 0:
		money -= 1
	oneway[i] = v
	net_ver += 1
	return ""


## Can cars drive along this axis (0 = east-west, 1 = north-south) on the bridge?
func bridge_axis_ok(i: int, axis: int) -> bool:
	var x := cell_x(i)
	var y := cell_y(i)
	for d in [axis * 2, axis * 2 + 1]:
		var nx: int = x + DX[d]
		var ny: int = y + DY[d]
		if inb(nx, ny) and road[idx(nx, ny)] > 0:
			return true
	return false


## The direction a bridge's deck runs: 0 = east-west, 1 = north-south. Over a road the deck carries the smaller street
## and the bigger road passes underneath; over water it follows the roads it joins, or else the shorter way across.
func bridge_axis(i: int) -> int:
	var x := cell_x(i)
	var y := cell_y(i)
	var n := [0, 0]
	var rank := [0, 0]
	for d in 4:
		var nx: int = x + DX[d]
		var ny: int = y + DY[d]
		if inb(nx, ny) and road[idx(nx, ny)] > 0:
			n[d >> 1] += 1
			rank[d >> 1] = maxi(rank[d >> 1], int(road[idx(nx, ny)]))
	if n[0] > 0 and n[1] > 0 and terrain[i] != 1:
		return 1 if rank[0] > rank[1] else 0
	if n[0] != n[1]:
		return 0 if n[0] > n[1] else 1
	return 0 if _water_run(x, y, 0) <= _water_run(x, y, 1) else 1


## Tiles of water in a row through this cell along one axis.
func _water_run(x: int, y: int, axis: int) -> int:
	var run := 1
	for d in [axis * 2, axis * 2 + 1]:
		var nx: int = x + DX[d]
		var ny: int = y + DY[d]
		while inb(nx, ny) and terrain[idx(nx, ny)] == 1:
			run += 1
			nx += DX[d]
			ny += DY[d]
	return run


func _upgrade(x: int, y: int, is_bay: bool) -> String:
	var b := garage_at_cell(x, y)
	if b == null:
		return "err.tap_garage"
	if is_bay:
		if b.bays >= D.MAX_BAYS:
			return "err.max_bays"
		var cost: int = price("bay", int(D.BAY_COST[b.bays - 1]))
		var fb: bool = free_uses("bay") > 0
		if fb:
			cost = 0
		if money < cost:
			return "err.money"
		if fb:
			use_free("bay")
		money -= cost
		b.paid += cost
		b.bays += 1
		net_ver += 1
	else:
		if b.turbo >= D.MAX_TURBO:
			return "err.max_turbo"
		var cost2: int = price("turbo", int(D.TURBO_COST[b.turbo]))
		var ft: bool = free_uses("turbo") > 0
		if ft:
			cost2 = 0
		if money < cost2:
			return "err.money"
		if ft:
			use_free("turbo")
		money -= cost2
		b.paid += cost2
		b.turbo += 1
		net_ver += 1
	b.flash = 1.0
	sfx.emit("place")
	return ""


func can_place_garage(x: int, y: int) -> bool:
	if not inb(x, y) or not inb(x + 1, y + 1):
		return false
	for yy in range(y, y + 2):
		for xx in range(x, x + 2):
			var i := idx(xx, yy)
			if (terrain[i] != 0 and terrain[i] != 2) or road[i] != 0 or bld[i] >= 0:
				return false          # (a rock is no wall: it is broken up first)
			if stop[i] > 0:
				return false
	return not beside_rail(x, y, 2, 2)


## The rocks on a 2x2 garage spot: every one must be broken up first (ROCK_FEE each).
func rocks_under(x: int, y: int) -> Array:
	var out: Array = []
	for yy in range(y, y + 2):
		for xx in range(x, x + 2):
			if inb(xx, yy) and terrain[idx(xx, yy)] == 2:
				out.append(Vector2i(xx, yy))
	return out


## A garage that was already paid for (the builders finish it). Returns false if the spot is no longer free.
func place_garage_prepaid(type: int, x: int, y: int, paid: int = -1) -> bool:
	if not can_place_garage(x, y):
		return false
	for r in rocks_under(x, y):
		clear_rock(r.x, r.y)
	var g := _add_garage(type, x, y)
	_built("garage")
	if paid >= 0:
		g.paid = paid
	sfx.emit("done")
	popup.emit(Vector2((x + 1) * CELL, (y + 1) * CELL), "pop.newgarage", Color(1, 1, 1))
	return true


func _place_garage(type: int, x: int, y: int) -> String:
	if not can_place_garage(x, y):
		return "err.space"
	var cost: int = price("garage", int(D.TYPES[type]["cost"]))
	var rocks := rocks_under(x, y)
	var fee: int = rocks.size() * price("clear", ROCK_FEE)
	if money < cost + fee:
		return "err.money"
	money -= cost + fee
	for r in rocks:
		clear_rock(r.x, r.y)
	_add_garage(type, x, y).paid = cost
	_built("garage")
	sfx.emit("place")
	popup.emit(Vector2((x + 1) * CELL, (y + 1) * CELL), "pop.newgarage", Color(1, 1, 1))
	return ""


# ---------------------------------------------------------------- doors / targets
func doors_of(b: Building) -> PackedInt32Array:
	if b.door_ver == net_ver:
		return b.doors
	var list := PackedInt32Array()
	var need_k := access_kind(b)
	for yy in range(b.y, b.y + b.h):
		for xx in range(b.x, b.x + b.w):
			for d in 4:
				var nx: int = xx + DX[d]
				var ny: int = yy + DY[d]
				if not inb(nx, ny):
					continue
				if nx >= b.x and nx < b.x + b.w and ny >= b.y and ny < b.y + b.h:
					continue
				var ni := idx(nx, ny)
				if road[ni] > 0 and (need_k == 0 or road[ni] == need_k) and ctrl[ni] != 3 and not list.has(ni):
					list.append(ni)
	b.doors = list
	b.door_ver = net_ver
	return list


## The garages a car may drive to: door cell -> garages behind it. `keep` stays allowed even if it is closing or full
## (a car on its way there finishes its trip when there is no better garage).
func _garage_targets(type: int, strict: bool, keep: Building = null) -> Dictionary:
	var t := {}
	for b in garages:
		if b.type != type:
			continue
		if strict:
			if b.used() >= b.cap() or b.closing:
				continue
		elif b != keep and (b.closing or b.used() + b.incoming >= b.cap() + 2):
			continue
		for dc in doors_of(b):
			if t.has(dc):
				t[dc].append(b)
			else:
				t[dc] = [b]
	return t


## How much driving a queue at this garage is worth avoiding: the seconds a new car would wait there, in path cost units.
## This spreads the cars over all the garages of a type instead of sending everyone to the nearest one.
func garage_penalty(b: Building, own: Building = null) -> int:
	var n: int = b.used() + b.incoming - (1 if b == own else 0)
	var pen: float = float(maxi(n, 0)) * 6.0
	if n >= b.bays:
		var speed: float = (1.0 + 0.3 * float(b.turbo)) * perk_speed * float(b.bays)
		pen += float(n + 1 - b.bays) * float(D.TYPES[b.type]["time"]) / speed * COST_PER_SEC
	if b.closing:
		pen += 5000.0
	return int(pen)


func _pick_garage(list: Array, own: Building = null) -> Building:
	var best: Building = list[0]
	var bp := garage_penalty(best, own)
	for g in list:
		var p := garage_penalty(g, own)
		if p < bp:
			best = g
			bp = p
	return best


func _penalties(targets: Dictionary, own: Building = null) -> Dictionary:
	var pen := {}
	for cell in targets:
		pen[cell] = garage_penalty(_pick_garage(targets[cell], own), own)
	return pen


# ---------------------------------------------------------------- pathfinding
func _hpush(k: int, v: int) -> void:
	if _hn >= _hk.size():
		_hk.resize(_hn * 2)
		_hv.resize(_hn * 2)
	var i := _hn
	_hn += 1
	while i > 0:
		var p := (i - 1) >> 1
		if _hk[p] <= k:
			break
		_hk[i] = _hk[p]
		_hv[i] = _hv[p]
		i = p
	_hk[i] = k
	_hv[i] = v


func _hpop() -> void:
	_pk = _hk[0]
	_pv = _hv[0]
	_hn -= 1
	if _hn > 0:
		var k := _hk[_hn]
		var v := _hv[_hn]
		var i := 0
		while true:
			var l := i * 2 + 1
			if l >= _hn:
				break
			var r := l + 1
			var m := l if (r >= _hn or _hk[l] <= _hk[r]) else r
			if _hk[m] >= k:
				break
			_hk[i] = _hk[m]
			_hv[i] = _hv[m]
			i = m
		_hk[i] = k
		_hv[i] = v


## Rebuilds everything the cars need to know about the roads. Runs once after every change of the network.
## A one-way tile may never be driven AGAINST its arrow; joining it from a side street and turning off it are fine.
func _refresh_net() -> void:
	_net_seen = net_ver
	_nb.fill(0)
	_adj.fill(-1)
	_step.fill(0)
	_comp.fill(-1)
	var cells: Array = []
	for i in NCELLS:
		if road[i] == 0:
			continue
		cells.append(i)
		var x := i % COLS
		var ow: int = int(oneway[i]) - 1
		var n := 0
		for d in 4:
			var ni: int = i + DI[d]
			if ni < 0 or ni >= NCELLS or (d == 0 and x == COLS - 1) or (d == 1 and x == 0) or road[ni] == 0:
				continue
			n += 1
			if (ow >= 0 and d == (ow ^ 1)) or (oneway[ni] > 0 and d == ((int(oneway[ni]) - 1) ^ 1)):
				continue
			_adj[i * 4 + d] = ni
		_nb[i] = n
	var comp := 0
	for i in cells:
		var c: int = 10 if road[i] == 1 else 6
		if oneway[i] > 0:
			c -= 2
		if rail[i] > 0:
			c += 4
		match ctrl[i]:
			1:
				c += 9
			2:
				c += 4
			3:
				c += 3
			_:
				if _nb[i] >= 3:
					c += 2
		_step[i] = c
		if _comp[i] >= 0:
			continue
		var stack: Array = [i]
		_comp[i] = comp
		while not stack.is_empty():
			var q: int = stack.pop_back()
			var qx := q % COLS
			for d in 4:
				var ni: int = q + DI[d]
				if ni < 0 or ni >= NCELLS or (d == 0 and qx == COLS - 1) or (d == 1 and qx == 0) or road[ni] == 0 or _comp[ni] >= 0:
					continue
				_comp[ni] = comp
				stack.append(ni)
		comp += 1


## Cars standing or driving on every cell (a crowded street is worth a small detour).
func _refresh_load() -> void:
	_load_t = time
	_load.fill(0)
	for c in cars:
		if not c.released:
			_load[c.cur] += 1
		if c.nxt >= 0:
			_load[c.nxt] += 1


## starts: Array of states (cell*4 + incoming dir). targets: Dictionary cell -> garages. `pen`: optional extra cost of
## stopping at a target cell (a queue there), so a free garage further away can win over a crowded one next door.
## Returns Array of cells to drive through (excluding the start cell), or null. Sets last_cost and last_start.
func find_path(starts: Array, targets: Dictionary, pen: Dictionary = {}):
	if _net_seen != net_ver:
		_refresh_net()
	# no target in the same piece of the network: there is no way, do not search the whole town
	var reach := {}
	for s in starts:
		reach[_comp[s >> 2]] = true
	var possible := false
	for cell in targets:
		if reach.has(_comp[cell]):
			possible = true
			break
	if not possible:
		return null
	if _load_t != time:
		_refresh_load()
	var dark: bool = time < blackout_until
	_dist.fill(BIG)
	_hn = 0
	for s in starts:
		_dist[s] = 0
		_prev[s] = -1
		_hpush(0, s)
	var best := BIG
	var best_s := -1
	while _hn > 0:
		_hpop()
		var cost := _pk
		if cost >= best:
			break
		var s := _pv
		if cost > _dist[s]:
			continue
		var cell := s >> 2
		if targets.has(cell):
			var total: int = cost + int(pen.get(cell, 0))
			if total < best:
				best = total
				best_s = s
		var d := s & 3
		var dead := _nb[cell] <= 1
		var is_bridge := ctrl[cell] == 3
		var base := cell * 4
		for nd in 4:
			var ni := _adj[base + nd]
			if ni < 0 or (nd == (d ^ 1) and not dead) or (is_bridge and nd != d) or blocked[ni] > time:
				continue
			var nc: int = cost + _step[ni] + _load[ni] * 4
			if dark and ctrl[ni] == 1:
				nc -= 6
			var ns := ni * 4 + nd
			if nc < _dist[ns]:
				_dist[ns] = nc
				_prev[ns] = s
				_hpush(nc, ns)
	if best_s < 0:
		return null
	var out: Array = []
	var cur := best_s
	while _prev[cur] != -1:
		out.append(cur >> 2)
		cur = _prev[cur]
	out.reverse()
	last_start = cur
	last_cost = best
	return out


# ---------------------------------------------------------------- update
func update(dt: float) -> void:
	if over:
		return
	time += dt
	if interest > 0.0:
		_int_acc += interest * dt
		if _int_acc >= 1.0:
			money += int(_int_acc)
			_int_acc -= float(int(_int_acc))
	_update_events(dt)
	_update_perks(dt)
	_update_growth(dt)
	_update_landmarks(dt)
	_update_venue(dt)
	_update_houses(dt)
	tram.update(self, dt)
	for e in services:
		e.update(self, dt)
	commute.update(self, dt)
	_update_cars(dt)
	_update_heat(dt)
	_update_busy(dt)
	_update_crashes()
	_update_garages(dt)
	_check_end()


func _update_events(dt: float) -> void:
	if not st["events"]:
		return
	_event_t -= dt
	if _event_t > 0.0:
		return
	_event_t = rng.randf_range(38.0, 60.0)
	var kinds: Array = ["works"]
	if st.get("power_cut", false) and not has_generator:
		kinds.append("power")
		kinds.append("power")
	if st.get("festival", false):
		kinds.append("festival")
		kinds.append("festival")
	var kind: String = kinds[rng.randi() % kinds.size()]
	if kind == "power":
		blackout_until = time + 16.0
		toast.emit("toast.blackout")
		popup.emit(Vector2((area.position.x + area.size.x * 0.5) * CELL, (area.position.y + 1) * CELL), "pop.blackout", Color(1.0, 0.85, 0.3))
		sfx.emit("poweroff")
		return
	if kind == "festival":
		festival_until = time + 26.0
		toast.emit("toast.festival")
		popup.emit(Vector2((area.position.x + area.size.x * 0.5) * CELL, (area.position.y + 1) * CELL), "pop.festival", Color(1.0, 0.5, 0.9))
		return
	var cands: Array = []
	for i in NCELLS:
		if road[i] > 0 and ctrl[i] == 0 and rail[i] == 0 and nbr_count(i) == 2:
			cands.append(i)
	if cands.is_empty():
		return
	var pick: int = cands[rng.randi() % cands.size()]
	blocked[pick] = time + 22.0
	net_ver += 1
	toast.emit("toast.roadworks")
	popup.emit(center(pick), "pop.roadworks", Color(1.0, 0.8, 0.2))


# ---------------------------------------------------------------- perks (roguelite cards)
func _perk_gap() -> float:
	var day: float = float(st["duration"]) if st["duration"] > 0 else 0.0
	return (day * 0.22 if day > 0.0 else 85.0) * perk_freq


func _update_perks(dt: float) -> void:
	if not st.get("perks", false) or not perk_choices.is_empty():
		return
	_perk_t -= dt
	if _perk_t > 0.0:
		return
	_perk_t = _perk_gap()
	_perk_n += 1
	var pool: Array = []
	for k in D.PERKS.keys():
		if _perk_offerable(str(k)):
			pool.append(k)
	var choices: Array = []
	while choices.size() < 3 + perk_extra and not pool.is_empty():
		var k: String = pool[rng.randi() % pool.size()]
		pool.erase(k)
		choices.append(make_choice(k))
	perk_choices = choices


## Can this card be dealt on this stage? (a free-bridge card needs a bridge tool, and so on)
func _perk_offerable(id: String) -> bool:
	var tools: Array = st.get("tools", [])
	var info: Dictionary = D.PERKS[id]
	if id == "pardon" and angry < 2:
		return false
	if id == "lot" and perks_taken.count("lot") >= 2:
		return false
	if id == "f_garage":
		return not types.is_empty() and tools.has("g%d" % int(types[0]))
	if info.has("tool") and not tools.has(str(info["tool"])):
		return false
	return true


## Rolls the rarity of a card (later stages deal slightly better luck) and the random amount that goes with it.
func roll_rarity(min_r: int = 0) -> int:
	var f: float = clampf(float(int(st.get("id", 1))) / 30.0 + perk_luck, 0.0, 2.2)
	var weights: Array = []
	var total := 0.0
	for r in D.RARITY.size():
		var w: float = float(D.RARITY[r]["w"]) * (1.0 + float(r) * 0.4 * f * (1.0 + float(r) * 0.3))
		weights.append(w)
		total += w
	var pick := rng.randf() * total
	var rar := 0
	for r in weights.size():
		pick -= float(weights[r])
		if pick <= 0.0:
			rar = r
			break
		rar = r
	return maxi(rar, min_r)


## One dealt card: {id, r (rarity 0..4), n (amount), t (garage type for a free-garage card)}.
func make_choice(id: String, rarity: int = -1) -> Dictionary:
	var info: Dictionary = D.PERKS[id]
	var r: int = rarity if rarity >= 0 else roll_rarity(int(info.get("min", 0)))
	r = clampi(r, int(info.get("min", 0)), D.RARITY.size() - 1)
	var n := 0
	if info.has("amt"):
		var rg: Array = info["amt"][r]
		n = rng.randi_range(int(rg[0]), int(rg[1]))
	elif info.has("val"):
		n = int(info["val"][r])
		if perk_boost > 1.0:
			n = int(round(float(n) * perk_boost))
	var c := {"id": id, "r": r, "n": n}
	if id == "f_garage":
		var opts: Array = []
		for t in types:
			if (st.get("tools", []) as Array).has("g%d" % int(t)):
				opts.append(int(t))
		c["t"] = opts[rng.randi() % opts.size()] if not opts.is_empty() else 0
	return c


func apply_perk(choice) -> void:
	perk_choices = []
	var c: Dictionary
	if choice is String:
		if not D.PERKS.has(choice):
			return
		c = make_choice(choice, 0)
	else:
		c = choice
	var id: String = str(c.get("id", ""))
	if not D.PERKS.has(id):
		return
	perks_taken.append(id)
	var n: int = int(c.get("n", 0))
	match id:
		"patience":
			perk_patience *= 1.0 + float(n) / 100.0
		"wallet":
			perk_pay *= 1.0 + float(n) / 100.0
		"hands":
			perk_speed *= 1.0 + float(n) / 100.0
		"safety":
			perk_crash *= 1.0 - float(n) / 100.0
		"cash":
			money += n
		"green":
			perk_green += float(n) / 10.0
			net_ver += 0
		"lot":
			for b in buildings:
				if not b.removed and b.kind == "garage":
					b.lot += n
		"calm":
			perk_calm *= 1.0 - float(n) / 100.0
		"insurance":
			shields += n
		"pardon":
			angry = maxi(0, angry - n)
		"crew":
			perk_crew *= 1.0 + float(n) / 100.0
		"f_road":
			_give("road", n)
		"f_avenue":
			_give("avenue", n)
		"f_signal":
			_give("signal", n)
		"f_round":
			_give("round", n)
		"f_bridge":
			_give("bridge", n)
		"f_bay":
			_give("bay", n)
		"f_turbo":
			_give("turbo", n)
		"f_clear":
			_give("clear", n)
		"f_garage":
			_give("g%d" % int(c.get("t", 0)), n)
	sfx.emit("place")


func _give(tool_id: String, n: int) -> void:
	free[tool_id] = int(free.get(tool_id, 0)) + n


## A new house every "every" seconds (+/- 15%) for as long as the stage runs. There is no house limit: growth only pauses
## while the map has no free spot left (try again at the next interval, e.g. after demolishing something).
func _update_growth(dt: float) -> void:
	_grow_t -= dt
	if _grow_t > 0.0:
		return
	_grow_t = float(st["grow"]["every"]) * rng.randf_range(0.85, 1.15)
	var spot := -1
	for _try in 80:
		var x := rng.randi_range(core.position.x + 1, core.end.x - 2)
		var y := rng.randi_range(core.position.y + 1, core.end.y - 2)
		if _house_fits(x, y):
			spot = idx(x, y)
			break
	if spot < 0:                      # a crowded map: random picks can miss the few spots left, so look at every cell
		var free: Array = []
		for y in range(core.position.y + 1, core.end.y - 1):
			for x in range(core.position.x + 1, core.end.x - 1):
				if _house_fits(x, y):
					free.append(idx(x, y))
		if free.is_empty():
			return
		spot = free[rng.randi() % free.size()]
	var nh := _add_house(spot % COLS, spot / COLS)
	nh.build_dur = rng.randf_range(7.0, 9.0)       # a house takes a while: slower than a road or a bridge
	nh.build_t = nh.build_dur
	toast.emit("toast.newhouse")
	popup.emit(center(spot), "pop.newhouse", Color(1, 1, 1))
	sfx.emit("place")


## A free cell with room around it: no building within two cells, nothing being planned / built right beside it.
func _house_fits(x: int, y: int) -> bool:
	var i := idx(x, y)
	if terrain[i] != 0 or road[i] != 0 or bld[i] >= 0 or stop[i] > 0 or is_claimed(i) or beside_rail(x, y, 1, 1):
		return false
	for yy in range(maxi(0, y - 2), mini(ROWS, y + 3)):
		for xx in range(maxi(0, x - 2), mini(COLS, x + 3)):
			if bld[idx(xx, yy)] >= 0:
				return false
			if absi(xx - x) <= 1 and absi(yy - y) <= 1 and is_claimed(idx(xx, yy)):
				return false
	return true


func _update_houses(dt: float) -> void:
	var rm := rush_mult()
	var rp := ramp()
	for b in buildings:
		if b.removed or b.kind == "garage" or b.kind == "service":
			continue
		if b.build_t > 0.0:                  # still being built: no residents yet, no requests
			b.build_t -= dt
			b.snd_t -= dt
			if b.snd_t <= 0.0:
				b.snd_t = rng.randf_range(0.9, 1.6)
				sfx.emit("w_saw" if rng.randf() < 0.25 else "w_hammer")
			if b.build_t <= 0.0:
				b.build_t = 0.0
				b.spawn_t = rng.randf_range(3.0, 6.0)
				net_ver += 1                 # the finished house is drawn into the map
				sfx.emit("place")
				popup.emit(center(idx(b.x, b.y)), "pop.househome", Color(1, 1, 1))
			continue
		if b.kind == "landmark" and not b.unlocked:
			continue
		if b.lm == "venue" and b.pending.is_empty() and doors_of(b).is_empty():
			continue      # a featured venue only calls for service once a road reaches it (it is a bonus, not a trap)
		b.spawn_t -= dt
		if b.spawn_t <= 0.0:
			var fm := 1.7 if time < festival_until else 1.0
			var lmk := 1.8 if b.kind == "landmark" else 1.0
			var burst := 1
			if b.lm == "venue":
				var vd: Dictionary = Venues.def(b.vid)
				lmk = float(vd["gap"])
				burst = int(vd["burst"])
			b.spawn_t = float(st["spawn"]) * lmk * perk_calm * rng.randf_range(0.8, 1.25) / (rp * rm * fm)
			if b.kind != "house" or not tram.take(b):       # (some residents near a station take the tram)
				for _k in burst:
					_spawn_req(b)
		var i := 0
		while i < b.pending.size():
			var r: Req = b.pending[i]
			r.p -= dt
			if r.p <= 0.0:
				b.pending.remove_at(i)
				_angry(center(idx(b.x, b.y)), 2 if (r.em or r.vip) else 1)
			else:
				i += 1
		b.disp_t -= dt
		if b.disp_t <= 0.0 and not b.pending.is_empty():
			b.disp_t = 0.45 if _try_dispatch(b) else 1.0


func _spawn_req(h: Building) -> void:
	if h.pending.size() >= 8:
		return
	var have := {}
	for b in garages:
		if not b.closing:
			have[b.type] = true
	var total := 0.0
	for t in types:
		if have.has(t):
			total += float(st["weights"][t])
	if total <= 0.0:
		return
	var roll := rng.randf() * total
	var chosen: int = types[0]
	for t in types:
		if not have.has(t):
			continue
		roll -= float(st["weights"][t])
		if roll <= 0.0:
			chosen = t
			break
	var r := Req.new()
	r.type = chosen
	r.em = chosen == D.T_ER
	var pk: float = float(st.get("patience_k", 1.15))
	r.pm = (28.0 if r.em else 56.0) * pk
	if not r.em:
		var vc: float = float(st.get("vip", 0.0)) * (2.0 if time < festival_until else 1.0)
		if vc > 0.0 and rng.randf() < vc:
			r.vip = true
			r.pm = 41.0 * pk
		var cc: float = float(st.get("combo", 0.0))
		if cc > 0.0 and not r.vip and rng.randf() < cc:
			var opts: Array = []
			for t in types:
				if t != chosen and t != D.T_ER and have.has(t):
					opts.append(t)
			if not opts.is_empty():
				r.then = opts[rng.randi() % opts.size()]
				r.pm = 72.0 * pk
	if h.kind == "landmark" and h.lm == "venue":
		var vd: Dictionary = Venues.def(h.vid)
		r.then = -1
		r.vip = bool(vd.get("vip", false))
		r.mult = 1.0 if r.vip else float(vd["mult"])
		r.pm = ((40.0 if r.vip else 72.0) if not r.em else 30.0) * pk * float(vd["pat"])
	elif h.kind == "landmark":
		r.vip = false
		r.then = -1
		r.mult = 2.5
		r.pm = (82.0 if not r.em else 34.0) * pk
	r.pm *= perk_patience
	r.p = r.pm
	r.born = time
	h.pending.append(r)
	req_count += 1


## Somebody gave up waiting. `n` counts for the limit of the stage; tram passengers (`tram_guest`) do not touch the stars.
func _angry(pos: Vector2, n: int, tram_guest: bool = false) -> void:
	angry += n
	if not tram_guest:
		upset += 1
	popup.emit(pos, "pop.angry" if n == 1 else "pop.missed", Color(1.0, 0.35, 0.3))
	sfx.emit("angry")


## Best trip from any of these door cells to a garage: {path, door, dir}, or {} when there is no way right now.
func _best_trip(doors: PackedInt32Array, targets: Dictionary) -> Dictionary:
	var starts: Array = []
	for door in doors:
		if blocked[door] <= time:
			for d in 4:
				starts.append(door * 4 + d)
	if starts.is_empty():
		return {}
	var path = find_path(starts, targets, _penalties(targets))
	if path == null:
		return {}
	var door: int = last_start >> 2
	var fd := -1
	if path.is_empty():
		for q in 4:
			if slot_car[door * 4 + q] == null:
				fd = q
				break
	else:
		fd = dir_between(door, path[0])
	if fd < 0 or slot_car[door * 4 + fd] != null:
		return {"busy": true}
	return {"path": path, "door": door, "dir": fd}


## Puts a new car on the road at the start of its trip.
func _launch(c: Car, trip: Dictionary, targets: Dictionary) -> void:
	var door: int = trip["door"]
	var fd: int = trip["dir"]
	c.id = _next_id
	c.speeder = radar_count > 0 and not c.em and not c.stage2 and _drng.randf() < SPEEDERS
	_next_id += 1
	c.cur = door
	c.dir = fd
	c.ndir = fd
	c.path = trip["path"]
	c.ver = net_ver
	c.off_from = lane_off(fd)
	c.off_to = c.off_from
	c.ang_from = dir_vec(fd).angle()
	c.ang_to = c.ang_from
	c.pos = center(door) + c.off_to
	c.angle = c.ang_to
	var final_cell: int = door if c.path.is_empty() else c.path.back()
	if targets.has(final_cell):
		c.garage = _pick_garage(targets[final_cell])
		c.garage.incoming += 1
	slot_car[door * 4 + fd] = c
	cars.append(c)


## Sends the first waiting request on its way. False = no route right now (ask again a little later).
func _try_dispatch(h: Building) -> bool:
	var doors := doors_of(h)
	if doors.is_empty():
		return false
	var req: Req = h.pending[0]
	for r in h.pending:
		if r.em:
			req = r
			break
	var targets := _garage_targets(req.type, false)
	if targets.is_empty():
		return false
	var trip := _best_trip(doors, targets)
	if not trip.has("path"):
		return trip.has("busy")
	var c := Car.new()
	c.type = req.type
	c.em = req.em
	c.vip = req.vip
	c.then = req.then
	c.mult = req.mult
	c.p = req.p
	c.pm = req.pm
	c.born = req.born
	_launch(c, trip, targets)
	h.pending.erase(req)
	return true


## A private car sets off from one building to another (see commute.gd).
func launch_commuter(from: Building, to: Building, look: int) -> bool:
	var targets := {}
	for d in doors_of(to):
		targets[d] = [to]
	var trip := _best_trip(doors_of(from), targets)
	if not trip.has("path") or (trip["path"] as Array).size() < 3:
		return false
	var c := Car.new()
	c.goal = to
	c.type = look
	c.born = time
	_launch(c, trip, {})
	return true


## How the traffic is on every road cell, for the traffic view: standing cars weigh much more than driving ones.
func _update_heat(dt: float) -> void:
	_heat_t += dt
	if _heat_t < 0.5:
		return
	var keep := exp(-_heat_t / HEAT_TAU)
	_heat_t = 0.0
	var now := {}
	for c in cars:
		var slow: bool = c.v < 0.5 or c.crash_until >= 0.0
		now[c.cur] = float(now.get(c.cur, 0.0)) + (1.0 if slow else 0.3)
		if c.nxt >= 0:
			now[c.nxt] = float(now.get(c.nxt, 0.0)) + 0.15
	for i in NCELLS:
		if heat[i] > 0.0 or now.has(i):
			heat[i] = 0.0 if road[i] == 0 else heat[i] * keep + minf(float(now.get(i, 0.0)), 2.0) * (1.0 - keep) * 1.5


# ---------------------------------------------------------------- cars
func _remove_car(c: Car) -> void:
	if c.goal != null:
		commute.on_road -= 1
	if c.nxt >= 0:
		var k: int = c.nxt * 4 + c.ndir
		if slot_car[k] == c:
			slot_car[k] = null
	var k2: int = c.cur * 4 + c.dir
	if slot_car[k2] == c:
		slot_car[k2] = null
	if c.garage != null:
		c.garage.incoming -= 1
		c.garage = null
	cars.erase(c)


func _update_cars(dt: float) -> void:
	if _net_seen != net_ver:
		_refresh_net()
	var gone: Array = []
	for c in cars:
		if _update_car(c, dt):
			gone.append(c)
	for c in gone:
		_remove_car(c)


func _update_car(c: Car, dt: float) -> bool:
	if c.crash_until >= 0.0:
		return time >= c.crash_until
	c.cd -= dt
	var yields: bool = amb.hears(c.pos) or fire.hears(c.pos)
	c.pull = move_toward(c.pull, 1.0 if yields else 0.0, dt * 2.6)
	if not yields and c.goal == null:          # nobody loses patience while the ambulance passes
		c.p -= dt
	if c.p <= 0.0:
		_angry(c.pos, 2 if (c.em or c.vip) else 1)
		return true
	if c.nxt >= 0:
		var spd := 2.5 * speed_mul
		if c.em:
			spd *= 1.3
		if road[c.cur] == 2 and road[c.nxt] == 2:
			spd *= 1.6
		if ctrl[c.cur] == 2 or ctrl[c.nxt] == 2:
			spd *= 0.75
		if oneway[c.cur] > 0 and oneway[c.nxt] > 0:
			spd *= 1.25
		if c.vip:
			spd *= 1.1
		if c.speeder:
			spd *= 1.35
		var target: float = spd
		if c.ndir != c.dir:
			target *= 0.7                                   # slow through the turn
		if c.t > 0.4:
			if c.path.is_empty():
				target *= 0.6                               # rolling up to the garage door
			else:
				var nn: int = c.path[0]
				var ndd := dir_between(c.nxt, nn)
				if ndd < 0 or road[nn] == 0 or not _can_enter(c, nn, ndd):
					target = minf(target, 0.35)             # brake early for a queue or a red light
		if c.v < target:
			c.v = minf(target, c.v + 4.2 * dt)
		else:
			c.v = maxf(target, c.v - 6.5 * dt)
		c.t += dt * c.v
		if c.t >= 0.5 and not c.released:
			var k: int = c.cur * 4 + c.dir
			if slot_car[k] == c:
				slot_car[k] = null
			c.released = true
		if c.t >= 1.0:
			c.cur = c.nxt
			c.dir = c.ndir
			c.nxt = -1
			c.t = 0.0
			c.released = false
			c.off_from = c.off_to
			c.ang_from = c.ang_to
			_check_speed(c)
		_update_car_pos(c)
		if c.nxt >= 0:
			return false
	# at rest on c.cur
	if c.goal != null and (c.path.is_empty() or c.wait > Commute.GIVE_UP):
		return true                                         # at work / at home (or the driver gave up)
	if c.path.is_empty():
		if _try_enter_garage(c, dt):
			return true
		_update_car_pos(c)
		return false
	if c.ver != net_ver and c.cd <= 0.0:
		c.cd = 0.6 + rng.randf() * 0.6
		_repath(c, false)
		if c.path.is_empty():
			return false
	var nxt: int = c.path[0]
	var nd := dir_between(c.cur, nxt)
	if nd < 0 or road[nxt] == 0:
		if c.cd <= 0.0:
			c.cd = 1.0
			_repath(c, false)
		return false
	if _can_enter(c, nxt, nd):
		c.path.pop_front()
		c.nxt = nxt
		c.ndir = nd
		c.t = 0.0
		c.released = false
		c.wait = 0.0
		c.honked = false
		c.off_from = c.off_to
		c.off_to = lane_off(nd)
		c.ang_from = c.ang_to
		c.ang_to = c.ang_from + angle_difference(c.ang_from, dir_vec(nd).angle())
		slot_car[nxt * 4 + nd] = c
		if _nb[nxt] >= 3 and c.goal == null:
			_count_flow(nxt, nd >> 1)
		_update_car_pos(c)
	elif yields:
		c.v = 0.0
		_update_car_pos(c)
	else:
		c.v = 0.0
		c.wait += dt
		if c.wait > 3.0 and not c.honked:           # stuck in a jam for a while: some drivers lean on the horn
			c.honked = true
			if rng.randf() < 0.5:
				sfx.emit("w_horn")
		if c.wait > 3.5 and c.cd <= 0.0:
			c.cd = 2.5
			_repath(c, false)
	return false


func _update_car_pos(c: Car) -> void:
	var a := center(c.cur)
	if c.nxt >= 0:
		var b := center(c.nxt)
		var tt := clampf(c.t, 0.0, 1.0)
		c.pos = a.lerp(b, tt) + c.off_from.lerp(c.off_to, clampf(tt * 2.5, 0.0, 1.0))
		c.angle = lerpf(c.ang_from, c.ang_to, clampf(tt * 3.0, 0.0, 1.0))
	else:
		c.pos = a + c.off_to
		c.angle = c.ang_to
	if c.pull > 0.0:                       # over to the kerb
		c.pos += Vector2.from_angle(c.angle).orthogonal() * -PULL * c.pull


## A driver who hears the siren stops, but never in the middle of a junction or on the tram track.
func _makes_way(c: Car, ni: int) -> bool:
	var e = amb if amb.hears(c.pos) else (fire if fire.hears(c.pos) else null)
	if e == null:
		return false
	var at: int = c.nxt if c.nxt >= 0 else c.cur
	return (_nb[at] < 3 and rail[at] == 0) or e.at_cell(ni)


func _can_enter(c: Car, ni: int, nd: int) -> bool:
	if (amb.on or fire.on) and _makes_way(c, ni):
		return false
	if slot_car[ni * 4 + nd] != null:
		return false
	if blocked[ni] > time:
		return false
	if rail[ni] > 0:                    # a level crossing: not while a tram comes, and only when there is room behind it
		if tram.closed.has(ni):
			return false
		if c.path.size() >= 2 and c.path[0] == ni:
			var on: int = c.path[1]
			var od := dir_between(ni, on)
			if od >= 0 and road[on] > 0 and rail[on] == 0 and not _can_enter(c, on, od):
				return false
	var ct := ctrl[ni]
	var axis := nd >> 1
	if ct == 1 and time >= blackout_until:
		if not c.em and not green(ni, axis):
			return false
		for od in 4:
			if (od >> 1) != axis and slot_car[ni * 4 + od] != null:
				return false
	elif ct == 2:
		var n := 0
		for od in 4:
			if slot_car[ni * 4 + od] != null:
				n += 1
		if n >= 3:
			return false
	elif (ct == 0 or ct == 1) and _nb[ni] >= 3:
		# never drive into a junction that holds a wrecked car; at a quiet junction give way to crossing cars too
		var yields: bool = ct == 0 and _busy[ni] == 0
		for od in 4:
			var o = slot_car[ni * 4 + od]
			if o != null and (o.crash_until >= 0.0 or (yields and (od >> 1) != axis)):
				return false
	return true


func _adjacent_to(cell: int, g: Building) -> bool:
	return doors_of(g).has(cell)


func _repath(c: Car, strict: bool) -> bool:
	if c.goal != null:
		var to := {}
		for d in doors_of(c.goal):
			to[d] = true
		var way = null if c.goal.removed else find_path([c.cur * 4 + c.dir], to)
		c.path = way if way != null else []
		c.ver = net_ver
		return way != null
	var targets := _garage_targets(c.type, strict, null if strict else c.garage)
	if targets.is_empty():
		return false
	var res = find_path([c.cur * 4 + c.dir], targets, _penalties(targets, c.garage))
	if res == null:
		if not strict:
			c.path = []
			if c.garage != null:
				c.garage.incoming -= 1
				c.garage = null
			c.ver = net_ver
		return false
	c.path = res
	c.ver = net_ver
	var final_cell: int = c.cur if res.is_empty() else res.back()
	var g := _pick_garage(targets[final_cell], c.garage)
	if g != c.garage:
		if c.garage != null:
			c.garage.incoming -= 1
		c.garage = g
		g.incoming += 1
	return true


func _try_enter_garage(c: Car, dt: float) -> bool:
	var g := c.garage
	if g == null or g.removed or not _adjacent_to(c.cur, g):
		if c.cd <= 0.0:
			c.cd = 1.0
			_repath(c, false)
		return false
	if g.used() < g.cap():
		var k: int = c.cur * 4 + c.dir
		if slot_car[k] == c:
			slot_car[k] = null
		g.incoming -= 1
		c.garage = null
		var entry := {"t": 0.0, "tot": float(D.TYPES[g.type]["time"]), "born": c.born, "em": c.em,
			"vip": c.vip, "then": c.then, "stage2": c.stage2, "mult": c.mult}
		if g.active.size() < g.bays:
			g.active.append(entry)
		else:
			g.parked.append(entry)
		g.flash = 0.6
		sfx.emit("enter")
		return true
	c.wait += dt
	if c.wait > 2.5:
		c.wait = 0.0
		_repath(c, true)
	return false


func _update_garages(dt: float) -> void:
	for b in garages:
		b.flash = maxf(0.0, b.flash - dt * 2.0)
		var spd := (1.0 + 0.3 * float(b.turbo)) * perk_speed
		if not b.out.is_empty():
			_release_combo(b, dt)
		var i := 0
		while i < b.active.size():
			var a: Dictionary = b.active[i]
			a["t"] += dt * spd
			if a["t"] >= a["tot"]:
				b.active.remove_at(i)
				_finish_service(b, a)
			else:
				i += 1
		while b.active.size() < b.bays and not b.parked.is_empty():
			b.active.append(b.parked.pop_front())


func _finish_service(b: Building, a: Dictionary) -> void:
	b.flash = 1.0
	var pos := Vector2((b.x + 1) * CELL, b.y * CELL)
	var base: int = D.TYPES[b.type]["pay"]
	if int(a.get("then", -1)) >= 0 and not bool(a.get("stage2", false)):
		# combo: first stop done, the car comes out again and heads for its second garage
		var pay1 := int(round(base * perk_pay))
		money += pay1
		popup.emit(pos, "+$%d" % pay1, Color(0.55, 1.0, 0.6))
		sfx.emit("cash")
		b.out.append(a)
		_release_combo(b)
		return
	var mult := 1.0
	if bool(a.get("vip", false)):
		mult = 3.0
		vip_served += 1
	if bool(a.get("stage2", false)):
		mult = 1.6
		combo_served += 1
	mult *= float(a.get("mult", 1.0))
	var pay: int = int(round(base * mult * perk_pay))
	money += pay
	served += 1
	wait_sum += time - float(a["born"])
	popup.emit(pos, "+$%d" % pay, Color(1.0, 0.9, 0.35) if mult > 1.0 else Color(0.55, 1.0, 0.6))
	sfx.emit("cash")


## Put waiting combo cars back on the road (needs a free door slot).
func _release_combo(b: Building, dt: float = 0.0) -> void:
	var doors := doors_of(b)
	var i := 0
	while i < b.out.size():
		var a: Dictionary = b.out[i]
		a["wait"] = float(a.get("wait", 0.0)) + dt
		a["try"] = float(a.get("try", 0.0)) - dt
		if float(a["try"]) <= 0.0:
			a["try"] = 0.3
			var then: int = int(a["then"])
			var targets := _garage_targets(then, false)
			var trip: Dictionary = {} if targets.is_empty() or doors.is_empty() else _best_trip(doors, targets)
			if trip.has("path"):
				var c := Car.new()
				c.type = then
				c.stage2 = true
				c.pm = 40.0 * perk_patience
				c.p = c.pm
				c.born = float(a["born"])
				_launch(c, trip, targets)
				b.out.remove_at(i)
				continue
		if float(a["wait"]) > 30.0:
			# nowhere to go: the driver gives up and leaves unhappy
			b.out.remove_at(i)
			_angry(Vector2((b.x + 1) * CELL, b.y * CELL), 1)
		else:
			i += 1


# ---------------------------------------------------------------- junctions
## Counts a car that drives into a junction (per axis; old traffic fades away).
func _count_flow(i: int, axis: int) -> void:
	var k := i * 2 + axis
	_flow[k] = _flow[k] * exp((_flow_t[k] - time) / FLOW_TAU) + 1.0
	_flow_t[k] = time


func _flow_now(k: int) -> float:
	return _flow[k] * exp((_flow_t[k] - time) / FLOW_TAU)


## Which open junctions carry so much crossing traffic that they need a signal, a roundabout or a bridge?
## At all the others the drivers simply give way to each other.
func _update_busy(dt: float) -> void:
	_busy_t -= dt
	if _busy_t > 0.0:
		return
	_busy_t = 0.8
	if _net_seen != net_ver:
		_refresh_net()
	busy_cells.clear()
	for i in NCELLS:
		if _nb[i] < 3 or ctrl[i] != 0:
			_busy[i] = 0
			continue
		var cross: float = _flow_now(i * 2) * _flow_now(i * 2 + 1)
		if cross >= (BUSY_OFF if _busy[i] == 1 else BUSY_ON):
			_busy[i] = 1
			busy_cells.append(i)
		else:
			_busy[i] = 0


func junction_busy(i: int) -> bool:
	return _busy[i] == 1


func _update_crashes() -> void:
	var buckets := {}
	for c in cars:
		if c.crash_until >= 0.0 or c.goal != null or c.pull > 0.0:      # (private drivers are careful, and so is everybody who hears the siren)
			continue
		var cx := clampi(int(c.pos.x / CELL), 0, COLS - 1)
		var cy := clampi(int(c.pos.y / CELL), 0, ROWS - 1)
		var ci := cy * COLS + cx
		var cct := ctrl[ci]
		if road[ci] == 0 or cct >= 2 or (cct == 1 and time >= blackout_until) or (cct == 0 and _busy[ci] == 0) or _nb[ci] < 3:
			continue
		if buckets.has(ci):
			buckets[ci].append(c)
		else:
			buckets[ci] = [c]
	var r := 9.0 * crash_mul * perk_crash
	for ci in buckets:
		var list: Array = buckets[ci]
		if list.size() < 2:
			continue
		var ctr := center(ci)
		for i in list.size():
			for j in range(i + 1, list.size()):
				var a: Car = list[i]
				var b: Car = list[j]
				if a.crash_until >= 0.0 or b.crash_until >= 0.0:
					continue
				var aa: int = (a.ndir if a.nxt >= 0 else a.dir) >> 1
				var ba: int = (b.ndir if b.nxt >= 0 else b.dir) >> 1
				if aa == ba:
					continue
				if a.pos.distance_to(ctr) < r and b.pos.distance_to(ctr) < r:
					_crash(a, b)


func _crash(a: Car, b: Car) -> void:
	a.crash_until = time + 7.5
	b.crash_until = time + 7.5
	var mid := (a.pos + b.pos) * 0.5
	if shields > 0:
		shields -= 1
		popup.emit(mid, "pop.insured", Color(0.6, 0.9, 1.0))
	else:
		accidents += 1
	crashed.emit(mid)
	popup.emit(mid, "pop.crash", Color(1.0, 0.3, 0.2))
	sfx.emit("crash")


func _check_end() -> void:
	if over:
		return
	if int(st["goal"]) > 0 and served >= int(st["goal"]):
		_finish(true, "")
	elif accidents >= int(st["max_acc"]):
		_finish(false, "lose.acc")
	elif angry >= int(st["max_angry"]):
		_finish(false, "lose.angry")
	elif traffic() >= int(st["max_cars"]):
		_finish(false, "lose.gridlock")
	elif int(st["duration"]) > 0 and time >= float(st["duration"]):
		if st.get("score_mode", false):
			_finish(true, "")
		else:
			_finish(false, "lose.time")


func _finish(w: bool, reason: String) -> void:
	over = true
	win = w
	lose_reason = reason
	ended.emit(w)
