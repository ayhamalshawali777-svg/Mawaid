extends RefCounted
## Core simulation: grid, roads, cars, garages, accidents, win/lose rules.
## No rendering or input in here, so it can be driven headless by the test bot.

const D = preload("res://scripts/data.gd")
const COLS := D.COLS
const ROWS := D.ROWS
const CELL := D.CELL
const NCELLS := D.COLS * D.ROWS
const DX := [1, -1, 0, 0]   # direction index: 0=E 1=W 2=S 3=N  (opposite = d ^ 1, axis = d >> 1)
const DY := [0, 0, 1, -1]
const LANE := 6.0
const BIG := 1 << 28

signal popup(pos: Vector2, text: String, color: Color)
signal sfx(sfx_name: String)
signal toast(text: String)
signal crashed(pos: Vector2)
signal ended(win: bool)


class Req:
	var type := 0
	var em := false
	var p := 52.0
	var pm := 52.0
	var born := 0.0


class Building:
	var kind := "house"
	var x := 0
	var y := 0
	var w := 1
	var h := 1
	var type := 0
	var bays := 1
	var lot := 2
	var turbo := 0
	var removed := false
	var active: Array = []
	var parked: Array = []
	var incoming := 0
	var pending: Array = []
	var spawn_t := 4.0
	var disp_t := 0.0
	var doors := PackedInt32Array()
	var door_ver := -1
	var flash := 0.0
	func used() -> int:
		return active.size() + parked.size()
	func cap() -> int:
		return bays + lot


class Car:
	var id := 0
	var type := 0
	var em := false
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
	var ver := -1
	var crash_until := -1.0
	var pos := Vector2.ZERO
	var angle := 0.0
	var off_from := Vector2.ZERO
	var off_to := Vector2.ZERO
	var ang_from := 0.0
	var ang_to := 0.0
	var cd := 0.0


var st: Dictionary = {}
var terrain := PackedByteArray()   # 0 land, 1 water, 2 rock
var road := PackedByteArray()      # 0 none, 1 street, 2 avenue
var ctrl := PackedByteArray()      # 0 none, 1 signal, 2 roundabout, 3 bridge
var bld := PackedInt32Array()
var blocked := PackedFloat32Array()
var slot_car: Array = []
var buildings: Array = []
var cars: Array = []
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
var _event_t := 40.0
var _house_count := 0
var req_count := 0

var _dist := PackedInt32Array()
var _prev := PackedInt32Array()
var _hk := PackedInt32Array()
var _hv := PackedInt32Array()
var _hn := 0
var _pk := 0
var _pv := 0
var last_cost := 0


# ---------------------------------------------------------------- setup
func setup(stage: Dictionary, seed_val: int = 7) -> void:
	st = stage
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
	slot_car.resize(NCELLS * 4)
	slot_car.fill(null)
	_dist.resize(NCELLS * 4)
	_prev.resize(NCELLS * 4)
	_hk.resize(256)
	_hv.resize(256)
	for w in st["water"]:
		for yy in range(w[1], w[1] + w[3]):
			for xx in range(w[0], w[0] + w[2]):
				terrain[yy * COLS + xx] = 1
	for r in st["rocks"]:
		terrain[r[1] * COLS + r[0]] = 2
	money = st["money"]
	tools = st["tools"]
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
		_:
			speed_mul = 1.0
			crash_mul = 1.0
	for g in st["garages"]:
		var gb := _add_garage(g[0], g[1], g[2])
		if g.size() > 3:
			gb.bays = g[3]
	for h in st["houses"]:
		_add_house(h[0], h[1])
	_grow_t = float(st["grow"]["first"])
	_event_t = 45.0


func _add_garage(type: int, x: int, y: int) -> Building:
	var b := Building.new()
	b.kind = "garage"
	b.type = type
	b.x = x
	b.y = y
	b.w = 2
	b.h = 2
	buildings.append(b)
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


# ---------------------------------------------------------------- helpers
func idx(x: int, y: int) -> int:
	return y * COLS + x


func inb(x: int, y: int) -> bool:
	return x >= 0 and x < COLS and y >= 0 and y < ROWS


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
	var ax := cell_x(a)
	var ay := cell_y(a)
	var bx := cell_x(b)
	var by := cell_y(b)
	if by == ay and bx == ax + 1:
		return 0
	if by == ay and bx == ax - 1:
		return 1
	if bx == ax and by == ay + 1:
		return 2
	if bx == ax and by == ay - 1:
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
	return 1.0 + 0.5 * maxf(a, b)


func ramp() -> float:
	var day: float = float(st["duration"]) if st["duration"] > 0 else 600.0
	return 1.0 + 0.4 * minf(time / day, 1.6)


func signal_state(i: int) -> int:
	# 0 = horizontal green, 1 = vertical green, 2 = all red
	var ph := fposmod(time + float(i % 13) * 0.7, 9.0)
	if ph < 4.0:
		return 0
	if ph >= 4.5 and ph < 8.5:
		return 1
	return 2


func green(i: int, axis: int) -> bool:
	return signal_state(i) == axis


func avg_wait() -> float:
	return wait_sum / float(served) if served > 0 else 0.0


func stars() -> int:
	if not win:
		return 0
	var s := 1
	if accidents == 0 and angry <= 2:
		s = 2
		if avg_wait() <= float(st["star_wait"]):
			s = 3
	return s


func garage_at_cell(x: int, y: int) -> Building:
	if not inb(x, y):
		return null
	var bi := bld[idx(x, y)]
	if bi < 0:
		return null
	var b: Building = buildings[bi]
	return b if b.kind == "garage" and not b.removed else null


func house_count() -> int:
	return _house_count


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
		"bay":
			return _upgrade(x, y, true)
		"turbo":
			return _upgrade(x, y, false)
	if tool.begins_with("g"):
		return _place_garage(int(tool.substr(1)), x, y)
	return "skip"


func _place_road(x: int, y: int, k: int) -> String:
	var i := idx(x, y)
	if bld[i] >= 0:
		return "skip"
	if terrain[i] == 2:
		return "Rock in the way"
	if terrain[i] == 1 and ctrl[i] != 3:
		return "Use a Bridge to cross water"
	if road[i] == k or ctrl[i] == 3:
		return "skip"
	if road[i] > 0 and k < road[i]:
		return "skip"
	var cost: int = D.TOOL_INFO["avenue"]["cost"] - 2 if road[i] > 0 else D.TOOL_INFO["road"]["cost"] if k == 1 else D.TOOL_INFO["avenue"]["cost"]
	if money < cost:
		return "Not enough money"
	money -= cost
	road[i] = k
	net_ver += 1
	return ""


func _place_ctrl(x: int, y: int, c: int) -> String:
	var i := idx(x, y)
	if road[i] == 0:
		return "Place it on a road junction"
	if ctrl[i] == 3:
		return "Not on a bridge"
	if ctrl[i] == c:
		return "skip"
	if nbr_count(i) < 3:
		return "Only on junctions (3+ roads)"
	var cost: int = D.TOOL_INFO["signal"]["cost"] if c == 1 else D.TOOL_INFO["round"]["cost"]
	var refund := 0
	if ctrl[i] == 1:
		refund = int(D.TOOL_INFO["signal"]["cost"] / 2)
	elif ctrl[i] == 2:
		refund = int(D.TOOL_INFO["round"]["cost"] / 2)
	if money + refund < cost:
		return "Not enough money"
	money += refund - cost
	ctrl[i] = c
	net_ver += 1
	sfx.emit("place")
	return ""


func _place_bridge(x: int, y: int) -> String:
	var i := idx(x, y)
	if bld[i] >= 0:
		return "skip"
	if terrain[i] == 2:
		return "Rock in the way"
	if road[i] == 0 and terrain[i] == 0:
		return "Bridges go over water or on a road"
	if ctrl[i] == 3:
		return "skip"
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
			return "Bridges go on straight roads or crossings"
	var cost: int = D.TOOL_INFO["bridge"]["cost"]
	var refund := 0
	if ctrl[i] == 1:
		refund = int(D.TOOL_INFO["signal"]["cost"] / 2)
	elif ctrl[i] == 2:
		refund = int(D.TOOL_INFO["round"]["cost"] / 2)
	if money + refund < cost:
		return "Not enough money"
	money += refund - cost
	if road[i] == 0:
		road[i] = 1
	ctrl[i] = 3
	net_ver += 1
	sfx.emit("place")
	return ""


func _erase(x: int, y: int) -> String:
	var i := idx(x, y)
	var bi := bld[i]
	if bi >= 0:
		var b: Building = buildings[bi]
		if b.kind != "garage":
			return "Houses can't be removed"
		if b.used() + b.incoming > 0:
			return "Garage is busy"
		var worth: int = int(D.TYPES[b.type]["cost"]) + (b.bays - 1) * 60 + b.turbo * 70
		money += int(worth / 2)
		b.removed = true
		for yy in range(b.y, b.y + b.h):
			for xx in range(b.x, b.x + b.w):
				bld[yy * COLS + xx] = -1
		net_ver += 1
		sfx.emit("place")
		return ""
	if road[i] == 0:
		return "skip"
	var refund: int = 1 if road[i] == 1 else 2
	if ctrl[i] == 1:
		refund += int(D.TOOL_INFO["signal"]["cost"] / 2)
	elif ctrl[i] == 2:
		refund += int(D.TOOL_INFO["round"]["cost"] / 2)
	elif ctrl[i] == 3:
		refund += int(D.TOOL_INFO["bridge"]["cost"] / 2)
	money += refund
	for d in 4:
		var c = slot_car[i * 4 + d]
		if c != null:
			_remove_car(c)
	road[i] = 0
	ctrl[i] = 0
	net_ver += 1
	return ""


func _upgrade(x: int, y: int, is_bay: bool) -> String:
	var b := garage_at_cell(x, y)
	if b == null:
		return "Tap a garage"
	if is_bay:
		if b.bays >= D.MAX_BAYS:
			return "Garage already has max bays"
		var cost: int = D.BAY_COST[b.bays - 1]
		if money < cost:
			return "Not enough money ($%d)" % cost
		money -= cost
		b.bays += 1
	else:
		if b.turbo >= D.MAX_TURBO:
			return "Turbo already maxed"
		var cost2: int = D.TURBO_COST[b.turbo]
		if money < cost2:
			return "Not enough money ($%d)" % cost2
		money -= cost2
		b.turbo += 1
	b.flash = 1.0
	sfx.emit("place")
	return ""


func can_place_garage(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x + 1 >= COLS or y + 1 >= ROWS:
		return false
	for yy in range(y, y + 2):
		for xx in range(x, x + 2):
			var i := idx(xx, yy)
			if terrain[i] != 0 or road[i] != 0 or bld[i] >= 0:
				return false
	return true


func _place_garage(type: int, x: int, y: int) -> String:
	if not can_place_garage(x, y):
		return "Not enough free space here (needs 2x2)"
	var cost: int = D.TYPES[type]["cost"]
	if money < cost:
		return "Not enough money ($%d)" % cost
	money -= cost
	_add_garage(type, x, y)
	sfx.emit("place")
	popup.emit(Vector2((x + 1) * CELL, (y + 1) * CELL), "New garage", Color(1, 1, 1))
	return ""


# ---------------------------------------------------------------- doors / targets
func doors_of(b: Building) -> PackedInt32Array:
	if b.door_ver == net_ver:
		return b.doors
	var list := PackedInt32Array()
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
				if road[ni] > 0 and ctrl[ni] != 3 and not list.has(ni):
					list.append(ni)
	b.doors = list
	b.door_ver = net_ver
	return list


func _garage_targets(type: int, strict: bool) -> Dictionary:
	var t := {}
	for b in buildings:
		if b.removed or b.kind != "garage" or b.type != type:
			continue
		if strict:
			if b.used() >= b.cap():
				continue
		elif b.used() + b.incoming >= b.cap() + 2:
			continue
		for dc in doors_of(b):
			if t.has(dc):
				t[dc].append(b)
			else:
				t[dc] = [b]
	return t


func _pick_garage(list: Array) -> Building:
	var best: Building = list[0]
	for g in list:
		if g.used() + g.incoming < best.used() + best.incoming:
			best = g
	return best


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


## starts: Array of states (cell*4 + incoming dir). targets: Dictionary cell -> garages.
## Returns Array of cells to drive through (excluding the start cell), or null.
func find_path(starts: Array, targets: Dictionary):
	for s in starts:
		if targets.has(s >> 2):
			last_cost = 0
			return []
	_dist.fill(BIG)
	_prev.fill(-1)
	_hn = 0
	for s in starts:
		_dist[s] = 0
		_hpush(0, s)
	while _hn > 0:
		_hpop()
		var cost := _pk
		var s := _pv
		if cost > _dist[s]:
			continue
		var cell := s >> 2
		var d := s & 3
		if targets.has(cell):
			var out: Array = []
			var cur := s
			while _prev[cur] != -1:
				out.append(cur >> 2)
				cur = _prev[cur]
			out.reverse()
			last_cost = cost
			return out
		var dead := nbr_count(cell) <= 1
		var cx := cell_x(cell)
		var cy := cell_y(cell)
		var is_bridge := ctrl[cell] == 3
		for nd in 4:
			if nd == (d ^ 1) and not dead:
				continue
			if is_bridge and nd != d:
				continue
			var nx: int = cx + DX[nd]
			var ny: int = cy + DY[nd]
			if nx < 0 or nx >= COLS or ny < 0 or ny >= ROWS:
				continue
			var ni := ny * COLS + nx
			if road[ni] == 0 or blocked[ni] > time:
				continue
			var step := 10 if road[ni] == 1 else 6
			var ct := ctrl[ni]
			if ct == 1:
				step += 9
			elif ct == 2:
				step += 4
			elif ct == 3:
				step += 3
			elif nbr_count(ni) >= 3:
				step += 2
			var base := ni * 4
			for q in 4:
				if slot_car[base + q] != null:
					step += 4
			var ns := base + nd
			var nc := cost + step
			if nc < _dist[ns]:
				_dist[ns] = nc
				_prev[ns] = s
				_hpush(nc, ns)
	return null


# ---------------------------------------------------------------- update
func update(dt: float) -> void:
	if over:
		return
	time += dt
	_update_events(dt)
	_update_growth(dt)
	_update_houses(dt)
	_update_cars(dt)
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
	var cands: Array = []
	for i in NCELLS:
		if road[i] > 0 and ctrl[i] == 0 and nbr_count(i) == 2:
			cands.append(i)
	if cands.is_empty():
		return
	var pick: int = cands[rng.randi() % cands.size()]
	blocked[pick] = time + 22.0
	net_ver += 1
	toast.emit("Roadworks! A street is closed for a while")
	popup.emit(center(pick), "Roadworks", Color(1.0, 0.8, 0.2))


func _update_growth(dt: float) -> void:
	_grow_t -= dt
	if _grow_t > 0.0:
		return
	_grow_t = float(st["grow"]["every"]) * rng.randf_range(0.85, 1.15)
	if _house_count >= int(st["grow"]["max"]) + 3:
		return
	for _try in 80:
		var x := rng.randi_range(1, COLS - 2)
		var y := rng.randi_range(1, ROWS - 2)
		var i := idx(x, y)
		if terrain[i] != 0 or road[i] != 0 or bld[i] >= 0:
			continue
		var ok := true
		for yy in range(maxi(0, y - 2), mini(ROWS, y + 3)):
			for xx in range(maxi(0, x - 2), mini(COLS, x + 3)):
				if bld[idx(xx, yy)] >= 0:
					ok = false
		if not ok:
			continue
		_add_house(x, y)
		toast.emit("A new house appeared!")
		popup.emit(center(i), "New house", Color(1, 1, 1))
		sfx.emit("place")
		return


func _update_houses(dt: float) -> void:
	var rm := rush_mult()
	var rp := ramp()
	for b in buildings:
		if b.removed or b.kind != "house":
			continue
		b.spawn_t -= dt
		if b.spawn_t <= 0.0:
			b.spawn_t = float(st["spawn"]) * rng.randf_range(0.8, 1.25) / (rp * rm)
			_spawn_req(b)
		var i := 0
		while i < b.pending.size():
			var r: Req = b.pending[i]
			r.p -= dt
			if r.p <= 0.0:
				b.pending.remove_at(i)
				_angry(center(idx(b.x, b.y)), 2 if r.em else 1)
			else:
				i += 1
		b.disp_t -= dt
		if b.disp_t <= 0.0 and not b.pending.is_empty():
			b.disp_t = 0.45
			_try_dispatch(b)


func _spawn_req(h: Building) -> void:
	if h.pending.size() >= 8:
		return
	var have := {}
	for b in buildings:
		if not b.removed and b.kind == "garage":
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
	r.pm = 26.0 if r.em else 56.0
	r.p = r.pm
	r.born = time
	h.pending.append(r)
	req_count += 1


func _angry(pos: Vector2, n: int) -> void:
	angry += n
	popup.emit(pos, "Angry!" if n == 1 else "MISSED! x2", Color(1.0, 0.35, 0.3))
	sfx.emit("angry")


func _try_dispatch(h: Building) -> void:
	var doors := doors_of(h)
	if doors.is_empty():
		return
	var req: Req = h.pending[0]
	for r in h.pending:
		if r.em:
			req = r
			break
	var targets := _garage_targets(req.type, false)
	if targets.is_empty():
		return
	var best_path = null
	var best_cost := BIG
	var best_door := -1
	for door in doors:
		if blocked[door] > time:
			continue
		var res = find_path([door * 4, door * 4 + 1, door * 4 + 2, door * 4 + 3], targets)
		if res != null and last_cost < best_cost:
			best_cost = last_cost
			best_path = res
			best_door = door
	if best_path == null:
		return
	var fd := 0
	if best_path.is_empty():
		for q in 4:
			if slot_car[best_door * 4 + q] == null:
				fd = q
				break
	else:
		fd = dir_between(best_door, best_path[0])
	if slot_car[best_door * 4 + fd] != null:
		return
	var c := Car.new()
	c.id = _next_id
	_next_id += 1
	c.type = req.type
	c.em = req.em
	c.cur = best_door
	c.dir = fd
	c.ndir = fd
	c.path = best_path
	c.p = req.p
	c.pm = req.pm
	c.born = req.born
	c.ver = net_ver
	c.off_from = lane_off(fd)
	c.off_to = c.off_from
	c.ang_from = dir_vec(fd).angle()
	c.ang_to = c.ang_from
	c.pos = center(best_door) + c.off_to
	c.angle = c.ang_to
	var final_cell: int = best_door if best_path.is_empty() else best_path.back()
	if targets.has(final_cell):
		c.garage = _pick_garage(targets[final_cell])
		c.garage.incoming += 1
	slot_car[best_door * 4 + fd] = c
	cars.append(c)
	h.pending.erase(req)


# ---------------------------------------------------------------- cars
func _remove_car(c: Car) -> void:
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
	var gone: Array = []
	for c in cars:
		if _update_car(c, dt):
			gone.append(c)
	for c in gone:
		_remove_car(c)


func _update_car(c: Car, dt: float) -> bool:
	if c.crash_until >= 0.0:
		return time >= c.crash_until
	c.p -= dt
	c.cd -= dt
	if c.p <= 0.0:
		_angry(c.pos, 2 if c.em else 1)
		return true
	if c.nxt >= 0:
		var spd := 2.3 * speed_mul
		if c.em:
			spd *= 1.3
		if road[c.cur] == 2 and road[c.nxt] == 2:
			spd *= 1.6
		if ctrl[c.cur] == 2 or ctrl[c.nxt] == 2:
			spd *= 0.75
		c.t += dt * spd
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
		_update_car_pos(c)
		if c.nxt >= 0:
			return false
	# at rest on c.cur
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
		c.off_from = c.off_to
		c.off_to = lane_off(nd)
		c.ang_from = c.ang_to
		c.ang_to = c.ang_from + angle_difference(c.ang_from, dir_vec(nd).angle())
		slot_car[nxt * 4 + nd] = c
		_update_car_pos(c)
	else:
		c.wait += dt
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


func _can_enter(c: Car, ni: int, nd: int) -> bool:
	if slot_car[ni * 4 + nd] != null:
		return false
	if blocked[ni] > time:
		return false
	var ct := ctrl[ni]
	var axis := nd >> 1
	if ct == 1:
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
	elif ct == 0 and nbr_count(ni) >= 3:
		# never drive into a junction that holds a wrecked car
		for od in 4:
			var o = slot_car[ni * 4 + od]
			if o != null and o.crash_until >= 0.0:
				return false
	return true


func _adjacent_to(cell: int, g: Building) -> bool:
	return doors_of(g).has(cell)


func _repath(c: Car, strict: bool) -> bool:
	var targets := _garage_targets(c.type, strict)
	if targets.is_empty():
		return false
	var res = find_path([c.cur * 4 + c.dir], targets)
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
	var g := _pick_garage(targets[final_cell])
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
		var entry := {"t": 0.0, "tot": float(D.TYPES[g.type]["time"]), "born": c.born, "em": c.em}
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
	for b in buildings:
		if b.removed or b.kind != "garage":
			continue
		b.flash = maxf(0.0, b.flash - dt * 2.0)
		var spd := 1.0 + 0.3 * float(b.turbo)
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
	var pay: int = D.TYPES[b.type]["pay"]
	money += pay
	served += 1
	wait_sum += time - float(a["born"])
	b.flash = 1.0
	var pos := Vector2((b.x + 1) * CELL, b.y * CELL)
	popup.emit(pos, "+$%d" % pay, Color(0.55, 1.0, 0.6))
	sfx.emit("ding")


func _update_crashes() -> void:
	var buckets := {}
	for c in cars:
		if c.crash_until >= 0.0:
			continue
		var cx := clampi(int(c.pos.x / CELL), 0, COLS - 1)
		var cy := clampi(int(c.pos.y / CELL), 0, ROWS - 1)
		var ci := cy * COLS + cx
		if ctrl[ci] != 0 or road[ci] == 0 or nbr_count(ci) < 3:
			continue
		if buckets.has(ci):
			buckets[ci].append(c)
		else:
			buckets[ci] = [c]
	var r := 9.0 * crash_mul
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
	accidents += 1
	var mid := (a.pos + b.pos) * 0.5
	crashed.emit(mid)
	popup.emit(mid, "CRASH!", Color(1.0, 0.3, 0.2))
	sfx.emit("crash")


func _check_end() -> void:
	if over:
		return
	if int(st["goal"]) > 0 and served >= int(st["goal"]):
		_finish(true, "")
	elif accidents >= int(st["max_acc"]):
		_finish(false, "Too many accidents")
	elif angry >= int(st["max_angry"]):
		_finish(false, "Drivers lost their patience")
	elif cars.size() >= int(st["max_cars"]):
		_finish(false, "Gridlock - too many cars on the road")
	elif int(st["duration"]) > 0 and time >= float(st["duration"]):
		_finish(false, "Time's up")


func _finish(w: bool, reason: String) -> void:
	over = true
	win = w
	lose_reason = reason
	ended.emit(w)
