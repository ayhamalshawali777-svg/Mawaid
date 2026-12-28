extends RefCounted
## The two emergency services of the town. Both work in the same way: every now and then somebody falls ill (or a house catches fire).
## The ambulance leaves the hospital (the fire engine leaves the fire station) with its siren on and has to be at the door before the
## countdown runs out. There the crew works for a while, then the vehicle drives home and into its bay.
## Cars that hear the siren pull over and stop, whatever direction they come from, so it drives through the middle; what holds it
## up is a long way round, roadworks and a closed level crossing. Everybody who is not reached in time costs one star at the end of
## the stage (never the last one). When the hospital has no road to the house nobody can set off: then the countdown runs for the
## player, who has to connect it. Only one of the two is out at a time.

const D = preload("res://scripts/core/data.gd")
const CELL := D.CELL
const LAST := 70.0                 # none in the last seconds of a stage
const HEAR := 5.2 * CELL           # how far the siren is heard
const SLACK := 1.12                # the countdown: the time the way takes, times this, plus SPARE ...
const FAIR := 1.7                  # ... or the time for the straight distance times this: short ways are rewarded
const SPARE := 7.0
const REST := 22.0                 # after one emergency the town has a rest before the next
const CALL := 75.0                 # seconds to connect the hospital when it has no road
const LEAVE := 1.7                 # seconds from the bay to the road
const DEEP := 1.87                 # the bay lies this many cells behind the road
const ASIDE := 15.5                # px: at the house it stands at the kerb, the street stays open

## first: seconds until the first one of a stage, gap: between two, speed: cells a second (a car drives 2.5), care: seconds at the house
const KINDS := {
	"amb": {"home": "hospital", "first": 75.0, "gap": [95.0, 140.0], "speed": 3.7, "care": 7.0, "pay": 45, "salt": 17},
	"fire": {"home": "firestation", "first": 125.0, "gap": [130.0, 180.0], "speed": 3.5, "care": 9.0, "pay": 60, "salt": 23},
}

var kind := "amb"
var on := false
var state := ""                    # call (no road yet) | go | care | back | in
var house = null                   # where help is needed
var base = null                    # the hospital / fire station (null: the emergency garages do the job)
var left := 0.0
var most := 1.0
var path: Array = []
var cur := -1
var nxt := -1
var dir := 0
var t := 0.0
var pos := Vector2.ZERO
var angle := 0.0
var saved := 0
var missed := 0
var late := false                  # did not get there in time
var yard := 0.0                    # 1 = in its bay, 0 = on the road
var bay := Vector2.ZERO            # the bay it left, or drives into
var aside := 0.0                   # 1 = parked at the kerb of the house
var flames := 0.0                  # how much the house burns (fire only)
var _k: Dictionary = KINDS["amb"]
var _turn := 0.0
var _care := 0.0
var _next := 0.0
var _ver := -1
var _stuck := 0.0
var _retry := 0.0
var _rng := RandomNumberGenerator.new()


func _init(what: String = "amb") -> void:
	kind = what
	_k = KINDS[what]


func setup(_sim, seed_val: int) -> void:
	_rng.seed = seed_val * int(_k["salt"]) + 911
	_next = float(_k["first"]) + _rng.randf_range(0.0, 25.0)


## Is the vehicle outside?
func out() -> bool:
	return on and state != "call"


## Does it drive with its siren on?
func siren() -> bool:
	return on and state == "go" and (not late or kind == "fire")


## Does somebody at this place have to make way?
func hears(at: Vector2) -> bool:
	return on and (state == "go" or state == "back") and yard < 0.6 and at.distance_squared_to(pos) < HEAR * HEAR


## Is the vehicle on this cell, or about to be?
func at_cell(i: int) -> bool:
	return out() and (cur == i or nxt == i)


## How far the crew is with its work at the house: 0..1.
func done() -> float:
	return 1.0 - clampf(_care / float(_k["care"]), 0.0, 1.0) if state == "care" else 0.0


func update(sim, dt: float) -> void:
	if not bool(sim.st.get(kind, false)):
		return
	if kind == "fire":
		if on and (state == "go" or state == "call"):
			flames = move_toward(flames, 1.0, dt * 0.16)
		elif on and state == "care":
			flames = minf(flames, 1.0 - smoothstep(0.1, 0.95, done()))
		else:
			flames = move_toward(flames, 0.0, dt * 0.2)
	if not on:
		_next -= dt
		if _next <= 0.0:
			_next = 6.0
			var d: float = float(sim.st["duration"])
			if (d <= 0.0 or d - sim.time > LAST) and sim.emergency() == null and _start(sim):
				_next = _rng.randf_range(_k["gap"][0], _k["gap"][1])
		return
	if house == null or house.removed:
		_end(sim)
		return
	match state:
		"call":
			left -= dt
			_retry -= dt
			if _retry <= 0.0:
				_retry = 0.5
				var found := _trip(sim, house)
				if not found.is_empty():
					_leave(sim, found)
					return
			if left <= 0.0:
				_miss(sim)
				_end(sim)
			return
		"go":
			if not late:
				left -= dt
				if left <= 0.0:
					_miss(sim)
		"care":
			aside = move_toward(aside, 1.0 if _care > 0.0 else 0.0, dt * 1.3)
			_kerb(sim)
			if aside >= 1.0 or _care < float(_k["care"]):
				_care -= dt
			if _care <= 0.0 and aside <= 0.0:
				state = "back"
				_ver = sim.net_ver
				path = _way(sim, cur, _homes(sim))
				if path.is_empty() and not _homes(sim).has(cur):
					_end(sim)
			return
		"in":
			yard = move_toward(yard, 1.0, dt / LEAVE)
			_roll(sim)
			if yard >= 1.0:
				_end(sim)
			return
	if yard > 0.0:
		yard = move_toward(yard, 0.0, dt / LEAVE)
		_roll(sim)
		return
	_drive(sim, dt)


func _end(sim) -> void:
	on = false
	state = ""
	yard = 0.0
	aside = 0.0
	for e in sim.services:
		e._next = maxf(e._next, REST)


func _miss(sim) -> void:
	late = true
	missed += 1
	if state == "go" and kind == "amb":            # (the fire engine drives on: the house still burns)
		state = "back"
		if yard <= 0.0:
			path = _way(sim, nxt if nxt >= 0 else cur, _homes(sim))
	sim.popup.emit(sim.center(sim.idx(house.x, house.y)), "pop.%s_late" % kind, Color(1.0, 0.35, 0.3))
	sim.toast.emit("toast.%s_late" % kind)
	sim.sfx.emit("amb_late")


# ------------------------------------------------------------------ the building
## Its doors by the side they are on: {direction from the building: [road cells]}
func _sides(sim, b) -> Dictionary:
	var out_ := {}
	for c in sim.doors_of(b):
		var d := side_of(b, c)
		if not out_.has(d):
			out_[d] = []
		out_[d].append(c)
	return out_


## 0 right, 1 left, 2 below, 3 above (as in sim.dir_vec)
static func side_of(b, c: int) -> int:
	var x: int = c % D.COLS
	var y: int = c / D.COLS
	if x >= b.x + b.w:
		return 0
	if x < b.x:
		return 1
	return 2 if y >= b.y + b.h else 3


## Where the vehicle starts and ends: in front of its building; without one the emergency garages, then any other garage.
func _homes(sim) -> Dictionary:
	var best := {}
	if base != null:
		var s := _sides(sim, base)
		if s.has(base.front):
			for c in s[base.front]:
				best[c] = true
			return best
		for c in sim.doors_of(base):
			best[c] = true
		return best
	var rest := {}
	for g in sim.garages:
		if g.closing:
			continue
		for c in sim.doors_of(g):
			rest[c] = true
			if g.type == D.T_ER:
				best[c] = true
	return rest if best.is_empty() else best


func _way(sim, from: int, targets: Dictionary) -> Array:
	if targets.is_empty() or from < 0:
		return []
	var starts: Array = []
	if nxt >= 0:
		starts.append(from * 4 + dir)
	else:
		for d in 4:
			starts.append(from * 4 + d)
	var p = sim.find_path(starts, targets)
	return p if p != null else []


## The way to a house: [door cell, path, side of the building], empty when there is none.
func _trip(sim, b) -> Array:
	nxt = -1
	var goal := {}
	for c in sim.doors_of(b):
		goal[c] = true
	if goal.is_empty():
		return []
	if base == null:
		var homes := _homes(sim).keys()
		if homes.is_empty():
			return []
		var h: int = homes[_rng.randi() % homes.size()]
		var w := _way(sim, h, goal)
		return [h, w, -1] if not w.is_empty() or goal.has(h) else []
	var s := _sides(sim, base)
	var order: Array = s.keys()
	order.sort_custom(func(a, c): return a == base.front and c != base.front)
	for d in order:
		var best: Array = []
		for h in s[d]:
			if goal.has(h):                       # right next door: out of the bay and it is there
				return [h, [], d]
			var w := _way(sim, h, goal)
			if not w.is_empty() and (best.is_empty() or w.size() < best[1].size()):
				best = [h, w, d]
		if not best.is_empty():
			return best
	return []


func _start(sim) -> bool:
	base = sim.service(str(_k["home"]))
	var ill: Array = []
	for b in sim.buildings:
		if b.kind == "house" and not b.removed and b.build_t <= 0.0 and not sim.doors_of(b).is_empty():
			ill.append(b)
	if ill.is_empty():
		return false
	# a few tries for a trip that is neither next door nor across the whole map; a house that cannot be reached counts at once
	# (else it would be clever to connect the hospital to a single house only)
	var pick = null
	var trip: Array = []
	for k in 6:
		var b = ill[_rng.randi() % ill.size()]
		var p := _trip(sim, b)
		if p.is_empty():
			if base != null and k == 0:
				pick = null
				house = b
				trip = []
				break
			continue
		if trip.is_empty() or p[1].size() > trip[1].size():
			pick = b
			trip = p
			if p[1].size() >= 9:
				break
	late = false
	flames = 0.0
	if pick != null:
		house = pick
		_leave(sim, trip)
		sim.toast.emit("toast." + kind)
	elif base != null:                             # nobody can get through: the player has to build the road
		state = "call"
		cur = -1
		nxt = -1
		_ver = sim.net_ver
		_retry = 0.0
		most = CALL
		left = most
		on = true
		sim.toast.emit("toast.%s_road" % kind)
	else:
		return false
	sim.popup.emit(sim.center(sim.idx(house.x, house.y)), "pop." + kind, Color(1.0, 0.5, 0.45))
	return true


## Out of the bay and on the way.
func _leave(sim, trip: Array) -> void:
	cur = trip[0]
	path = trip[1]
	nxt = -1
	t = 0.0
	_ver = sim.net_ver
	_stuck = 0.0
	aside = 0.0
	yard = 0.0
	dir = maxi(sim.dir_between(cur, path[0]), 0) if not path.is_empty() else 0
	angle = sim.dir_vec(dir).angle()
	pos = sim.center(cur)
	if base != null:
		base.front = trip[2]
		if path.is_empty():
			dir = base.front
		yard = 1.0
		_find_bay(sim)
		angle = sim.dir_vec(base.front).angle()
		_roll(sim)
	_turn = angle
	var far: float = float(absi(house.x - cur % D.COLS) + absi(house.y - cur / D.COLS))
	most = maxf(float(path.size()) * SLACK, far * FAIR) / (float(_k["speed"]) * sim.speed_mul) + SPARE
	left = most
	state = "go"
	on = true


func _find_bay(sim) -> void:
	bay = sim.center(cur) - sim.dir_vec(side_of(base, cur)) * CELL * DEEP


## Between the bay and the road.
func _roll(sim) -> void:
	var u := 1.0 - (1.0 - yard) * (1.0 - yard)     # it starts and stops gently inside
	pos = sim.center(cur).lerp(bay, u)


## Between the middle of the road and the kerb of the house.
func _kerb(sim) -> void:
	var to: Vector2 = (sim.center(sim.idx(house.x, house.y)) - sim.center(cur)).normalized()
	var far := ASIDE
	if sim.dir_vec(dir).dot(to) > 0.5:             # the street ends at the house: it stops in front of it
		far = 4.0 if kind == "amb" else 0.0
	pos = sim.center(cur) + to * far * smoothstep(0.0, 1.0, aside)


func _goal(sim) -> Dictionary:
	if state == "back":
		return _homes(sim)
	var goal := {}
	for c in sim.doors_of(house):
		goal[c] = true
	return goal


func _drive(sim, dt: float) -> void:
	_retry -= dt
	if nxt < 0:
		if _ver != sim.net_ver and _retry <= 0.0:       # the town changed: is there a better way now?
			_ver = sim.net_ver
			_retry = 0.5
			path = _way(sim, cur, _goal(sim))
		if path.is_empty():
			if _goal(sim).has(cur):
				_arrive(sim)
				return
			_stuck += dt
			if _retry <= 0.0:
				_retry = 0.8
				path = _way(sim, cur, _goal(sim))
			if path.is_empty():
				if (state == "back" or late) and _stuck > 4.0:
					_end(sim)
				return
		var n: int = path[0]
		var d: int = sim.dir_between(cur, n)
		if d < 0 or sim.road[n] == 0:
			path = []
			return
		if sim.blocked[n] > sim.time or sim.tram.closed.has(n):
			_stuck += dt
			if sim.blocked[n] > sim.time and _retry <= 0.0:
				_retry = 1.0
				path = _way(sim, cur, _goal(sim))
			return
		_stuck = 0.0
		path.pop_front()
		nxt = n
		dir = d
	var spd: float = float(_k["speed"]) * sim.speed_mul * (1.25 if sim.road[cur] == 2 and sim.road[nxt] == 2 else 1.0)
	t += dt * spd
	var a: Vector2 = sim.center(cur)
	var b: Vector2 = sim.center(nxt)
	pos = a.lerp(b, minf(t, 1.0))
	_turn = sim.dir_vec(dir).angle()
	angle = lerp_angle(angle, _turn, clampf(dt * 14.0, 0.0, 1.0))
	if t >= 1.0:
		cur = nxt
		nxt = -1
		t = minf(t - 1.0, 0.2) if not path.is_empty() else 0.0


func _arrive(sim) -> void:
	if state == "back":
		if base == null or not sim.doors_of(base).has(cur):
			_end(sim)
			return
		state = "in"
		yard = 0.0
		_find_bay(sim)
		angle = (-sim.dir_vec(side_of(base, cur))).angle()
		return
	state = "care"
	_care = float(_k["care"])
	aside = 0.0
	if late:
		return
	saved += 1
	sim.money += int(_k["pay"])
	sim.popup.emit(sim.center(sim.idx(house.x, house.y)), "+$%d" % int(_k["pay"]), Color(0.55, 1.0, 0.6))
	sim.toast.emit("toast.%s_ok" % kind)
	sim.sfx.emit("amb_ok")
