extends SceneTree
## Prints an ASCII map of a level after the bot has played for N seconds: godot --headless -s tools/dev/dump.gd -- id seconds
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Bot = preload("res://tools/dev/bot.gd")
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var id := int(a[0])
	var secs := float(a[1]) if a.size() > 1 else 0.0
	var sim = Sim.new()
	sim.setup(D.stage_by_id(id).duplicate(true), 100)
	var bot = Bot.new(sim, 1.0)
	var t := 0.0
	var nb := 0.5
	while t < secs and not sim.over:
		sim.update(0.05)
		t += 0.05
		nb -= 0.05
		if nb <= 0.0:
			nb = 2.0
			bot.step()
	for y in sim.ROWS:
		var line := ""
		for x in sim.COLS:
			var i: int = sim.idx(x, y)
			var ch := "."
			if sim.terrain[i] == 1: ch = "~"
			elif sim.terrain[i] == 2: ch = "#"
			if sim.road[i] > 0:
				ch = "="
				if sim.oneway[i] > 0: ch = ">" if sim.oneway[i] == 1 else ("<" if sim.oneway[i] == 2 else ("v" if sim.oneway[i] == 3 else "^"))
				if sim.ctrl[i] == 3: ch = "B"
				elif sim.ctrl[i] == 1: ch = "S"
				elif sim.ctrl[i] == 2: ch = "O"
			if sim.bld[i] >= 0:
				var b = sim.buildings[sim.bld[i]]
				ch = "h" if b.kind == "house" else str(b.type)
			line += ch
		print(line)
	print("served=%d angry=%d acc=%d t=%d over=%s %s" % [sim.served, sim.angry, sim.accidents, int(sim.time), sim.over, sim.lose_reason])
	var bt = Bot.new(sim, 1.0)
	for h in sim.buildings:
		if h.kind != "house": continue
		var s := "house(%d,%d):" % [h.x, h.y]
		for ty in sim.types:
			s += " %d=%s" % [ty, str(bt._reachable(h, ty))]
		s += " doors=%d pend=%d" % [sim.doors_of(h).size(), h.pending.size()]
		print(s)
	quit()
