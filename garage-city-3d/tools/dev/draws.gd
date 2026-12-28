extends SceneTree
## Finds frames that ask too much of a phone: prints the most draw calls in ONE frame of every screen.
## A phone's graphics chip can stall for good on a frame with tens of thousands of them (that is what froze 1.8.0 on its
## first screen), so nothing may exceed LIMIT. Run windowed: godot --path . -s tools/dev/draws.gd [-- stage stage ...]
const Lv = preload("res://scripts/core/levels.gd")
const Save = preload("res://scripts/systems/save.gd")
const LIMIT := 3000
var main
var steps: Array = []
var i := -1
var left := 0
var most := 0
var bad := 0


func _init() -> void:
	Save.load_data()
	for s in Lv.LEVEL_COUNT:
		Save.set_stars(s + 1, 1)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	steps = [["menu", func(): pass], ["regions", func(): main.menu._show_world()]]
	for r in 5:
		steps.append(["stages of region %d" % (r + 1), func(): main.menu._show_levels(r)])
	steps.append(["help", func(): main.menu._show_help()])
	steps.append(["album", func(): main.menu._show_album()])
	steps.append(["postcards", func(): main.menu.content.get_child(-1)._open("cards")])
	steps.append(["paints", func(): main.menu.content.get_child(-1)._open("paints")])
	steps.append(["upgrades", func(): main.menu._show_skills()])
	var ids: Array = Array(OS.get_cmdline_user_args()).map(func(a): return int(a))
	for id in (ids if not ids.is_empty() else [1, 8, 18, 24, 30]):
		steps.append(["stage %d" % id, func(): main._start(id)])
		steps.append(["leave", func(): main._show_menu(id)])


func _process(_d: float) -> bool:
	most = maxi(most, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
	left -= 1
	if left > 0:
		return false
	if i >= 0:
		print("%-20s %6d draw calls in its worst frame%s" % [steps[i][0], most, "   TOO MANY" if most > LIMIT else ""])
		if most > LIMIT:
			bad += 1
	i += 1
	most = 0
	if i >= steps.size():
		print("draws: %s (%d screens over %d)" % ["PASS" if bad == 0 else "FAIL", bad, LIMIT])
		quit(1 if bad > 0 else 0)
		return true
	steps[i][1].call()
	left = 25
	return false
