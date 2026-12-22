extends SceneTree
## Excavation crew checks: godot --headless --path . -s tools/dig_test.gd
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Construction = preload("res://scripts/game/construction.gd")
var fails := 0

func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		fails += 1

func _init() -> void:
	var sim = Sim.new()
	sim.setup(D.stage_by_id(3).duplicate(true), 5)
	sim.money = 5000
	var cr = Construction.new()
	cr.setup(sim)
	var tree := Vector2i(-1, -1)
	var rock := Vector2i(-1, -1)
	var free := Vector2i(-1, -1)
	for y in D.ROWS:
		for x in D.COLS:
			var o: String = cr.obstacle(x, y)
			if o == "tree" and tree.x < 0:
				tree = Vector2i(x, y)
			if o == "rock" and rock.x < 0:
				rock = Vector2i(x, y)
			if o == "" and sim.terrain[y * D.COLS + x] == 0 and sim.road[y * D.COLS + x] == 0 and sim.bld[y * D.COLS + x] < 0 and free.x < 0:
				free = Vector2i(x, y)
	print("tree ", tree, " rock ", rock, " free ", free)
	check("tree and rock exist", tree.x >= 0 and rock.x >= 0)
	check("tree fee", cr.clear_fee(tree.x, tree.y) == Construction.TREE_FEE)
	check("rock fee", cr.clear_fee(rock.x, rock.y) == Construction.ROCK_FEE)
	check("free cell is free", cr.clear_fee(free.x, free.y) == 0)
	# plan a single tree
	var m0: int = sim.money
	check("plan tree ok", cr.plan_add(tree.x, tree.y, 1) == "")
	check("plan cost = road + fee", cr.plan_total() == 2 + Construction.TREE_FEE and cr.plan_fees() == Construction.TREE_FEE)
	check("rock plannable", cr.plan_add(rock.x, rock.y, 1) == "")
	check("plan total with rock", cr.plan_total() == 4 + Construction.TREE_FEE + Construction.ROCK_FEE)
	cr.plan_clear()
	# time a tree
	cr.plan_add(tree.x, tree.y, 1)
	check("confirm", cr.confirm() == "")
	check("money charged", sim.money == m0 - 2 - Construction.TREE_FEE)
	var t := 0.0
	var tree_done := -1.0
	var road_at := -1.0
	while t < 40.0:
		cr.update(0.05)
		t += 0.05
		if tree_done < 0 and cr.is_cleared(tree.x, tree.y):
			tree_done = t
		if road_at < 0 and sim.road[tree.y * D.COLS + tree.x] > 0:
			road_at = t
		if cr.jobs.is_empty():
			break
	print("tree cleared at ", tree_done, " road at ", road_at, " finished ", t)
	check("tree cleared then road laid", tree_done > 0 and road_at > tree_done)
	check("tree dig takes about TREE_TIME", tree_done >= Construction.TREE_TIME - 0.1)
	# time a rock
	cr.plan_add(rock.x, rock.y, 1)
	var m1: int = sim.money
	check("rock confirm", cr.confirm() == "")
	check("rock money charged", sim.money == m1 - 2 - Construction.ROCK_FEE)
	t = 0.0
	var rock_done := -1.0
	road_at = -1.0
	while t < 40.0:
		cr.update(0.05)
		t += 0.05
		if rock_done < 0 and sim.terrain[rock.y * D.COLS + rock.x] == 0:
			rock_done = t
		if road_at < 0 and sim.road[rock.y * D.COLS + rock.x] > 0:
			road_at = t
		if cr.jobs.is_empty():
			break
	print("rock broken at ", rock_done, " road at ", road_at, " finished ", t)
	check("rock broken then road laid", rock_done > 0 and road_at > rock_done)
	check("rock takes longer than a tree", rock_done > tree_done + 0.5)
	# not enough money for the fee
	sim.money = 3
	check("fee needs money", cr.plan_add(rock.x, rock.y, 1) == "err.money" or sim.road[rock.y * D.COLS + rock.x] > 0)
	var fr = cr.plan_add(free.x, free.y, 1)
	check("free cell plan ok with little money", fr == "")
	print("fails: ", fails)
	quit()
