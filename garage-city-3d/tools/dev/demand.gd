extends SceneTree
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
func _init() -> void:
	for k in range(1, 31):
		var s: Dictionary = D.stage_by_id(k)
		var line := "Stage %d dur %d:" % [s["id"], s["duration"]]
		for frac in [0.6, 0.7, 0.8, 1.0]:
			var tot := 0.0
			for sd in 5:
				var st: Dictionary = s.duplicate(true)
				st["max_angry"] = 9999
				st["max_acc"] = 9999
				st["max_cars"] = 9999
				st["goal"] = 0
				st["duration"] = 0 if false else s["duration"]
				var sim = Sim.new()
				sim.setup(st, 300 + sd)
				var t := 0.0
				while t < s["duration"] * frac:
					sim.update(0.1)
					t += 0.1
					if sim.over: break
				tot += sim.req_count
			line += "  %d%%=%d" % [int(frac * 100), int(tot / 5.0)]
		print(line)
	quit()
