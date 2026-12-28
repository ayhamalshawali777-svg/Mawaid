extends RefCounted
## The ambulance: every now and then somebody in the town falls ill. An ambulance sets off with its siren on and has to be at
## the door before the countdown runs out. Cars that hear the siren pull over and stop, whatever direction they come from,
## so the ambulance drives through the middle; what holds it up is a long way round, roadworks and a closed level crossing.
## Every patient who is not reached in time costs one star at the end of the stage (never the last one).

const D = preload("res://scripts/core/data.gd")
const CELL := D.CELL
const FIRST := 75.0                # seconds until the first emergency of a stage
const GAP := [95.0, 140.0]         # and between two of them
const LAST := 70.0                 # none in the last seconds of a stage
const HEAR := 5.2 * CELL           # how far the siren is heard
const SPEED := 3.7                 # cells a second (a car drives 2.5)
const SLACK := 1.12                # the countdown: the time the way takes, times this, plus SPARE ...
const FAIR := 1.7                  # ... or the time for the straight distance times this: short ways are rewarded
const SPARE := 5.0
const CARE := 3.0                  # seconds at the patient's door
const PAY := 45

var on := false
var state := ""                    # go | care | back
var house = null                   # the building of the patient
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
var late := false                  # this patient was not reached in time
var _turn := 0.0
var _care := 0.0
var _next := FIRST
var _ver := -1
var _stuck := 0.0
var _retry := 0.0
var _rng := RandomNumberGenerator.new()


func setup(_sim, seed_val: int) -> void:
	_rng.seed = seed_val * 17 + 911
	_next = FIRST + _rng.randf_range(0.0, 25.0)


## Does somebody at this place have to make way?
func hears(at: Vector2) -> bool:
	return on and state != "care" and at.distance_squared_to(pos) < HEAR * HEAR


func update(sim, dt: float) -> void:
	if not bool(sim.st.get("amb", false)):
		return
	if not on:
		_next -= dt
		if _next <= 0.0:
			_next = 6.0
			var d: float = float(sim.st["duration"])
			if (d <= 0.0 or d - sim.time > LAST) and _start(sim):
				_next = _rng.randf_range(GAP[0], GAP[1])
		return
	if house == null or house.removed:
		on = false
		return
	if state == "go":
		left -= dt
		if left <= 0.0:
			_miss(sim)
	if state == "care":
		_care -= dt
		if _care <= 0.0:
			state = "back"
			path = _way(sim, cur, _homes(sim))
			if path.is_empty() and not _homes(sim).has(cur):
				on = false
		return
	_drive(sim, dt)


func _miss(sim) -> void:
	late = true
	missed += 1
	state = "back"
	path = _way(sim, nxt if nxt >= 0 else cur, _homes(sim))
	sim.popup.emit(sim.center(sim.idx(house.x, house.y)), "pop.amb_late", Color(1.0, 0.35, 0.3))
	sim.toast.emit("toast.amb_late")
	sim.sfx.emit("amb_late")


## Where an ambulance starts and ends: emergency garages first, then any other garage. {door cell: true}
func _homes(sim) -> Dictionary:
	var best := {}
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


func _start(sim) -> bool:
	var ill: Array = []
	for b in sim.buildings:
		if b.kind == "house" and not b.removed and b.build_t <= 0.0 and not sim.doors_of(b).is_empty():
			ill.append(b)
	if ill.is_empty():
		return false
	var homes := _homes(sim).keys()
	if homes.is_empty():
		return false
	nxt = -1
	# a few tries for a trip that is neither next door nor across the whole map
	var pick = null
	var way: Array = []
	var from := -1
	for k in 6:
		var b = ill[_rng.randi() % ill.size()]
		var h: int = homes[_rng.randi() % homes.size()]
		var goal := {}
		for c in sim.doors_of(b):
			goal[c] = true
		var p := _way(sim, h, goal)
		if p.size() >= 4 and p.size() > way.size():
			pick = b
			way = p
			from = h
			if p.size() >= 9:
				break
	if pick == null:
		return false
	house = pick
	path = way
	cur = from
	t = 0.0
	_ver = sim.net_ver
	_stuck = 0.0
	late = false
	dir = maxi(sim.dir_between(cur, path[0]), 0)
	_turn = sim.dir_vec(dir).angle()
	angle = _turn
	pos = sim.center(cur)
	var far: float = float(absi(house.x - cur % D.COLS) + absi(house.y - cur / D.COLS))
	most = maxf(float(path.size()) * SLACK, far * FAIR) / (SPEED * sim.speed_mul) + SPARE
	left = most
	state = "go"
	on = true
	sim.toast.emit("toast.amb")
	sim.popup.emit(sim.center(sim.idx(house.x, house.y)), "pop.amb", Color(1.0, 0.5, 0.45))
	return true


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
				if state == "back" and _stuck > 4.0:
					on = false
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
	var spd: float = SPEED * sim.speed_mul * (1.25 if sim.road[cur] == 2 and sim.road[nxt] == 2 else 1.0)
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
		on = false
		return
	state = "care"
	_care = CARE
	saved += 1
	sim.money += PAY
	sim.popup.emit(sim.center(sim.idx(house.x, house.y)), "+$%d" % PAY, Color(0.55, 1.0, 0.6))
	sim.toast.emit("toast.amb_ok")
	sim.sfx.emit("amb_ok")


## Is the ambulance on this cell, or about to be?
func at_cell(i: int) -> bool:
	return on and (cur == i or nxt == i)
