extends SceneTree
## Landmarks: xvfb-run godot --path . -s tools/shots/lm_shots.gd -- <outdir>   (STAGE env, default 18)
const Game = preload("res://scripts/game/game.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Save = preload("res://scripts/systems/save.gd")

var out := "/tmp"
var frame := 0
var host: Control
var game


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	Save.set_setting("lang", OS.get_environment("LANG_SET") if OS.get_environment("LANG_SET") != "" else "en")
	Ui.refresh_font()
	host = Control.new()
	host.theme = Ui.theme()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	game = Game.new()
	game.stage_id = int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 18
	host.add_child(game)


func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("saved ", n)


func _free_spot(sim, x: int, y: int) -> Vector2i:
	for r in 14:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var px: int = x + dx
				var py: int = y + dy
				if px < 2 or py < 2 or px > 28 or py > 12:
					continue
				var ok := true
				for yy in range(py - 1, py + 3):
					for xx in range(px - 1, px + 3):
						if sim.bld[sim.idx(xx, yy)] >= 0 or sim.road[sim.idx(xx, yy)] != 0 or sim.terrain[sim.idx(xx, yy)] != 0:
							ok = false
				if ok:
					return Vector2i(px, py)
	return Vector2i(-1, -1)


func _process(_d: float) -> bool:
	frame += 1
	var sim = game.sim
	if frame == 10:
		game._start_play()
		game.speed = 1
		game.zoom = 1.0
		game.pan = Vector2.ZERO
		var p1 := _free_spot(sim, 6, 6)
		var d = sim._add_landmark("depot", p1.x, p1.y)
		var p2 := _free_spot(sim, 22, 8)
		var c = sim._add_landmark("clinic", p2.x, p2.y, 1)
		print("depot ", p1, " clinic ", p2)
		# street next to the depot is refused, avenue ok; road next to locked clinic is refused
		print("depot street: ", sim.plan_cell(p1.x - 1, p1.y, 1), " avenue: ", sim.plan_cell(p1.x - 1, p1.y, 2))
		print("clinic road: ", sim.plan_cell(p2.x - 1, p2.y, 1))
	if frame == 40:
		_snap("lm1")
	if frame == 41:
		# build the fuel garage next to the clinic to unlock it
		for b in sim.buildings:
			if b.kind == "landmark" and b.lm == "clinic":
				var g = sim._add_garage(1, b.x + 3, b.y)
		sim._update_landmarks(0.1)
		for b in sim.buildings:
			if b.kind == "landmark" and b.lm == "clinic":
				print("clinic unlocked: ", b.unlocked, " road: ", sim.plan_cell(b.x - 1, b.y, 1))
	if frame == 70:
		_snap("lm2")
		quit()
	return false
