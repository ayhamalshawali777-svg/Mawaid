extends RefCounted
## The city tram: lines, stations, trams, and the houses that ask for a station.
## The cells themselves (sim.rail, sim.stop) and the rules of where they may be built live in sim.gd.
##
## A piece of rail never has more than two neighbours, so every line is a simple run (or a ring). Every cell carries two
## tracks and trams keep right, so they never meet head-on. At the end of a run a tram changes to the other track over a
## crossover, stops at the buffer and drives back out from there, like at a real terminus. Runs too short for that have a
## single tram that shuttles on one track.

const D = preload("res://scripts/core/data.gd")
const COLS := D.COLS
const NCELLS := D.COLS * D.ROWS
const CELL := float(D.CELL)
const H := CELL * 0.5
const OFF := 8.6                   # distance of each track from the middle of the cell
const CARS := [27.0, 21.0, 27.0]   # the three sections of a tram, front to back
const JOINT := 2.0
const LEN := 79.0                  # 27 + 2 + 21 + 2 + 27
const END := 6.0                   # a tram stops this far before the end of the line
const CROSS := 57.0                # length of a crossover
const GAP := 16.0                  # between two trams
const RANGE := 4.5                 # a station serves every house within this many cells (9 cells across)
const SPEED := 62.0                # px/s
const ACCEL := 45.0
const BRAKE := 70.0
const WARN := 92.0                 # px before a level crossing at which it closes
const DWELL := 3.2
const MIN_RUN := 4                 # cells a line needs before a tram fits
const MIN_RING := 8
const PER_TRAM := 7                # cells of line for every tram
const FARE := 3
const REWARD := 25
const RIDE := 0.4                  # share of the trips of a served house that go by tram instead of by car
const QUEUE_MAX := 12
const ASK_TIME := 240.0
const ASK_RED := 60.0              # the ring turns red for the last minute
const ASK_MAX := 2                 # requests at the same time
const ASK_SHARE := 0.25


## One direction of a line: the exact way of the track, and what lies along it (distances in px from its start).
class Way:
	var pts := PackedVector2Array()
	var cum := PackedFloat32Array()
	var us := PackedFloat32Array()      # the same points measured along the middle of the line
	var ent := PackedFloat32Array()     # where every cell begins, plus the end
	var total := 0.0
	var hold := -1.0                    # a tram waits here until the terminus ahead is free (-1 = no crossover)
	var clear := 0.0                    # a tram that left the terminus has freed it when its tail is past this
	var stops: Array = []               # [distance of the nose, station number], in order
	var cross: Array = []               # [cell, from, to] of every level crossing

	func at(s: float) -> Vector2:
		var n := cum.size()
		if s <= 0.0:
			return pts[0]
		if s >= total:
			return pts[n - 1]
		var a := cum.bsearch(s)
		a = clampi(a, 1, n - 1)
		var l := cum[a] - cum[a - 1]
		return pts[a - 1].lerp(pts[a], (s - cum[a - 1]) / maxf(l, 0.0001))

	func of_u(u: float) -> float:
		var a := clampi(us.bsearch(u), 1, us.size() - 1)
		return lerpf(cum[a - 1], cum[a], clampf((u - us[a - 1]) / maxf(us[a] - us[a - 1], 0.0001), 0.0, 1.0))


class Line:
	var cells := PackedInt32Array()
	var ring := false
	var ways: Array = []
	var stations: Array = []            # {cells, centre, key, houses}
	var switches: Array = []            # polylines of the crossovers (middle of the track), for the map
	var fits := false                   # long enough for a tram
	var cap := 0
	var trams := 0
	func runs() -> bool:
		return fits and trams > 0 and stations.size() >= 2


class Tram:
	var line: Line
	var way := 0
	var s := 0.0                        # where its nose is
	var v := 0.0
	var dwell := 0.0
	var skip := -1                      # the station it has just served
	var held := false                   # a crew works on it: it brakes and stays where it is
	var shown := false                  # the crew draws it (it hangs on the crane)
	var idle := false                   # standing for a reason that does not need the crossings ahead closed
	func road() -> Way:
		return line.ways[way]
	## A point `back` px behind the nose (goes round on a ring).
	func at(back: float) -> Vector2:
		var w: Way = line.ways[way]
		var p := s - back
		if line.ring:
			p = fposmod(p, w.total)
		return w.at(p)
	func middle() -> Vector2:
		return at(LEN * 0.5)


var lines: Array = []
var line_at := {}                      # rail cell -> Line
var trams: Array = []
var closed := {}                       # level crossings that are closed for cars right now
var waiting := {}                      # station key -> people on the platform
var rides := {}                        # house -> key of its station (only while a tram runs there)
var asks_on := false
var riders := 0
var _ask_t := 50.0
var _key := 0
var _ver := -1
var _dirty := false
var _rng := RandomNumberGenerator.new()


func setup(sim, seed_val: int) -> void:
	_rng.seed = seed_val * 977 + 5
	asks_on = (sim.tools as Array).has("tram")


# ------------------------------------------------------------------ the shape of the lines
static func covers(stop_cell: int, x: int, y: int) -> bool:
	return Vector2(stop_cell % COLS - x, stop_cell / COLS - y).length() <= RANGE


func refresh(sim) -> void:
	if sim.net_ver == _ver and not _dirty:
		return
	_ver = sim.net_ver
	_dirty = false
	var crossings := PackedInt32Array()
	for i in NCELLS:
		if sim.rail[i] > 0 and sim.road[i] > 0:
			crossings.append(i)
	var key := hash([sim.rail, sim.stop, crossings])
	if key != _key:
		_key = key
		_build_lines(sim)
	for l in lines:
		l.trams = 0
	for t in trams:
		t.line.trams += 1
	rides.clear()
	for l in lines:
		for st in l.stations:
			st["houses"] = []
			for b in sim.buildings:
				if b.kind != "house" or b.removed or b.build_t > 0.0:
					continue
				for c in st["cells"]:
					if covers(c, b.x, b.y):
						st["houses"].append(b)
						if l.runs() and not rides.has(b):
							rides[b] = st["key"]
						break


static func _nbrs(sim, i: int) -> Array:
	var out: Array = []
	for d in 4:
		var n: int = sim.step_cell(i, d)
		if n >= 0 and sim.rail[n] > 0:
			out.append(n)
	return out


func _build_lines(sim) -> void:
	var old: Array = []
	for t in trams:
		old.append([t, t.middle(), t.at(0.0) - t.at(8.0), t.line])
	lines.clear()
	line_at.clear()
	var seen := {}
	for pass_n in 2:                       # first the runs (from their ends), what is left are rings
		for i in NCELLS:
			if sim.rail[i] == 0 or seen.has(i) or (pass_n == 0 and _nbrs(sim, i).size() >= 2):
				continue
			var l := Line.new()
			l.ring = pass_n == 1
			var cur := i
			while cur >= 0:
				seen[cur] = true
				l.cells.append(cur)
				var nxt := -1
				for n in _nbrs(sim, cur):
					if not seen.has(n):
						nxt = n
						break
				cur = nxt
			lines.append(l)
			for c in l.cells:
				line_at[c] = l
			_shape(l)
			_furnish(sim, l)
	trams.clear()
	for o in old:
		_relocate(sim, o)
	for l in lines:
		l.trams = 0
	for t in trams.duplicate():              # on a shorter line there may not be room for all of them any more
		if _free(sim, t.line, t.way, t.s, t) or _nearest(sim, t, t.middle()):
			continue
		trams.erase(t)
		_sold(sim, t.middle())


## Works out both ways of a line.
func _shape(l: Line) -> void:
	var fwd := Array(l.cells)
	var back := fwd.duplicate()
	back.reverse()
	if l.ring:
		l.fits = l.cells.size() >= MIN_RING
		l.ways = [_way(fwd, true, OFF, OFF, 0.0), _way(back, true, OFF, OFF, 0.0)]
	else:
		var right := _way(fwd, false, OFF, OFF, 0.0)
		var left := _way(fwd, false, -OFF, -OFF, 0.0)
		var whole: float = right.us[right.us.size() - 1]
		l.fits = l.cells.size() >= MIN_RUN
		# the tram standing at either end must be clear of the crossover there
		var need := LEN + END * 2.0
		var ua := 0.0
		var ue := 0.0
		if right.total > need and left.total > need:
			ua = _u_of(right, need)
			ue = _u_of(left, left.total - need)
		if l.fits and ue - ua >= CROSS * 2.0 + 16.0:
			var out := _way(fwd, false, OFF, -OFF, ue - CROSS)
			var home := _way(back, false, OFF, -OFF, whole - ua - CROSS)
			out.hold = out.of_u(ue - CROSS) - 3.0
			home.hold = home.of_u(whole - ua - CROSS) - 3.0
			out.clear = out.of_u(ua + CROSS) + 3.0
			home.clear = home.of_u(whole - ue + CROSS) + 3.0
			l.ways = [out, home]
			for q in [[out, ue - CROSS], [home, whole - ua - CROSS]]:
				var pl := PackedVector2Array()
				for k in 25:
					pl.append(q[0].at(q[0].of_u(q[1] + CROSS * k / 24.0)))
				l.switches.append(pl)
		else:
			l.ways = [right, _way(back, false, -OFF, -OFF, 0.0)]
	l.cap = 0
	if l.fits:
		l.cap = maxi(1, l.cells.size() / PER_TRAM) if l.ring or l.ways[0].hold >= 0.0 else 1


static func _u_of(w: Way, s: float) -> float:
	var a := clampi(w.cum.bsearch(s), 1, w.cum.size() - 1)
	return lerpf(w.us[a - 1], w.us[a], clampf((s - w.cum[a - 1]) / maxf(w.cum[a] - w.cum[a - 1], 0.0001), 0.0, 1.0))


static func _v(a: int, b: int) -> Vector2:
	return Vector2(b % COLS - a % COLS, b / COLS - a / COLS)


## The way through `cells`, `o0` px to the right of the middle; from the point `sw` on it changes over to `o1`.
static func _way(cells: Array, ring: bool, o0: float, o1: float, sw: float) -> Way:
	var w := Way.new()
	var n := cells.size()
	var u := 0.0
	for i in n:
		var c := Vector2(int(cells[i]) % COLS + 0.5, int(cells[i]) / COLS + 0.5) * CELL
		var din := Vector2.ZERO
		var dout := Vector2.ZERO
		if i > 0:
			din = _v(cells[i - 1], cells[i])
		elif ring:
			din = _v(cells[n - 1], cells[i])
		if i < n - 1:
			dout = _v(cells[i], cells[i + 1])
		elif ring:
			dout = _v(cells[i], cells[0])
		if din == Vector2.ZERO:
			din = dout if dout != Vector2.ZERO else Vector2(1, 0)
		if dout == Vector2.ZERO:
			dout = din
		w.ent.append(-1.0)
		var side := Vector2(-din.y, din.x)
		var curve := din != dout
		var steps := 10 if curve else 6
		var span := H * PI * 0.5 if curve else CELL
		for k in steps:
			var f := float(k) / steps
			var q := u + span * f
			var o := o0
			if o1 != o0:
				o = lerpf(o0, o1, smoothstep(0.0, 1.0, clampf((q - sw) / CROSS, 0.0, 1.0)))
			var p: Vector2
			if curve:
				var k0 := c + (dout - din) * H
				var va := c - din * H - k0
				p = k0 + (va + side * o).rotated(va.angle_to(c + dout * H - k0) * f)
			else:
				p = c - din * H + din * CELL * f + side * o
			_add(w, p, q)
			if k == 0:
				w.ent[i] = w.cum[w.cum.size() - 1]
		u += span
		if i == n - 1:
			_add(w, c + dout * H + Vector2(-dout.y, dout.x) * o1, u)
	w.total = w.cum[w.cum.size() - 1]
	w.ent.append(w.total)
	return w


static func _add(w: Way, p: Vector2, u: float) -> void:
	var n := w.pts.size()
	w.cum.append(0.0 if n == 0 else w.cum[n - 1] + p.distance_to(w.pts[n - 1]))
	w.pts.append(p)
	w.us.append(u)


## Stations and level crossings along a line.
func _furnish(sim, l: Line) -> void:
	var n := l.cells.size()
	var marks: Array = []                  # [place along the line, stop cells]
	for k in n:
		var c: int = l.cells[k]
		var here: Array = []
		for d in 4:
			var q: int = sim.step_cell(c, d)
			if q >= 0 and sim.stop[q] == 1 + (d ^ 1):
				here.append(q)
		if here.is_empty():
			continue
		if not marks.is_empty() and k - int(marks[-1][1]) <= 1:      # platforms side by side are one station
			marks[-1][1] = k
			marks[-1][2].append_array(here)
		else:
			marks.append([k, k, here])
	if l.ring and marks.size() > 1 and int(marks[0][0]) == 0 and int(marks[-1][1]) == n - 1:
		marks[0][0] = int(marks[-1][0]) - n
		marks[0][2].append_array(marks[-1][2])
		marks.pop_back()
	for m in marks:
		var ce := Vector2.ZERO
		var key := NCELLS
		for q in m[2]:
			ce += Vector2(q % COLS + 0.5, q / COLS + 0.5) * CELL
			key = mini(key, q)
		l.stations.append({"cells": m[2], "centre": ce / m[2].size(), "key": key, "houses": []})
	for wi in 2:
		var w: Way = l.ways[wi]
		for si in marks.size():
			var mid: float = (float(marks[si][0]) + float(marks[si][1])) * 0.5 + 0.5        # in cells from the start of the line
			if wi == 1:
				mid = n - mid
			mid = fposmod(mid, float(n)) if l.ring else mid
			var a := clampi(int(mid), 0, n - 1)
			var s: float = lerpf(w.ent[a], w.ent[a + 1], mid - a) + LEN * 0.5
			w.stops.append([fposmod(s, w.total) if l.ring else clampf(s, LEN + END, maxf(w.total - END, LEN + END)), si])
		w.stops.sort_custom(func(a, b): return a[0] < b[0])
		for k in n:
			var c: int = l.cells[k if wi == 0 else n - 1 - k]
			if sim.road[c] > 0:
				w.cross.append([c, w.ent[k], w.ent[k + 1]])


## The rails changed: a tram stays where it was, on whatever line is there now.
func _relocate(sim, o: Array) -> void:
	var t: Tram = o[0]
	var was: Line = o[3]
	var mid: Vector2 = o[1]
	var l: Line = null
	for back in [LEN * 0.5, 0.0, LEN]:
		var p: Vector2 = t.at(back)
		l = line_at.get(int(p.y / CELL) * COLS + int(p.x / CELL))
		if l != null:
			break
	if l == null or not l.fits:              # its track is gone: the tram is sold
		_sold(sim, mid)
		return
	t.line = l
	trams.append(t)
	t.skip = -1
	if l.cells == was.cells and l.ring == was.ring:
		return                               # only a station or a crossing was added
	t.v = 0.0
	t.dwell = 0.0
	var best := 1.0e18
	for wi in 2:
		var w: Way = l.ways[wi]
		for k in w.pts.size() - 1:
			var dd := w.pts[k].distance_squared_to(mid)
			if (w.pts[k + 1] - w.pts[k]).dot(o[2]) < 0.0:
				dd += 900.0
			if dd < best:
				best = dd
				t.way = wi
				t.s = w.cum[k] + LEN * 0.5
	var tw := t.road()
	t.s = fposmod(t.s, tw.total) if l.ring else clampf(t.s, LEN + END, maxf(tw.total - END, LEN + END))


func _sold(sim, p: Vector2) -> void:
	sim.money += tram_refund()
	sim.popup.emit(p, "+$%d" % tram_refund(), Color(0.55, 1.0, 0.6))


# ------------------------------------------------------------------ buying and selling
static func tram_refund() -> int:
	return int(float(D.TOOL_INFO["tram"]["cost"]) * 0.75)


## Why no tram can start on this cell ("" = it can). `ordered` = trams already on their way to this line.
func problem(sim, i: int, ordered: int = 0) -> String:
	refresh(sim)
	var l: Line = line_at.get(i)
	if l == null:
		return "err.tram_rail"
	if not l.fits:
		return "err.tram_short"
	if l.stations.size() < 2:
		return "err.tram_stops"
	if l.trams + ordered >= l.cap:
		return "err.tram_full"
	return ""


## Puts a new tram on the line, as near to the cell as there is room.
func add(sim, i: int) -> bool:
	if problem(sim, i) != "":
		return false
	var t := Tram.new()
	t.line = line_at[i]
	t.way = t.line.trams % 2                  # on a ring they take turns
	if not _nearest(sim, t, Vector2(i % COLS + 0.5, i / COLS + 0.5) * CELL):
		return false
	t.dwell = 1.2
	trams.append(t)
	_dirty = true
	refresh(sim)
	return true


## Moves a tram to the free place on its line that is nearest to `goal`. False = there is none.
func _nearest(sim, t: Tram, goal: Vector2) -> bool:
	var l := t.line
	var best := 1.0e18
	var bw := -1
	var bs := 0.0
	for k in 2:
		var wi: int = (k + t.way) % 2
		var w: Way = l.ways[wi]
		var s := 0.0 if l.ring else LEN + END
		while s <= (w.total - 1.0 if l.ring else maxf(w.total - END, LEN + END)):
			var dd := w.at(s - LEN * 0.5).distance_squared_to(goal) + k * 400.0
			if dd < best and _free(sim, l, wi, s, t):
				best = dd
				bw = wi
				bs = s
			s += 12.0
	if bw < 0:
		return false
	t.way = bw
	t.s = bs
	t.v = 0.0
	t.skip = -1
	return true


## May a tram stand here: clear of the others, of the cars on the crossings, and no second one at a terminus?
func _free(sim, l: Line, wi: int, s: float, me: Tram) -> bool:
	var w: Way = l.ways[wi]
	for o in trams:
		if o == me or o.line != l:
			continue
		if not l.ring and (w.hold < 0.0 or _terminus(l, wi, s) & _terminus(l, o.way, o.s)):
			return false
		if o.way == wi:
			var dd := absf(o.s - s)
			if l.ring:
				dd = minf(dd, w.total - dd)
			if dd < LEN + GAP:
				return false
	for c in w.cross:
		var nose: float = s - float(c[1])
		if l.ring:
			nose = fposmod(nose + 6.0, w.total) - 6.0
		if nose > -6.0 and nose - LEN < float(c[2]) - float(c[1]) + 6.0 and sim.car_on(c[0]):
			return false
	return true


## Which ends of the line a tram here is using (bit 1 = the far end, bit 2 = the near end).
static func _terminus(l: Line, wi: int, s: float) -> int:
	var w: Way = l.ways[wi]
	var bits := 0
	if s > w.hold + 1.0:
		bits |= 1 if wi == 0 else 2
	if s - LEN < w.clear:
		bits |= 2 if wi == 0 else 1
	return bits


## The tram standing on (or driving over) this cell, or null.
func tram_on(i: int) -> Tram:
	for t in trams:
		for k in 9:
			var p: Vector2 = t.at(LEN * k / 8.0)
			if int(p.y / CELL) * COLS + int(p.x / CELL) == i:
				return t
	return null


func sell(sim, t: Tram) -> void:
	if trams.has(t):
		trams.erase(t)
		sim.money += tram_refund()
		_dirty = true
		refresh(sim)


# ------------------------------------------------------------------ every step
func update(sim, dt: float) -> void:
	refresh(sim)
	for t in trams:
		_drive(sim, t, dt)
	closed.clear()
	for t in trams:
		_close(t)
	if asks_on:
		_update_asks(sim, dt)


func _drive(sim, t: Tram, dt: float) -> void:
	if t.held:
		t.v = maxf(0.0, t.v - 60.0 * dt)
		t.s = minf(t.s + t.v * dt, t.road().total) if not t.line.ring else fposmod(t.s + t.v * dt, t.road().total)
		return
	var l := t.line
	var w := t.road()
	if t.dwell > 0.0:
		t.dwell -= dt
		t.v = 0.0
		t.idle = t.dwell > 1.4
		if t.dwell <= 0.0 and not l.ring and t.s >= w.total - END - 1.0:       # end of the line: the driver walks to the other cab
			t.way = 1 - t.way
			t.s = LEN + END
		return
	if not l.runs():
		t.v = 0.0
		t.idle = true
		return
	# the nearest reason to stop
	var room := 1.0e9
	var why := ""
	var st := -1
	for e in w.stops:
		if int(e[1]) == t.skip:
			continue
		var dd: float = float(e[0]) - t.s
		if l.ring:
			dd = fposmod(dd + 1.0, w.total) - 1.0
		if dd > -1.5 and dd < room:
			room = dd
			why = "stop"
			st = int(e[1])
	if not l.ring:
		if w.total - END - t.s < room - 1.0:
			room = w.total - END - t.s
			why = "end"
		if w.hold >= 0.0 and t.s <= w.hold + 1.0 and w.hold - t.s < room and _end_taken(t):
			room = w.hold - t.s
			why = "tram"
	for o in trams:
		if o != t and o.line == l and o.way == t.way:
			var ahead: float = o.s - t.s
			if l.ring:
				ahead = fposmod(ahead, w.total)
			if ahead > 0.0 and ahead - LEN - GAP < room:
				room = ahead - LEN - GAP
				why = "tram"
	for c in w.cross:
		var dc: float = float(c[1]) - 5.0 - t.s
		if l.ring:
			dc = fposmod(dc + 8.0, w.total) - 8.0
		if dc > -8.0 and dc < room and dc < 60.0 and sim.car_on(c[0]):
			room = dc
			why = "car"
	room = maxf(room, 0.0)
	var top: float = SPEED * lerpf(1.0, sim.speed_mul, 0.6)
	var want := minf(top, sqrt(2.0 * BRAKE * room))
	t.v = minf(want, t.v + ACCEL * dt)
	var go := minf(t.v * dt, room)
	t.s += go
	if l.ring:
		t.s = fposmod(t.s, w.total)
	t.idle = why == "tram" and room < 1.0
	if t.skip >= 0:
		for e in w.stops:                    # well past the last station: it may be served again on the way back
			if int(e[1]) == t.skip and absf(float(e[0]) - t.s) > LEN:
				t.skip = -1
				break
	if room - go < 0.6:
		if why == "stop":
			t.dwell = DWELL
			t.v = 0.0
			t.skip = st
			_board(sim, l, l.stations[st])
		elif why == "end":
			t.dwell = 1.5
			t.v = 0.0


## Is the terminus ahead (or its crossover) still in use by another tram?
func _end_taken(t: Tram) -> bool:
	for o in trams:
		if o == t or o.line != t.line:
			continue
		var w: Way = o.road()
		if o.way == t.way:
			if o.s > w.hold + 1.0:
				return true
		elif o.s - LEN < w.clear:
			return true
	return false


func _close(t: Tram) -> void:
	var w := t.road()
	for c in w.cross:
		var a: float = float(c[1])
		var b: float = float(c[2])
		var nose: float = t.s - a                              # how far the nose is past the edge of the crossing
		if t.line.ring:
			nose = fposmod(nose + WARN, w.total) - WARN
		if nose > -4.0 and nose - LEN < b - a + 4.0:
			closed[c[0]] = true
		elif nose <= -4.0 and nose > -WARN and not t.idle and (t.line.runs() or t.v > 0.0):
			var stops_before := false                          # it will stop at a station first: no need to close yet
			for e in w.stops:
				if int(e[1]) != t.skip and float(e[0]) > t.s and float(e[0]) < a - 2.0:
					stops_before = true
			if not stops_before:
				closed[c[0]] = true


# ------------------------------------------------------------------ passengers
func _board(sim, l: Line, st: Dictionary) -> void:
	var n: int = int(waiting.get(st["key"], 0))
	if n > 0:
		waiting[st["key"]] = 0
		riders += n
		sim.served += n
		sim.money += n * FARE
		sim.popup.emit(st["centre"] + Vector2(0, -20), "+$%d" % (n * FARE), Color(0.55, 1.0, 0.6))
		sim.sfx.emit("cash")
	for b in st["houses"]:
		if b.ask_t > 0.0:
			b.ask_t = 0.0
			b.ask_ok = sim.time + 5.0
			sim.money += REWARD
			sim.popup.emit(Vector2((b.x + 0.5) * CELL, b.y * CELL - 22.0), "+$%d" % REWARD, Color(1.0, 0.9, 0.35))
			sim.sfx.emit("ding")


## Somebody from this house takes the tram instead of the car. False = no tram here, or the platform is full.
func take(b) -> bool:
	if not rides.has(b) or _rng.randf() >= RIDE:
		return false
	var key: int = rides[b]
	if int(waiting.get(key, 0)) >= QUEUE_MAX:
		return false
	waiting[key] = int(waiting.get(key, 0)) + 1
	return true


# ------------------------------------------------------------------ houses that ask for a station
func _update_asks(sim, dt: float) -> void:
	var open := 0
	var asked := 0
	var houses := 0
	for b in sim.buildings:
		if b.kind != "house" or b.removed:
			continue
		houses += 1
		if b.asked:
			asked += 1
		if b.ask_t <= 0.0:
			continue
		b.ask_t -= dt
		if b.ask_t <= 0.0:
			b.ask_t = 0.0
			b.ask_cool = sim.time + 70.0
			sim._angry(Vector2((b.x + 0.5) * CELL, (b.y + 0.5) * CELL), 1, true)
		else:
			open += 1
	_ask_t -= dt
	if _ask_t > 0.0:
		return
	_ask_t = _rng.randf_range(30.0, 45.0)
	var day: float = float(sim.st["duration"])
	if open >= ASK_MAX or (day > 0.0 and day - sim.time < 90.0):
		return
	var pool: Array = []
	var room: bool = asked < int(ceil(houses * ASK_SHARE))
	for b in sim.buildings:
		if b.kind == "house" and not b.removed and b.build_t <= 0.0 and b.ask_t <= 0.0 and sim.time >= b.ask_cool and not rides.has(b) and (b.asked or room):
			pool.append(b)
	if pool.is_empty():
		return
	var h = pool[_rng.randi() % pool.size()]
	if asked == 0:
		sim.toast.emit("toast.tram_ask")
	h.asked = true
	h.ask_max = ASK_TIME * sim.perk_patience
	h.ask_t = h.ask_max
	sim.popup.emit(Vector2((h.x + 0.5) * CELL, (h.y + 0.5) * CELL), "pop.tram_ask", Color(0.6, 0.85, 1.0))
	sim.sfx.emit("ding")
