extends SceneTree
## The road planner: how a stroke of the finger becomes a plan. godot --headless --path . -s tools/tests/plan_test.gd
const D = preload("res://scripts/core/data.gd")
const Sim = preload("res://scripts/core/sim.gd")
const Construction = preload("res://scripts/game/construction.gd")
const Planner = preload("res://scripts/game/planner.gd")
var fails := 0
var sim
var cr
var pl


func check(name: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1


## An empty 30x16 meadow to draw on.
func _fresh() -> void:
	sim = Sim.new()
	sim.setup(D.stage_by_id(30).duplicate(true), 3)
	for i in sim.NCELLS:
		sim.road[i] = 0
		sim.ctrl[i] = 0
		sim.base_ctrl[i] = 0
		sim.fixed[i] = 0
		sim.bld[i] = -1
		sim.terrain[i] = 0
	sim.net_ver += 1
	sim.money = 5000
	sim.free.clear()
	cr = Construction.new()
	cr.setup(sim)
	for i in sim.NCELLS:
		cr.cleared[i] = true             # no trees in the way
	pl = Planner.new()
	pl.setup(sim, cr)


func _c(x: int, y: int) -> Vector2:
	return Vector2(x + 0.5, y + 0.5) * float(D.CELL)


func _line(a: Vector2, b: Vector2) -> void:
	for k in 21:
		pl.move(a.lerp(b, float(k) / 20.0))


func _has(cells: Array) -> bool:
	for c in cells:
		if not cr.plan_has(c.x, c.y):
			return false
	return true


func _init() -> void:
	(load("res://scripts/core/levels.gd") as GDScript).set("test_full_area", true)
	_fresh()
	pl.begin("road", Vector2i(5, 5))
	_line(_c(5, 5), _c(10, 5))
	check("a straight stroke plans every tile", cr.plan.size() == 6)
	_line(_c(10, 5), _c(7, 5))
	check("going back shortens it", cr.plan.size() == 3 and not cr.plan_has(8, 5))
	_line(_c(7, 5), _c(7, 8))
	check("and it goes on from there", cr.plan.size() == 6 and _has([Vector2i(7, 8)]))
	check("the stroke changed the plan", pl.end() and pl.can_undo())
	pl.begin("road", Vector2i(12, 5))
	pl.move(_c(14, 5))
	pl.end()
	check("a second stroke adds to it, skipped tiles are filled in", cr.plan.size() == 9)
	pl.undo()
	check("undo takes the second stroke back", cr.plan.size() == 6 and not cr.plan_has(13, 5))
	pl.undo()
	check("undo takes the first one back", cr.plan.is_empty() and not pl.can_undo())
	pl.begin("road", Vector2i(5, 5))
	pl.end()
	pl.begin("road", Vector2i(5, 5))
	pl.end()
	check("a tap plans a tile, a second tap takes it out", cr.plan.is_empty())
	# jitter along the edge between two rows
	pl.reset()
	cr.plan_clear()
	pl.begin("road", Vector2i(5, 5))
	for k in 60:
		pl.move(Vector2(5.5 + float(k) / 10.0, 5.97 + (0.08 if k % 2 == 0 else -0.08)) * float(D.CELL))
	pl.end()
	var rows := {}
	for e in cr.plan:
		rows[int(e["y"])] = true
	check("a shaky finger between two rows draws one straight road", rows.size() == 1 and cr.plan.size() >= 6)
	# a building in the way
	_fresh()
	sim._place_garage(0, 9, 4)
	var g = sim.garage_at_cell(9, 4)
	pl.begin("road", Vector2i(5, 5))
	pl.move(_c(14, 5))
	pl.end()
	var hit := false
	for e in cr.plan:
		hit = hit or sim.bld[sim.idx(int(e["x"]), int(e["y"]))] >= 0
	check("the road goes around a building", not hit and _has([Vector2i(5, 5), Vector2i(14, 5)]) and cr.plan.size() <= 15)
	pl.reset()
	cr.plan_clear()
	pl.begin("road", Vector2i(5, 9))
	pl.move(_c(g.x, g.y))
	pl.end()
	check("dragging onto a building leads up to its side", _touches(g) and not cr.plan.is_empty())
	check("the plan knows what it will connect", pl.joins().has(g))
	pl.reset()
	cr.plan_clear()
	pl.begin("road", Vector2i(g.x, g.y))
	_line(_c(g.x, g.y), _c(5, 4))
	pl.end()
	check("a stroke can start on a building", _touches(g) and _has([Vector2i(5, 4)]))
	# water
	_fresh()
	for y in range(2, 14):
		for x in range(9, 12):
			sim.terrain[sim.idx(x, y)] = 1
	pl.begin("road", Vector2i(6, 6))
	_line(_c(6, 6), _c(14, 6))
	pl.end()
	var br := 0
	for e in cr.plan:
		br += int(bool(e.get("bridge", false)))
	check("water is crossed with a bridge", br == 3 and cr.plan.size() == 9)
	check("a bridge plan is priced as bridges", cr.plan_total() == 3 * int(D.TOOL_INFO["bridge"]["cost"]) + 6 * 2)
	check("planned bridge tiles know their direction", cr.bridge_dir(10, 6) == 0)
	pl.reset()
	cr.plan_clear()
	pl.begin("road", Vector2i(7, 6))
	_line(_c(7, 6), _c(10, 6))
	_line(_c(10, 6), _c(10, 9))
	_line(_c(10, 9), _c(14, 9))
	pl.end()
	var bent := false
	for e in cr.plan:
		if bool(e.get("bridge", false)):
			var x: int = int(e["x"])
			var y: int = int(e["y"])
			bent = bent or cr.plan_has(x, y - 1) or cr.plan_has(x, y + 1)
	check("bridges never bend", not bent and _has([Vector2i(14, 9)]) and cr.plan.size() < 16)
	pl.reset()
	cr.plan_clear()
	pl.bridges = false
	pl.begin("road", Vector2i(7, 6))
	_line(_c(7, 6), _c(10, 6))
	check("without the bridge tool the shore is the end", cr.plan.size() == 2 and pl.error == "err.water")
	pl.end()
	# money and building it
	cr.plan_clear()
	pl.reset()
	pl.bridges = true
	pl.begin("road", Vector2i(6, 6))
	_line(_c(6, 6), _c(14, 6))
	pl.end()
	var due: int = cr.plan_total()
	sim.money = due - 1
	check("not enough money: nothing is built", cr.confirm() == "err.money" and cr.plan.size() == 9)
	sim.money = due
	check("enough money: the crew takes roads and bridges in one go", cr.confirm() == "" and sim.money == 0 and cr.jobs.size() == 1)
	for k in 2000:
		cr.update(0.05)
	var done := true
	for x in range(6, 15):
		done = done and sim.road[sim.idx(x, 6)] == 1 and (sim.ctrl[sim.idx(x, 6)] == 3) == (x >= 9 and x <= 11)
	check("road and bridge are finished", done and not cr.busy())
	# speed of the path search on the whole map
	var t0 := Time.get_ticks_usec()
	pl.begin("road", Vector2i(4, 14))
	for k in 20:
		pl.route(Vector2i(4, 14), [Vector2i(34, 4)])
	pl.cancel()
	var ms := float(Time.get_ticks_usec() - t0) / 20000.0
	print("longest route: %.1f ms" % ms)
	print("fails: ", fails)
	quit(fails)


func _touches(b) -> bool:
	for q in Planner.around(b.x, b.y, b.w, b.h):
		if cr.plan_has(q.x, q.y):
			return true
	return false
