extends SceneTree
## Random-input soak test for the simulation (catches script errors / invalid states).
## godot --headless --path . -s tools/tests/fuzz.gd [-- <stage ids>]     (several processes can share the list)
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
func _init() -> void:
	var tools := ["road", "road", "road", "avenue", "signal", "round", "bridge", "oneway", "erase", "bay", "turbo", "radar", "rail", "rail", "stop", "stop", "tram", "g0", "g1", "g2", "g3", "g4", "g5"]
	var ids := [1, 5, 8, 13, 16, 19, 21, 24, 27, 30, 0, -1]
	if not OS.get_cmdline_user_args().is_empty():
		ids = Array(OS.get_cmdline_user_args()).map(func(a): return int(a))
	for id in ids:
		var errs := 0
		for sd in 3:
			var st: Dictionary = D.stage_by_id(id).duplicate(true)
			st["max_angry"] = 99999
			st["max_acc"] = 99999
			st["max_cars"] = 99999
			st["goal"] = 0
			st["duration"] = 0
			st["perks"] = true
			var sim = Sim.new()
			sim.setup(st, 900 + sd)
			var rng := RandomNumberGenerator.new()
			rng.seed = sd + id * 31
			var t := 0.0
			while t < 240.0:
				sim.money = maxi(sim.money, 300)
				if not sim.perk_choices.is_empty():
					sim.apply_perk(sim.perk_choices[rng.randi() % sim.perk_choices.size()])
				for k in 3:
					var tl: String = tools[rng.randi() % tools.size()]
					# bias roads into lines so networks actually form
					var x := rng.randi_range(0, D.COLS - 1)
					var y := rng.randi_range(0, D.ROWS - 1)
					if tl == "road" or tl == "avenue" or tl == "rail":
						var n := rng.randi_range(2, 8)
						var horiz := rng.randf() < 0.5
						for q in n:
							sim.build(tl, clampi(x + (q if horiz else 0), 0, D.COLS - 1), clampi(y + (0 if horiz else q), 0, D.ROWS - 1))
					elif tl == "oneway":
						sim.set_oneway(x, y, rng.randi_range(-1, 3))
					else:
						sim.build(tl, x, y)
				for q in 5:
					sim.update(0.1)
				t += 0.5
				# invariants
				for c in sim.cars:
					if c.cur < 0 or c.cur >= sim.NCELLS:
						errs += 1
						print("bad car cell")
				for i in sim.slot_car.size():
					var c = sim.slot_car[i]
					if c != null and not sim.cars.has(c):
						errs += 1
						if errs < 5: print("orphan slot at ", i, " t=", t)
		print("fuzz stage ", id, " invariant errors: ", errs)
	quit()
