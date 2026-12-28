extends RefCounted
## Puts a tram line with two stations into a test town: the longest free row, with a bend at its end.

func step(sim) -> void:
	if sim.tram.trams.size() > 0 or sim.rail.count(1) > 0:
		return
	sim.money = 100000
	var best: Array = []
	var a: Rect2i = sim.area
	for y in range(a.position.y + 2, a.end.y - 2):
		var run: Array = []
		for x in range(a.position.x + 1, a.end.x):
			if x < a.end.x - 1 and sim.rail_problem(x, y) == "" and not _near(sim, x, y):
				run.append(Vector2i(x, y))
			else:
				if run.size() > best.size():
					best = run.duplicate()
				run.clear()
	for p in best:
		sim.build("rail", p.x, p.y)
	var e: Vector2i = best[-1]
	for d in [-1, 1]:
		if sim.build("rail", e.x, e.y + d) == "":
			sim.build("rail", e.x, e.y + d * 2)
			sim.build("rail", e.x, e.y + d * 3)
			break
	var n := 0
	for k in [1, 2, best.size() - 3, best.size() - 4, best.size() / 2]:
		if n < 4:
			n += int(sim.build("stop", best[k].x, best[k].y + 1) == "")
	print("rails ", best.size(), " stops ", n, " tram ", sim.build("tram", best[3].x, best[3].y), " / ", sim.tram.trams.size())


func _near(sim, x: int, y: int) -> bool:
	return sim.bld[sim.idx(x, y + 1)] >= 0 if y + 1 < 22 else true
