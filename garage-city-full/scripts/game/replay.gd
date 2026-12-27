extends RefCounted
## The little film at the end of a stage: how the town grew, from its first road to the last, in about ten seconds.
## While the stage runs the state of the map is noted whenever something was built (a few kilobytes each, nothing is rendered).
## For the film these notes are put back into the finished simulation one after the other, so the normal map draws it, while the
## camera sweeps from side to side; afterwards everything is as it was.

const D = preload("res://scripts/core/data.gd")
const Sim = preload("res://scripts/core/sim.gd")
const CELL := D.CELL
const COLS := D.COLS
const GRIDS := ["road", "ctrl", "bld", "oneway", "terrain", "rail", "stop", "radar"]
const FLAGS := ["removed", "bays", "turbo", "unlocked", "closing", "build_t"]

const MOST := 160                 # notes; when full every second one goes
const STEPS := 26
const GROW := 8.6                 # seconds in which the town grows
const REST := 2.2                 # and a last look at all of it
const LENGTH := GROW + REST
const CARS := 20
const LANE := 7.0

var notes: Array = []
var playing := false
var t := 0.0
var now: Dictionary = {}          # the note that is on the map
var fresh := false                # the last step brought something new (for the sound)
var _seen := -1
var _count := -1
var _clear := -1
var _wait := 0.0
var _show: Array = []
var _k := -1
var _end: Dictionary = {}
var _cars: Array = []
var _trams: Array = []
var _town := Rect2()              # where the finished town lies, in px
var _focus := Vector2.ZERO        # where something new appeared
var _look := Vector2.ZERO         # the camera follows it softly
var _rng := RandomNumberGenerator.new()


# ------------------------------------------------------------------ while the stage runs
func watch(sim, build, dt: float) -> void:
	_wait -= dt
	if _wait > 0.0 or (sim.net_ver == _seen and sim.buildings.size() == _count and build.clear_ver == _clear):
		return
	_wait = 0.6
	_seen = sim.net_ver
	_count = sim.buildings.size()
	_clear = build.clear_ver
	notes.append(_note(sim, build))
	if notes.size() > MOST:
		var half: Array = []
		for i in notes.size():
			if i % 2 == 0 or i == notes.size() - 1:
				half.append(notes[i])
		notes = half


func _note(sim, build) -> Dictionary:
	var n := {"time": sim.time, "served": sim.served, "trams": sim.tram.trams.size(), "cleared": build.cleared.duplicate()}
	for g in GRIDS:
		n[g] = sim.get(g).duplicate()
	var list: Array = []
	for b in sim.buildings:
		var one: Array = []
		for f in FLAGS:
			one.append(b.get(f))
		list.append(one)
	n["b"] = list
	return n


func _put(sim, build, n: Dictionary) -> void:
	for g in GRIDS:
		sim.set(g, n[g].duplicate())
	var list: Array = n["b"]
	for i in sim.buildings.size():
		var b = sim.buildings[i]
		if i >= list.size():
			b.removed = true
			continue
		for k in FLAGS.size():
			b.set(FLAGS[k], list[i][k])
	build.cleared = n["cleared"].duplicate()
	build.clear_ver += 1
	sim.time = n["time"]
	sim.net_ver += 1


# ------------------------------------------------------------------ the film
func ready() -> bool:
	return notes.size() >= 3


func start(sim, build) -> void:
	_end = _note(sim, build)
	_cars = sim.cars
	_trams = sim.tram.trams.duplicate()
	notes.append(_end)
	_show.clear()
	var n: int = mini(STEPS, notes.size())
	for k in n:
		_show.append(notes[int(round(float(k) * float(notes.size() - 1) / float(maxi(n - 1, 1))))])
	notes.pop_back()
	sim.cars = []
	_town = Rect2()
	for i in sim.NCELLS:
		if sim.road[i] > 0 or sim.rail[i] > 0:
			_grow(sim.center(i))
	for b in sim.buildings:
		if not b.removed:
			_grow(sim.center(sim.idx(b.x, b.y)))
	_town = _town.grow(2.5 * CELL)
	_focus = _town.get_center()
	_look = _focus
	t = 0.0
	_k = -1
	playing = true
	_step(sim, build)


func _grow(p: Vector2) -> void:
	_town = Rect2(p, Vector2.ONE) if _town.size == Vector2.ZERO else _town.expand(p)


func stop(sim, build) -> void:
	if not playing:
		return
	playing = false
	sim.tram.trams = []
	_put(sim, build, _end)
	sim.tram.refresh(sim)
	sim.tram.trams = _trams
	sim.cars = _cars


## Moves the film on; false when it is over.
func update(sim, build, dt: float) -> bool:
	t += dt
	_step(sim, build)
	_look = _look.lerp(_focus, clampf(dt * 1.8, 0.0, 1.0))
	_drive(sim, dt)
	for tr in sim.tram.trams:
		sim.tram._drive(sim, tr, dt * 1.6)
	return t < LENGTH


func _step(sim, build) -> void:
	var k: int = mini(int(t / GROW * float(_show.size())), _show.size() - 1)
	fresh = k != _k
	if not fresh:
		return
	_k = k
	var old: Dictionary = now
	now = _show[k]
	var sum := Vector2.ZERO                # the middle of what is new in this step
	var n := 0
	for g in ["road", "rail", "bld"]:
		for i in sim.NCELLS:
			if now[g][i] != (old[g][i] if k > 0 else 0) and sim.center(i).distance_squared_to(_town.get_center()) < 1.0e7:
				sum += sim.center(i)
				n += 1
	if n > 0:
		_focus = sum / float(n)
	sim.tram.trams = []
	_put(sim, build, now)
	sim.tram.refresh(sim)
	var left: int = now["trams"]
	for l in sim.tram.lines:
		while left > 0 and sim.tram.add(sim, l.cells[0]):
			left -= 1


## Where the camera looks: [zoom, middle]. It sweeps over the town from side to side, leaning to where something is being built,
## and draws back at the end until everything is in the picture.
func camera(area: Rect2, view: Vector2, zoom_min: float) -> Array:
	var u: float = clampf(t / GROW, 0.0, 1.0)
	var far: float = smoothstep(0.0, 1.0, clampf((t - GROW + 0.9) / 1.9, 0.0, 1.0))
	var z: float = lerpf(zoom_min * (1.62 - 0.14 * sin(u * PI)), zoom_min * 1.02, far)
	var half := view * 0.5 / z
	var way := -cos(u * TAU * 1.5)                                   # left, right, left, right
	var box := _town.intersection(area)
	var room := Vector2(maxf(CELL * 2.5, box.size.x * 0.5 - half.x), maxf(0.0, box.size.y * 0.5 - half.y))
	var c := box.get_center()
	var x: float = c.x + way * room.x * 0.75 + clampf(_look.x - c.x, -room.x, room.x) * 0.45
	var y: float = c.y + clampf(_look.y - c.y, -room.y, room.y)
	return [z, Vector2(x, y).lerp(area.get_center(), far)]


## Cars that hurry through the streets; they have no errand, only the look of a busy town.
func _drive(sim, dt: float) -> void:
	var roads := 0
	for i in sim.NCELLS:
		roads += 1 if sim.road[i] > 0 else 0
	var want: int = mini(CARS, roads / 5)
	if sim.cars.size() < want:
		var i: int = _rng.randi() % int(sim.NCELLS)
		for q in 60:
			if sim.road[i] > 0:
				break
			i = _rng.randi() % int(sim.NCELLS)
		if sim.road[i] > 0:
			var c := Sim.Car.new()
			c.cur = i
			c.type = _rng.randi() % maxi(sim.types.size(), 1)
			c.type = int(sim.types[c.type]) if not sim.types.is_empty() else 0
			c.dir = _rng.randi() % 4
			_turn(sim, c)
			c.angle = sim.dir_vec(c.dir).angle()
			sim.cars.append(c)
	var k := 0
	while k < sim.cars.size():
		var c = sim.cars[k]
		if sim.road[c.cur] == 0 or c.nxt < 0 or sim.road[c.nxt] == 0:
			sim.cars.remove_at(k)
			continue
		c.t += dt * 7.0
		while c.t >= 1.0 and c.nxt >= 0:
			c.t -= 1.0
			c.cur = c.nxt
			_turn(sim, c)
		if c.nxt < 0:
			sim.cars.remove_at(k)
			continue
		var v: Vector2 = sim.dir_vec(c.dir)
		var to: Vector2 = sim.center(c.cur) + v * (c.t * CELL) + v.orthogonal() * -LANE
		c.pos = to if c.pos == Vector2.ZERO else c.pos.lerp(to, clampf(dt * 16.0, 0.0, 1.0))
		c.angle = lerp_angle(c.angle, v.angle(), clampf(dt * 14.0, 0.0, 1.0))
		k += 1


func _turn(sim, c) -> void:
	c.nxt = -1
	var ways: Array = []
	for d in 4:
		var n: int = sim.step_cell(c.cur, d)
		if n < 0 or sim.road[n] == 0 or (sim.oneway[n] > 0 and sim.oneway[n] - 1 != d):
			continue
		if sim.dir_vec(d).dot(sim.dir_vec(c.dir)) < -0.5:
			continue                       # no turning back
		ways.append(d)
		if d == c.dir:
			ways.append(d)
	if ways.is_empty():
		return
	c.dir = ways[_rng.randi() % ways.size()]
	c.nxt = sim.step_cell(c.cur, c.dir)
