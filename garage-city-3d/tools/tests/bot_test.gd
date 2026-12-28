extends SceneTree
## Headless QA: godot --headless --path . -s tools/tests/bot_test.gd -- [stage|all] [skill] [seeds]

const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Bot = preload("res://tools/dev/bot.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var which := "all"
	var skill := 1.0
	var seeds := 3
	if args.size() > 0:
		which = args[0]
	if args.size() > 1:
		skill = float(args[1])
	if args.size() > 2:
		seeds = int(args[2])
	var ids: Array = []
	if which == "all":
		for k in range(1, 31):
			ids.append(k)
	else:
		ids.append(int(which))
	for id in ids:
		var wins := 0
		var line := ""
		var all_times: Array = []
		for sd in seeds:
			var r := _run(id, skill, 100 + sd)
			all_times.append(r["times"])
			if r["win"]:
				wins += 1
			line += "  [%s served=%d/%d acc=%d angry=%d money=%d t=%d %s *%d w=%.1f upset=%d amb=%s private=%d]" % ["WIN" if r["win"] else "LOSE", r["served"], r["goal"], r["acc"], r["angry"], r["money"], r["time"], r["reason"], r["stars"], r["wait"], r["upset"], r["amb"], r["trips"]]
		print("Stage %d skill %.1f: %d/%d wins%s" % [id, skill, wins, seeds, line])
		if OS.get_environment("CURVE") != "":
			var dur: float = float(D.stage_by_id(id)["duration"])
			var out := "   curve (dur %d): " % int(dur)
			for n in range(10, 200, 10):
				var ts: Array = []
				for tl in all_times:
					ts.append(tl[n - 1] if tl.size() >= n else 9999.0)
				ts.sort()
				out += " %d@%d" % [n, int(ts[ts.size() / 2])]
			print(out)
	quit()


func _run(id: int, skill: float, seed_val: int) -> Dictionary:
	var sim = Sim.new()
	var stage: Dictionary = D.stage_by_id(id).duplicate(true)
	if OS.get_environment("BIGGOAL") != "":
		stage["goal"] = 9999
	sim.setup(stage, seed_val)
	var bot = Bot.new(sim, skill)
	var t := 0.0
	var next_bot := 0.5
	var times: Array = []
	while not sim.over and t < 700.0:
		sim.update(0.05)
		if not sim.perk_choices.is_empty():
			sim.apply_perk(sim.perk_choices[0])
		while times.size() < sim.served:
			times.append(t)
		t += 0.05
		next_bot -= 0.05
		if next_bot <= 0.0:
			next_bot = 2.0
			if OS.get_environment("CHEAT") != "":
				sim.money = maxi(sim.money, int(OS.get_environment("CHEAT")))
			bot.step()
	return {
		"win": sim.win, "served": sim.served, "goal": sim.st["goal"], "acc": sim.accidents,
		"angry": sim.angry, "money": sim.money, "time": int(sim.time), "amb": "%d+%d/%d+%d" % [sim.amb.saved, sim.amb.missed, sim.fire.saved, sim.fire.missed], "trips": sim.commute.trips, "upset": sim.upset, "reason": sim.lose_reason, "times": times, "stars": sim.stars(), "wait": sim.avg_wait(),
	}
