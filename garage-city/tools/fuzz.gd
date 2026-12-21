extends SceneTree
## Random-input soak test for the simulation (catches script errors / invalid states).
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
func _init() -> void:
	var tools := ["road", "road", "road", "avenue", "signal", "round", "bridge", "erase", "bay", "turbo", "g0", "g1", "g2", "g3", "g4", "g5"]
	var ids := [1, 2, 3, 4, 5, 6, 0]
	for id in ids:
		var errs := 0
		for sd in 3:
			var st: Dictionary = D.stage_by_id(id).duplicate(true)
			st["max_angry"] = 99999
			st["max_acc"] = 99999
			st["max_cars"] = 99999
			st["goal"] = 0
			st["duration"] = 0
			var sim = Sim.new()
			sim.setup(st, 900 + sd)
			var rng := RandomNumberGenerator.new()
			rng.seed = sd + id * 31
			var t := 0.0
			while t < 240.0:
				sim.money = maxi(sim.money, 300)
				for k in 3:
					var tl: String = tools[rng.randi() % tools.size()]
					# bias roads into lines so networks actually form
					var x := rng.randi_range(0, 31)
					var y := rng.randi_range(0, 15)
					if tl == "road" or tl == "avenue":
						var n := rng.randi_range(2, 8)
						var horiz := rng.randf() < 0.5
						for q in n:
							sim.build(tl, clampi(x + (q if horiz else 0), 0, 31), clampi(y + (0 if horiz else q), 0, 15))
					else:
						sim.build(tl, x, y)
				for q in 5:
					sim.update(0.1)
				t += 0.5
				# invariants
				for c in sim.cars:
					if c.cur < 0 or c.cur >= 512:
						errs += 1
						print("bad car cell")
				for i in sim.slot_car.size():
					var c = sim.slot_car[i]
					if c != null and not sim.cars.has(c):
						errs += 1
						if errs < 5: print("orphan slot at ", i, " t=", t)
		print("fuzz stage ", id, " invariant errors: ", errs)
	quit()
