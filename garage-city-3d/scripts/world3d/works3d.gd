extends Node3D
## Everything the building crews do: roads, rails and bridges being laid, garages and houses going up, demolition, fitters.
## The rules and the timing live in construction.gd; here is what it looks like.

const W3 = preload("res://scripts/world3d/w3.gd")
const D = preload("res://scripts/core/data.gd")
const Mats = preload("res://scripts/world3d/mats.gd")
const Models = preload("res://scripts/world3d/models.gd")
const Crowd = preload("res://scripts/world3d/crowd.gd")
const Machines = preload("res://scripts/world3d/machines.gd")
const Cars3D = preload("res://scripts/world3d/cars3d.gd")
const Buildings3D = preload("res://scripts/world3d/buildings3d.gd")
const Rails3D = preload("res://scripts/world3d/rails3d.gd")
const Nature3D = preload("res://scripts/world3d/nature3d.gd")
const Show = preload("res://scripts/game/fit_show.gd")
const COLS := W3.COLS
const TOWER := 5

var sim
var build
var theme := "meadow"
var roads
var cars
var nature
var ground
var crowd := Crowd.new()
var mach: Machines
var shells := {}                # building site -> node with the walls that are going up
var falling: Array = []         # trees that are being felled
var spots := {}                 # building site -> place above it (for the progress bars)
var _known := {}
var _trees := {}
var _tver := -1
var _earth := {}
var _t := 0.0


func setup(s, b, theme_name: String, r, c, n, land) -> void:
	sim = s
	build = b
	theme = theme_name
	roads = r
	cars = c
	nature = n
	ground = land
	add_child(crowd)
	mach = Machines.new(crowd)
	var tar := Mats.surface("asphalt", Color(0.42, 0.42, 0.45), 0.55)
	tar.set_shader_parameter("no_snow", 1.0)
	_plate("fresh", Vector3(6.0, 0.12, 6.0), tar)
	_plate("fresh_arm", Vector3(1.02, 0.12, 6.0), tar)
	_plate("slab", Vector3(1, 1, 1), Mats.surface("concrete", Color(0.82, 0.81, 0.78)))
	_plate("board", Vector3(1, 1, 1), Mats.of("wood#B98A55"))
	_plate("steelbar", Vector3(1, 1, 1), Mats.of("satin#A83A24"))
	_plate("rebar", Vector3(1, 1, 1), Mats.of("steel"))
	_plate("rubble_tar", Vector3(1, 1, 1), Mats.surface("asphalt", Color(0.8, 0.8, 0.82)))
	_plate("gravelbed", Vector3(1, 1, 1), Mats.surface("gravel", Color(0.82, 0.8, 0.78)))
	_plate("railbar", Vector3(1, 1, 1), Mats.of("rail"))
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = Cars3D.puff()
	q.material = m
	crowd.have("puff", q, true, false)
	var sp := QuadMesh.new()
	sp.size = Vector2(0.09, 0.09)
	var sm := StandardMaterial3D.new()
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(4.0, 2.6, 0.9)
	sp.material = sm
	crowd.have("spark", sp, false, false)


func _plate(n: String, size: Vector3, m: Material) -> void:
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	crowd.have(n, b)


## A box of any size: centre, half turn around y, size.
func box(n: String, at: Vector3, size: Vector3, yaw := 0.0) -> void:
	crowd.add(n, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), at))


## Cells with bare earth (for the picture of the ground): cell -> how much.
func earth() -> Dictionary:
	return _earth


func update(dt: float) -> void:
	_t += dt
	var bare := {}
	_falling(dt)
	spots.clear()
	if build != null:
		for job in build.jobs:
			_job(job, bare)
		for f in build.fixtures:
			_fixture(f, bare)
		for f in build.leaving:
			_fixture(f, bare)
		_garage_sites(bare)
		for p in build.parts:
			_puff(p)
	_houses(bare)
	if bare != _earth:
		_earth = bare
	crowd.flush()


func _puff(p: Dictionary) -> void:
	var f: float = float(p["age"]) / float(p["life"])
	var c: Color = p["col"]
	var at := W3.p(p["pos"], 0.0)
	if c.r > 0.95 and c.g > 0.75 and c.b < 0.5:                     # sparks
		for k in 3:
			var a := k * 2.1 + float(p["r"]) * 9.0
			crowd.add("spark", Transform3D(Basis(), at + Vector3(cos(a) * f * 1.4, 1.2 + 1.5 * f - 3.4 * f * f + 0.2 * k, sin(a) * f * 1.4)))
		return
	var size: float = float(p["r"]) * W3.K * (2.2 + f * 4.2)
	crowd.add("puff", Transform3D(Basis.from_scale(Vector3(size, size, size)), at + Vector3(0.4 * f, 0.35 + 1.9 * f, 0)), Color(c.r, c.g, c.b, c.a * (1.0 - f)))


# ------------------------------------------------------------------ trees that fall when the crew has cut them
func _falling(dt: float) -> void:
	if build == null:
		return
	if build.clear_ver != _tver:
		_tver = build.clear_ver
		for k in build.cleared:
			if _known.has(k):
				continue
			_known[k] = true
			if sim.terrain[k] != 0:
				continue
			var saved: Dictionary = build.cleared.duplicate()
			build.cleared.erase(k)
			var tree: Dictionary = Nature3D.tree_of(sim, theme, build, k % COLS, k / COLS)
			build.cleared = saved
			if not tree.is_empty():
				tree["age"] = 0.0
				tree["way"] = float((k * 37) % 63) * 0.1
				falling.append(tree)
	var i := 0
	while i < falling.size():
		var tr: Dictionary = falling[i]
		tr["age"] = float(tr["age"]) + dt
		var u: float = tr["age"]
		if u > 1.9:
			falling.remove_at(i)
			continue
		var lean := minf(1.0, u / 0.9)
		lean = lean * lean * PI * 0.47
		var gone := smoothstep(1.3, 1.9, u)
		var sc: float = float(tr["scale"]) * (1.0 - gone * 0.6)
		var axis := Vector3(cos(tr["way"]), 0, sin(tr["way"]))
		crowd.add(tr["name"], Transform3D(Basis(axis, lean) * Basis(Vector3.UP, tr["turn"]).scaled(Vector3(sc, sc, sc)), (tr["at"] as Vector3) - Vector3(0, gone * 1.2, 0)))
		i += 1


# ------------------------------------------------------------------ crews on a route: roads, rails, bridges, demolition
func _on(px: Vector2, ang: float) -> Transform3D:
	return cars.on_road(px, ang, Vector3.ZERO, 3.2)


func _cone(at: Vector3) -> void:
	crowd.add("cone", Transform3D(Basis(), at))


func _job(job: Dictionary, bare: Dictionary) -> void:
	var ds: int = int(job["dstate"])
	if ds == 1 or ds == 2:
		var dg: Array = job["dig"]
		var di: int = mini(int(job["dig_i"]), dg.size() - 1)
		var rock: bool = str(dg[di]["kind"]) == "rock"
		var busy: bool = ds == 1 and float(job["dwork"]) > 0.0
		var pose: Array = Machines.FOLDED if not busy else (Machines.breaking(_t) if rock else Machines.digging(_t, 0.7))
		mach.excavator(_on(job["dpos"], float(job["dang"])), pose, "ex_hammer" if rock else "ex_bucket")
	var a := W3.p(job["ca"], 0.03)
	var b := W3.p(job["cb"], 0.03)
	for q in [a + Vector3(-3.4, 0, 3.4), a + Vector3(3.4, 0, 3.4), b + Vector3(3.4, 0, -3.4), b + Vector3(-3.4, 0, -3.4)]:
		_cone(q)
	for c in job["cells"]:
		if bool(c["shown"]) or bool(c.get("cancel", false)):
			continue
		_job_cell(job, c, bare)
	var ups: Array = job["u"]
	var wa: float = float(job["wa"]) - 30.0
	var wb: float = float(job["wb"]) + 30.0
	var decks := {}                                      # bridge cells of this route that are not finished
	for c in job["cells"]:
		if bool(c["br"]) and not bool(c["demo"]) and not bool(c["shown"]) and not bool(c.get("cancel", false)):
			decks[int(c["y"]) * COLS + int(c["x"])] = int(c["stage"])
	var ahead := 1.0e9
	for q in 3:
		var u: float = float(ups[q])
		if u < -float(job["la"]) or u > float(job["ltot"]) + float(job["lx"]):
			continue
		if not decks.is_empty():                         # nobody drives where there is no deck yet: they wait in front of it
			var u0 := u
			while u > -float(job["la"]) and _deck_stage(decks, build._path_pos(job, u + 22.0)) in [0, 1]:
				u -= 6.0
			if u < u0:
				u = minf(u, ahead - 46.0)
			ahead = u
		var t := _on(build._path_pos(job, u), build._path_ang(job, u))
		if _deck_stage(decks, build._path_pos(job, u)) >= 2:
			t.origin.y = maxf(t.origin.y, _deck_height(_cell_of(build._path_pos(job, u))) + 0.12)
		var on: bool = u >= wa and u <= wb
		var hook = null
		if bool(job.get("lift", false)):
			if q == 0:
				mach.crane(t, t * Vector3(-7.0, 2.2 + 0.7 * sin(_t * 1.6), 0.8 * sin(_t * 0.9)) if on else null)
			elif q == 1:
				mach.lorry(t, "load_rails" if u > float(job["wa"]) + 20.0 else "")
			else:
				mach.dozer(t, on, _t)
		elif bool(job.get("demo", false)):
			if q == 0:
				mach.excavator(t, Machines.breaking(_t, PI) if on else Machines.FOLDED, "ex_hammer")
			elif q == 1:
				mach.dozer(t, on, _t)
			else:
				mach.lorry(t, "load_rubble" if u > float(job["wa"]) + 20.0 else "")
		elif bool(job.get("rail", false)):
			if q == 0:
				mach.dozer(t, on, _t)
			elif q == 1:
				mach.lorry(t, "load_rails")
			else:
				if on:
					hook = t * Vector3(-6.4, 1.3 + 0.9 * absf(sin(_t * 1.1)), 0.9 * sin(_t * 0.55))
					_rail_panel(hook - Vector3(0, 0.6, 0), t.basis.get_euler().y, 5.4)
				mach.crane(t, hook)
		elif bool(job.get("bridge", false)):
			if q == 0:
				if on:
					hook = t * Vector3(-6.6, 2.4 + 1.1 * sin(_t * 0.9), 1.2 * sin(_t * 0.6))
					crowd.add("beam_load", Transform3D(t.basis, hook - Vector3(0, 1.45, 0)))
				mach.crane(t, hook)
			else:
				mach.lorry(t, "load_planks" if q == 1 else "load_steel")
		elif q == 0:
			mach.dozer(t, on, _t)
		elif q == 1:
			mach.paver(t)
			if on:
				_steam(t * Vector3(-2.6, 0.3, 0))
		else:
			mach.roller(t)
		if on and q == 1:                                # two workers walk beside it
			for k in 2:
				var side := 2.6 if k == 0 else -2.6
				crowd.person("w", t * Vector3(-1.6 + k * 1.2, 0.0, side), t.basis.get_euler().y, 0.0, 0.5 + 0.4 * sin(_t * 5.0 + k), 1.0, (t.origin.x + t.origin.z) / (4.0 * Crowd.STEP) * signf(t.basis.x.x + t.basis.x.z + 0.001) + k * 0.4)


func _cell_of(px: Vector2) -> int:
	return clampi(int(px.y / 38.0), 0, sim.NCELLS / COLS - 1) * COLS + clampi(int(px.x / 38.0), 0, COLS - 1)


## How far the bridge is under this place: -1 = there is none to build here.
func _deck_stage(decks: Dictionary, px: Vector2) -> int:
	return decks.get(_cell_of(px), -1)


func _deck_height(i: int) -> float:
	return 1.15 if sim.road[i] == 0 or sim.terrain[i] == 1 else 2.75


func _steam(at: Vector3) -> void:
	for k in 4:
		var u := fposmod(_t * 0.6 + k * 0.25, 1.0)
		var s := 0.6 + u * 1.8
		crowd.add("puff", Transform3D(Basis.from_scale(Vector3(s, s, s)), at + Vector3(sin(k * 2.4) * 0.8, u * 2.2, cos(k * 3.1) * 0.9)), Color(1, 1, 1, 0.16 * (1.0 - u)))


## Rails on their sleepers, `l` metres long.
func _rail_panel(at: Vector3, yaw: float, l: float) -> void:
	var f := Basis(Vector3.UP, yaw)
	for s in [-0.72, 0.72]:
		box("railbar", at + f * Vector3(0, 0.2, s), Vector3(l, 0.12, 0.09), yaw)
	var n := int(l / 0.73)
	for k in n:
		crowd.add("sleeper", Transform3D(f, at + f * Vector3((k - (n - 1) * 0.5) * 0.727, 0, 0)))


func _job_cell(job: Dictionary, c: Dictionary, bare: Dictionary) -> void:
	var x: int = int(c["x"])
	var y: int = int(c["y"])
	var i: int = y * COLS + x
	var stage: int = int(c["stage"])
	var at := W3.cell(i)
	var since: float = float(job["t"]) - float(c.get("since", 0.0))
	if stage <= 0:
		return
	if bool(c["lift"]):
		var ax: int = sim.rail_axis(i)
		if stage == 1 and since < 1.5:
			var up := smoothstep(0.0, 1.0, since / 1.5) * 3.6
			for o in [-Rails3D.OFF, Rails3D.OFF]:
				_rail_panel(at + (Vector3(0, up, o) if ax != 1 else Vector3(o, up, 0)), 0.0 if ax != 1 else PI * 0.5, 7.6)
		if sim.road[i] == 0:
			bare[i] = 1.0
		return
	if bool(c["demo"]):
		_rubble(at, i, 6 if stage == 1 else 10, stage)
		return
	if bool(c["br"]):
		_bridge_works(i, at, stage, since)
		return
	if sim.road[i] == 0:
		bare[i] = 1.0
	if bool(c["rail"]):
		if stage >= 2 and sim.road[i] == 0:
			var ax: int = sim.rail_axis(i, build)
			var turn := 0.0 if ax != 1 else PI * 0.5
			for o in [-Rails3D.OFF, Rails3D.OFF]:
				var m := at + (Vector3(0, 0, o) if ax != 1 else Vector3(o, 0, 0))
				box("gravelbed", m + Vector3(0, 0.0, 0), Vector3(8.0, 0.06, 2.9), turn)
				for k in 11:
					crowd.add("sleeper", Transform3D(Basis(Vector3.UP, turn), m + Basis(Vector3.UP, turn) * Vector3(-3.64 + k * 0.727, -0.08, 0)))
		return
	if stage == 1:                                    # levelled ground: heaps of earth along both sides
		var ho: bool = build._horizontal(x, y)
		for k in 4:
			var s := 1.0 if k % 2 == 0 else -1.0
			var along := -2.0 + 4.0 * (k / 2) + float((i * 7 + k * 5) % 9) * 0.15
			var p := at + (Vector3(along, 0, s * 3.5) if ho else Vector3(s * 3.5, 0, along))
			crowd.add("pile_dirt", Transform3D(Basis(Vector3.UP, k * 1.7 + i).scaled(Vector3(1.35, 0.7, 0.75) if ho else Vector3(0.75, 0.7, 1.35)), p))
		return
	crowd.add("fresh", Transform3D(Basis(), at + Vector3(0, -0.01, 0)))
	for d in 4:
		var v: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][d]
		if build._live(x + v.x, y + v.y):
			crowd.add("fresh_arm", Transform3D(Basis(Vector3.UP, 0.0 if d < 2 else PI * 0.5), at + W3.dir3(d) * 3.5 + Vector3(0, -0.012, 0)))
	if since < 2.5:
		_steam(at)


func _rubble(at: Vector3, i: int, n: int, stage: int) -> void:
	for k in n:
		var a := float((i * 13 + k * 29) % 100) * 0.0628
		var r := 0.5 + float((i * 7 + k * 17) % 30) * 0.095
		var p := at + Vector3(cos(a) * r, 0.12, sin(a) * r)
		var s := 0.5 + float((k * 11 + i) % 7) * 0.13
		crowd.add("rubble_tar", Transform3D(Basis(Vector3(cos(a), 0, sin(a)), 0.3 + 0.1 * (k % 4)) * Basis(Vector3.UP, a * 3.0) * Basis.from_scale(Vector3(s, 0.16, s * 0.8)), p))
	if stage >= 2:
		for k in 2:
			crowd.add("pile_rubble", Transform3D(Basis(Vector3.UP, i + k).scaled(Vector3(1.3, 1.0, 1.3)), at + Vector3(-1.4 + k * 2.6, 0, 0.8 - k * 1.5)))


func _bridge_works(i: int, at: Vector3, stage: int, since: float) -> void:
	var ax: int = build.bridge_dir(i % COLS, i / COLS)
	var yaw := 0.0 if ax == 0 else -PI * 0.5
	var f := Basis(Vector3.UP, yaw)
	var h := _deck_height(i)
	var grow := clampf(since / 0.8, 0.0, 1.0) if stage == 1 else 1.0
	var low := -3.0 if sim.terrain[i] == 1 else 0.0
	for s in [-3.6, 3.6]:                              # piers, then the girders
		for q in [-2.6, 2.6]:
			var top := lerpf(low, h - 0.5, grow)
			box("slab", at + f * Vector3(s, 0, q) + Vector3(0, (low + top) * 0.5, 0), Vector3(0.6, top - low, 0.6), yaw)
	if grow >= 1.0:
		for q in [-2.8, -0.95, 0.95, 2.8]:
			box("steelbar", at + Vector3(0, h - 0.3, 0) + f * Vector3(0, 0, q), Vector3(8.0, 0.42, 0.26), yaw)
	if stage >= 2:
		var g := clampf(since / 0.9, 0.0, 1.0)
		box("slab", at + Vector3(0, h, 0) + f * Vector3(-4.0 + 4.0 * g, 0, 0), Vector3(maxf(8.0 * g, 0.05), 0.24, 7.8), yaw)
		for k in 5:
			for s in [-3.8, 3.8]:
				box("rebar", at + Vector3(0, h + 0.5, 0) + f * Vector3(-3.4 + k * 1.7, 0, s), Vector3(0.05, 0.9, 0.05), yaw)
	for k in 2 if grow >= 1.0 else 0:                    # (not before there is something to stand on)
		crowd.person("w", at + Vector3(0, h - 0.08 if stage == 1 else h + 0.12, 0) + f * Vector3(-1.5 + k * 3.0, 0, 0.95 if k == 0 else -0.95), yaw + k * PI, 0.0, 1.2 + 0.5 * sin(_t * 7.0 + k * 2.0))


# ------------------------------------------------------------------ garages
## The side where the road will be: a road beside it, else towards the viewer.
func side_of(x: int, y: int, w: int) -> int:
	for yy in range(y, y + w):
		for xx in range(x, x + w):
			for d in 4:
				var v: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][d]
				var nx := xx + v.x
				var ny := yy + v.y
				if nx < 0 or ny < 0 or nx >= COLS or ny >= W3.ROWS or (nx >= x and nx < x + w and ny >= y and ny < y + w):
					continue
				var n := ny * COLS + nx
				if (sim.road[n] > 0 or build != null and build._live(nx, ny)) and sim.ctrl[n] != 3:
					return Buildings3D.side_to({"x": x, "y": y, "w": w, "h": w}, n)
	return 2


func _garage_sites(bare: Dictionary) -> void:
	var alive := {}
	for st in build.sites:
		var x: int = int(st["x"])
		var y: int = int(st["y"])
		var key := "g%d_%d" % [x, y]
		alive[key] = true
		for yy in 2:
			for xx in 2:
				bare[(y + yy) * COLS + x + xx] = 1.0
		var mid := Vector3((x + 1) * W3.CELL, 0, (y + 1) * W3.CELL)
		spots[key] = [mid + Vector3(0, 10.5, 0), st]
		if not st.has("side3"):
			st["side3"] = side_of(x, y, 2)
			if bool(st.get("demo", false)):
				st["side3"] = int(st.get("side_was", st["side3"]))
		var t := Transform3D(Basis(Vector3.UP, W3.face(int(st["side3"]))), mid)
		var p: float = clampf(float(st["t"]) / float(st["dur"]), 0.0, 1.0)
		_fence(t, 7.95, p > 0.96)
		if bool(st.get("demo", false)):
			_demo_site(key, st, t, p)
		elif not (st["rocks"] as Array).is_empty():
			var c := W3.p(build._centre(st["rocks"][0]))
			var from := mid + (mid - c).normalized() * 1.6 if mid.distance_to(c) > 0.1 else mid
			var v := c - from
			mach.excavator(Transform3D(Basis(Vector3.UP, atan2(-v.z, v.x)), from), Machines.breaking(_t), "ex_hammer")
		else:
			_garage_site(key, st, t, p)
	for k in shells.keys():
		if String(k).begins_with("g") and not alive.has(k):
			shells[k].queue_free()
			shells.erase(k)


func _fence(t: Transform3D, r: float, opening := false) -> void:
	var n := int(r)
	var w := r * 2.0 / n
	for s in 4:
		var b := t.basis * Basis(Vector3.UP, s * PI * 0.5)
		for k in n:
			if s == 0 and (k == n / 2 or opening):              # the gate
				continue
			crowd.add("fence_panel", Transform3D(b * Basis.from_scale(Vector3(w / 2.14, 0.85, 1)), t.origin + b * Vector3(-r + (k + 0.5) * w, 0.03, r)))


## The walls of a building that is going up: the finished model, cut off at a height.
func _shell(key: String, n: String, t: Transform3D, cut: float) -> void:
	if not shells.has(key):
		var g := Models.node(n)
		Mats.make_cut(g)
		add_child(g)
		shells[key] = g
	var mi: MeshInstance3D = shells[key]
	mi.transform = t
	mi.visible = cut > 0.02
	mi.set_instance_shader_parameter("cut_y", cut)


func _garage_site(key: String, st: Dictionary, t: Transform3D, p: float) -> void:
	var type: int = int(st["type"])
	var yaw := t.basis.get_euler().y
	var crane_at := t * Vector3(6.3, 0.0, 4.6)
	var hook := t * Vector3(0.0, 9.0 + sin(_t * 0.7), 1.0)
	# 1. digging
	if p < 0.17:
		var u := t * Transform3D(Basis(Vector3.UP, PI * 0.8 + 0.2 * sin(_t * 0.2)), Vector3(1.0, 0, 1.2))
		mach.excavator(u, Machines.digging(_t, 0.6))
	var heap := clampf(p / 0.15, 0.0, 1.0) * (1.0 - smoothstep(0.75, 0.9, p))
	if heap > 0.02:
		crowd.add("pile_dirt", t * Transform3D(Basis.from_scale(Vector3(1.9, 1.9 * heap, 1.6)), Vector3(-5.6, 0, 5.4)))
	# 2. the foundation
	var s := clampf((p - 0.10) / 0.12, 0.0, 1.0)
	if s > 0.0:
		box("slab", t * Vector3(-7.4 + 7.4 * s, 0.05, -4.1), Vector3(maxf(14.8 * s, 0.05), 0.16, 7.0), yaw)
		if s < 1.0:
			for k in 9:
				box("rebar", t * Vector3(-7.0 + k * 1.75, 0.16, -4.1), Vector3(0.05, 0.05, 6.8), yaw)
			mach.mixer(t * Transform3D(Basis(), Vector3(-1.4, 0.0, 1.6)), _t)
	# 3. the steel frame: the tower crane brings one bay after the other, then the roof
	var up := clampf(p / 0.10, 0.0, 1.0)
	var lift := (p - 0.22) / 0.30 * 6.0
	if p >= 0.22 and p < 0.93:
		for k in 5:
			var u := lift - k
			if u >= 1.0:
				for part in ["col%da" % k, "col%db" % k, "beam%d" % k]:
					crowd.add("frame2_" + part, t * Transform3D(Basis(), Vector3(0, 0.03, 0)))
			elif u > 0.0:
				var goal := Vector3([-7.25, -3.62, 0.0, 3.62, 7.25][k], 5.05, -4.1)
				hook = t * _swing(Vector3(1.0, 1.4, 4.4), goal, u, 10.5) + Vector3(0, 1.3, 0)
				var off := hook - Vector3(0, 1.3, 0) - t * goal
				for part in ["col%da" % k, "col%db" % k, "beam%d" % k]:
					crowd.add("frame2_" + part, Transform3D(t.basis, t.origin + off + Vector3(0, 0.03, 0)))
				_slings(hook, t * _swing(Vector3(1.0, 1.4, 4.4), goal, u, 10.5), t.basis, 3.0)
		if lift >= 6.0:
			crowd.add("frame2_top", t * Transform3D(Basis(), Vector3(0, 0.03, 0)))
		elif lift > 5.0:
			var g := _swing(Vector3(0.0, 1.0, 3.0), Vector3(0, 5.25, -4.1), lift - 5.0, 9.5)
			hook = t * g + Vector3(0, 1.6, 0)
			crowd.add("frame2_top", Transform3D(t.basis, t.origin + t.basis * (g - Vector3(0, 5.25, -4.1))))
			_slings(hook, t * g, t.basis, 5.0)
		if lift < 5.0:
			for k in 2:
				crowd.add("pallet_steel", t * Transform3D(Basis(Vector3.UP, 0.1), Vector3(1.0, 0.03 + k * 0.33, 4.4)))
	# 4. walls and roof grow behind the scaffolding
	var w := clampf((p - 0.50) / 0.42, 0.0, 1.0)
	if w > 0.0:
		_shell(key, "garage_%d" % type, t, lerpf(0.1, 9.0, w))
		if w < 1.0:
			var q := fposmod(_t * 0.28, 1.0)
			if q < 0.75 and w < 0.85:                       # wall panels on the hook
				var side := -5.0 + float(int(_t * 0.28) % 5) * 2.5
				var g := _swing(Vector3(2.4, 0.4, 4.2), Vector3(side, minf(8.0 * w, 5.0), -0.2), q / 0.75, 9.8)
				hook = t * g + Vector3(0, 3.6, 0)
				crowd.add("wall_load", Transform3D(t.basis, t * g))
		if w < 0.94:
			crowd.add("pallet_bricks", t * Transform3D(Basis(), Vector3(3.6, 0.03, 5.6)))
			crowd.add("pallet_bricks", t * Transform3D(Basis(Vector3.UP, 0.4), Vector3(2.2, 0.03, 5.8)))
	if p > 0.42 and p < 0.97:
		var rows := clampi(int(ceilf((p - 0.42) / 0.07)), 1, 3) if p < 0.9 else 3 - int((p - 0.9) / 0.024)
		for r in rows:
			for k in 7:
				crowd.add("scaffold", t * Transform3D(Basis(), Vector3(-6.0 + k * 2.0, 0.05 + r * 2.0, 0.35)))
			for k in 3:
				for e in [-8.05, 8.05]:
					crowd.add("scaffold", t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(e * 0.985, 0.05 + r * 2.0, -6.2 + k * 2.0)))
		for k in 3:                                     # people on it
			var lv := mini(rows - 1, (k + int(_t * 0.15)) % 3)
			var px := -5.0 + k * 4.6 + 1.2 * sin(_t * 0.5 + k * 2.0)
			crowd.person("w", t * Vector3(px, 0.05 + lv * 2.0 + (0.98 if lv >= 0 else 0.0), 0.35), yaw + PI * 0.5, sin(_t * 4.0 + k) * 0.5, 1.4 + 0.5 * sin(_t * 8.0 + k * 2.3))
	# people and things on the ground
	for k in 2:
		crowd.person("w", t * Vector3(-3.0 + k * 3.4 + sin(_t * 0.4 + k) * 1.2, 0.03, 3.2 + k * 1.2), yaw + sin(_t * 0.3 + k * 2.0) * 1.5, sin(_t * 5.0 + k) * 0.6, 0.9 + 0.6 * sin(_t * 3.0 + k))
	crowd.add("toolbox", t * Transform3D(Basis(Vector3.UP, 0.3), Vector3(-2.6, 0.03, 6.4)))
	crowd.add("portacabin", t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-6.7, 0.03, 1.9)))
	if p < 0.955:
		mach.tower(crane_at, TOWER, up if p < 0.9 else 1.0 - smoothstep(0.9, 0.955, p) * 0.98, hook)


## The way of a load on the hook: up, across, down.
static func _swing(a: Vector3, b: Vector3, u: float, high: float) -> Vector3:
	var m := smoothstep(0.18, 0.82, u)
	var p := a.lerp(b, m)
	var lift := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.7, 1.0, u))
	p.y = lerpf(lerpf(a.y, b.y, m), high, lift)
	return p


func _slings(hook: Vector3, at: Vector3, b: Basis, half: float) -> void:
	for s in [-1.0, 1.0]:
		mach.cable(hook, at + b * Vector3(0, 0, s * half))


## A garage being torn down: the walls come down from the top, a breaker works, the rubble is carted away.
func _demo_site(key: String, st: Dictionary, t: Transform3D, p: float) -> void:
	var down := clampf(p / 0.66, 0.0, 1.0)
	var cut := lerpf(8.8, 0.1, down)
	if down < 1.0:
		_shell(key, "garage_%d" % int(st["type"]), t, cut)
		for k in 4:                                          # dust where it breaks
			var u := fposmod(_t * 0.7 + k * 0.25, 1.0)
			var s := 1.6 + u * 3.6
			crowd.add("puff", Transform3D(Basis.from_scale(Vector3(s, s, s)), t * Vector3(-6.0 + 4.0 * k + sin(_t + k), cut + u * 1.6, -3.5)), Color(0.78, 0.72, 0.64, 0.34 * (1.0 - u) * minf(1.0, p * 12.0)))
	elif shells.has(key):
		shells[key].visible = false
	var left := 1.0 - clampf((p - 0.70) / 0.30, 0.0, 1.0)
	if left > 0.0:
		box("slab", t * Vector3(-7.4 + 7.4 * left, 0.04, -4.1), Vector3(maxf(14.8 * left, 0.05), 0.12, 7.0), t.basis.get_euler().y)
	for k in 9:
		var x := -6.4 + k * 1.6
		var g := clampf(down * 1.6 - 0.1 * (k % 3), 0.0, 1.0) * clampf(left * 9.0 - k, 0.0, 1.0)
		if g > 0.02:
			crowd.add("pile_rubble", t * Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3(1.5, 1.7 * g, 1.7)), Vector3(x, 0.05, -4.4 + 1.5 * (k % 3))))
	var bx := lerpf(4.5, -4.0, smoothstep(0.0, 0.9, down))
	if p < 0.95:
		mach.excavator(t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(bx, 0.03, 3.4)), Machines.breaking(_t, 0.0, 1.0 - down) if p < 0.68 else Machines.digging(_t, 0.6), "ex_hammer" if p < 0.68 else "ex_bucket")
	if p > 0.35:
		mach.lorry(t * Transform3D(Basis(Vector3.UP, PI), Vector3(-4.2 if bx > 0.0 else 4.0, 0.03, 6.7)), "load_rubble" if p > 0.75 else "")


# ------------------------------------------------------------------ houses
func _houses(bare: Dictionary) -> void:
	var alive := {}
	for b in sim.buildings:
		if b.removed or b.kind != "house" or b.build_t <= 0.0:
			continue
		var key := "h%d_%d" % [b.x, b.y]
		alive[key] = true
		bare[b.y * COLS + b.x] = 0.8
		var p := 1.0 - clampf(b.build_t / maxf(b.build_dur, 0.01), 0.0, 1.0)
		var t := Transform3D(Basis(Vector3.UP, W3.face(side_of(b.x, b.y, 1))), Buildings3D.middle(b))
		spots[key] = [t.origin + Vector3(0, 8.6, 0), {"house": true, "p": p}]
		_house_site(key, b, t, p)
	for k in shells.keys():
		if String(k).begins_with("h") and not alive.has(k):
			shells[k].queue_free()
			shells.erase(k)


func _house_site(key: String, b, t: Transform3D, p: float) -> void:
	var yaw := t.basis.get_euler().y
	_fence(t, 3.95, p > 0.95)
	if p < 0.16:
		mach.excavator(t * Transform3D(Basis(Vector3.UP, PI * 0.75), Vector3(1.2, 0, 1.0)), Machines.digging(_t, 0.7))
	var s := clampf((p - 0.10) / 0.12, 0.0, 1.0)
	if s > 0.0:
		box("slab", t * Vector3(-2.8 + 2.8 * s, 0.05, -0.4), Vector3(maxf(5.6 * s, 0.05), 0.16, 4.6), yaw)
	var lift := (p - 0.22) / 0.25 * 5.0
	if lift > 0.0 and p < 0.95:
		for k in 5:
			var u := clampf(lift - k, 0.0, 1.0)
			if u <= 0.0:
				continue
			var drop := Vector3(0, (1.0 - smoothstep(0.0, 1.0, u)) * 3.0, 0)          # the pieces come from the hook of the mobile crane
			for part in (["col%da" % k, "col%db" % k, "beam%d" % k] if k < 4 else ["top"]):
				crowd.add("frame1_" + part, t * Transform3D(Basis(), Vector3(0, 0.03, 0) + drop))
	var w := clampf((p - 0.45) / 0.45, 0.0, 1.0)
	if w > 0.0:
		_shell(key, "house_%s_%d" % [theme, Buildings3D.variant(b)], t, lerpf(0.1, 9.5, w))
	if p > 0.4 and p < 0.93:
		var rows := clampi(int(ceilf((p - 0.4) / 0.1)), 1, 3)
		for r in rows:
			for k in 3:
				crowd.add("scaffold", t * Transform3D(Basis(), Vector3(-2.0 + k * 2.0, 0.05 + r * 2.0, 2.95)))
		crowd.person("w", t * Vector3(1.6 * sin(_t * 0.5), 1.03 + 2.0 * (rows - 1), 2.95), yaw + PI * 0.5, sin(_t * 4.0) * 0.5, 1.5 + 0.5 * sin(_t * 8.0))
	if p < 0.9:
		crowd.add("pile_dirt", t * Transform3D(Basis.from_scale(Vector3(0.9, 1.0, 0.8)), Vector3(-2.9, 0, 2.6)))
		crowd.add("pallet_bricks", t * Transform3D(Basis(Vector3.UP, 0.3), Vector3(3.0, 0.03, 2.9)))
	crowd.person("w", t * Vector3(2.4, 0.03, 1.6 + 0.8 * sin(_t * 0.4)), yaw + 1.0 + sin(_t * 0.5), sin(_t * 5.0) * 0.4, 0.9 + 0.5 * sin(_t * 4.0))


# ------------------------------------------------------------------ fitters: signals, roundabouts, cameras, stations, trams
func _fixture(f: Dictionary, bare: Dictionary) -> void:
	var c: int = int(f["c"])
	var i: int = int(f["y"]) * COLS + int(f["x"])
	var at := W3.cell(i)
	if c <= 2:
		var p: float = clampf(float(f["t"]) / float(f["dur"]), 0.0, 1.0)
		for q in [Vector3(-1.7, 0.05, 1.7), Vector3(1.7, 0.05, 1.7), Vector3(-1.7, 0.05, -1.7), Vector3(1.7, 0.05, -1.7)]:
			_cone(at + q)
		crowd.add("workcar", _on(sim.center(i) + Vector2(2, 9), 0.0))
		if c == 2:
			crowd.add("island", Transform3D(Basis.from_scale(Vector3(0.78 * p + 0.02, p * p + 0.02, 0.78 * p + 0.02)), at + Vector3(0, 0.02, 0)))
		else:
			for d in 4:
				var n: int = sim.step_cell(i, d)
				if n < 0 or sim.road[n] == 0:
					continue
				var fw := W3.dir3(d)
				var rt := Vector3(fw.z, 0, -fw.x)
				var rise := smoothstep(0.1 + 0.12 * d, 0.45 + 0.12 * d, p)
				crowd.add("signal", Transform3D(Basis(Vector3.UP, atan2(fw.x, fw.z)) * Basis(Vector3(1, 0, 0), -(1.0 - rise) * PI * 0.48), at + fw * 3.72 + rt * 3.72 + Vector3(0, 0.17, 0)))
		crowd.person("w", at + Vector3(0.9, 0.05, -0.4), 0.6, 0.0, 1.4 + 0.5 * sin(_t * 8.0))
		crowd.person("w", at + Vector3(-1.0, 0.05, -0.8), 2.4, 0.0, 1.1 + 0.4 * sin(_t * 6.0))
		return
	var gone: bool = f.has("gone")
	var p := 1.0 if gone else Show.progress(f)
	var hook = null
	if not gone and p < 0.0 and c != Show.TRAM and c != Show.TRAM_OFF:
		for q in [Vector3(-3.5, 0.05, 3.5), Vector3(3.5, 0.05, 3.5), Vector3(-3.5, 0.05, -3.5), Vector3(3.5, 0.05, -3.5)]:
			_cone(at + q)
	var crew: Array = Show.CREW[c]
	var cars_at: Array = []
	for n in crew.size():
		var v: Array = Show._vehicle(f, n)
		cars_at.append(_on(v[0], v[1]))
	if not gone and p >= 0.0:
		match c:
			Show.RADAR, Show.RADAR_OFF:
				var h := p if c == Show.RADAR else 1.0 - p
				var s: Array = Rails3D.camera_place(sim, i)
				var rise := smoothstep(0.1, 0.6, h)
				crowd.add("speedcam", Transform3D(Basis(Vector3.UP, s[1]) * Basis(Vector3(0, 0, 1), (1.0 - rise) * PI * 0.48), s[0]))
				for k in 2:
					crowd.person("w", s[0] + Vector3(-1.0 + k * 2.0, 0, 0.7), PI * (1.0 - k), 0.0, 1.5 + 0.4 * sin(_t * 8.0 + k))
			Show.STOP:
				hook = _station(i, at, int(f.get("side", 2)), p, cars_at[1].origin, bare)
			Show.STOP_OFF:
				hook = _station(i, at, int(f.get("side", 2)), 1.0 - p, cars_at[1].origin, bare)
				if p > 0.5 and p < 0.95:
					_rubble(at, i, 8, 2)
	if c == Show.TRAM or c == Show.TRAM_OFF:
		hook = _tram(f, p, gone, cars_at[1])
	for n in crew.size():
		var t: Transform3D = cars_at[n]
		match str(crew[n][0]):
			"pickup":
				crowd.add("workcar", t)
			"crane":
				mach.crane(t, hook)
			"loader":
				crowd.add("lowloader", t)
			"flat_steel":
				mach.lorry(t, "load_steel" if p < 0.35 else "")
			_:
				mach.lorry(t, "load_rubble" if p > 0.6 else "")


## A station going up: earth, platform, posts, then the roof from the hook.
func _station(i: int, at: Vector3, d: int, p: float, lorry: Vector3, bare: Dictionary):
	bare[i] = 1.0
	if d < 0:
		d = 2
	var t := Transform3D(Basis(Vector3.UP, W3.face(d)), at)
	var g := clampf(p / 0.35, 0.0, 1.0)
	if g > 0.0:
		box("slab", t * Vector3(-3.95 + 3.95 * g, 0.02, -1.1), Vector3(maxf(7.9 * g, 0.05), 0.2, 5.6), t.basis.get_euler().y)
		crowd.add("platform", t * Transform3D(Basis.from_scale(Vector3(1.03 * g + 0.01, 1.0, 2.1)), Vector3(-3.95 + 3.95 * g, 0, 3.2)))
	for k in 2:
		crowd.person("w", t * Vector3(-2.0 + k * 3.6, 0.15, 0.4), t.basis.get_euler().y + k * 2.0, 0.0, 1.2 + 0.5 * sin(_t * 7.0 + k))
	if p > 0.42:
		var u := clampf((p - 0.42) / 0.45, 0.0, 1.0)
		var goal := t * Vector3(-0.6, 0.29, 2.5)
		var a := lorry + Vector3(0, 1.3, 0)
		var s := _swing(a, goal, u, 5.0)
		crowd.add("shelter", Transform3D(t.basis, s))
		if u > 0.98:
			crowd.add("stop_sign", t * Transform3D(Basis(), Vector3(3.2, 0.28, 3.0)))
			return null
		return s + Vector3(0, 3.4, 0)
	return null


func _tram(f: Dictionary, p: float, gone: bool, lorry: Transform3D):
	var on_lorry: bool = int(f["c"]) == Show.TRAM
	var parts: Array = Show._pieces(f, p)
	if p < 0.0:
		parts = [0.0, 0.0, 0.0] if on_lorry else [1.0, 1.0, 1.0]
	elif gone:
		parts = [1.0, 1.0, 1.0] if on_lorry else [0.0, 0.0, 0.0]
	if not crowd._mm.has("tram_a"):
		for n in ["tram_a", "tram_b", "tram_c"]:
			var ps: Array = [n, n + "_w"]
			if n == "tram_b":
				ps.append("pantograph")
			crowd.have(n, Models.union(ps))
	var secs: Array = f.get("secs", [])
	var hook = null
	for k in 3:
		var q: float = parts[k]
		var bed := lorry * Transform3D(Basis(), Vector3([1.3, -4.4, -10.2][k] - 1.6, 0.9, 0))
		var n: String = ["tram_a", "tram_b", "tram_c"][k]
		if q <= 0.0:
			crowd.add(n, bed)
		elif secs.size() == 3:
			var goal := Transform3D(Basis(Vector3.UP, W3.yaw(secs[k][1])), W3.p(secs[k][0], 0.075))
			if q >= 1.0:
				if p >= 0.0 and not gone:
					crowd.add(n, goal)
			else:
				var at := _swing(bed.origin, goal.origin, q, 4.2)
				var yaw := lerp_angle(bed.basis.get_euler().y, goal.basis.get_euler().y, smoothstep(0.2, 0.8, q))
				crowd.add(n, Transform3D(Basis(Vector3.UP, yaw), at))
				hook = at + Vector3(0, 5.0, 0)
				for s in [-1.0, 1.0]:
					mach.cable(hook, at + Basis(Vector3.UP, yaw) * Vector3(s * 1.7, 3.2, 0))
	return hook
