extends SceneTree
const Sim = preload("res://scripts/sim.gd")
const D = preload("res://scripts/data.gd")
const Bot = preload("res://tools/bot.gd")
func _init() -> void:
	var id := int(OS.get_environment("STAGE"))
	var sim = Sim.new()
	sim.setup(D.stage_by_id(id), 100)
	var bot = Bot.new(sim, 1.0)
	sim.crashed.connect(func(pos): 
		var ci := int(pos.x / 38) + int(pos.y / 38) * 32
		print("CRASH t=%.1f cell=(%d,%d) ctrl=%d nbrs=%d road=%d money=%d" % [sim.time, ci % 32, ci / 32, sim.ctrl[ci], sim.nbr_count(ci), sim.road[ci], sim.money]))
	sim.toast.connect(func(t): print("toast ", t))
	var t := 0.0
	var nb := 0.5
	while not sim.over and t < 200.0:
		sim.update(0.05)
		t += 0.05
		nb -= 0.05
		if nb <= 0.0:
			nb = 2.0
			bot.step()
	print("END ", sim.lose_reason, " served ", sim.served, " t ", sim.time)
	var pend := 0
	var nodoor := 0
	for b in sim.buildings:
		if b.removed: continue
		if b.kind == "house":
			pend += b.pending.size()
			if sim.doors_of(b).is_empty(): nodoor += 1
			print(" house (%d,%d) pending=%d doors=%d" % [b.x, b.y, b.pending.size(), sim.doors_of(b).size()])
		else:
			print(" garage type=%d (%d,%d) bays=%d used=%d inc=%d" % [b.type, b.x, b.y, b.bays, b.used(), b.incoming])
	var waiting := 0
	for c in sim.cars:
		if c.wait > 2.0: waiting += 1
	print(" cars=", sim.cars.size(), " waiting>2s=", waiting, " pending=", pend, " nodoor=", nodoor)
	quit()
