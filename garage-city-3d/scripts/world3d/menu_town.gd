extends Node3D
## The living town behind the menus: a town that was played before (assets/3d/towns, made by tools/dev3d/make_pics3d.gd), with cars,
## people and the time of day running on. Nobody can lose here. While a stage is played it is taken out of the tree.

const Town3D = preload("res://scripts/world3d/town3d.gd")
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const Save = preload("res://scripts/systems/save.gd")
const Lv = preload("res://scripts/core/levels.gd")
const Replay = preload("res://scripts/game/replay.gd")
const STAGES := [6, 11, 17, 23, 29]            # one town for every region
const SEED := 7
const DAY := 260.0                             # seconds from morning to night and back

var town := Town3D.new()
var sim
var t := 0.0
var side := 1.0                                # where the free half of the picture is: 1 right, -1 left, 0 middle
var _side := 1.0


## The stage without anything that could end or disturb it.
static func quiet(id: int) -> Dictionary:
	var st: Dictionary = D.stage_by_id(id).duplicate(true)
	st["weather"] = "clear"
	st["events"] = false
	st["power_cut"] = false
	st["duration"] = 0
	st["goal"] = 0
	st["max_angry"] = 1000000
	st["max_acc"] = 1000000
	st["perks"] = false
	st["amb"] = false
	st["fire"] = false
	return st


func _ready() -> void:
	var r: int = clampi(Lv.region_of(clampi(Save.reached(), 1, Lv.LEVEL_COUNT)), 0, STAGES.size() - 1)
	sim = make(STAGES[r])
	for k in 160:                              # the first cars are already on their way
		sim.money = 0
		sim.update(0.12)
	add_child(town)
	town.hour = 9.0
	town.setup(sim)
	town.ground.show_edge(0.0)
	town.rig.auto_tilt = false
	_look()
	town.rig.snap()


static func path(id: int) -> String:
	return "res://assets/3d/towns/town%d.res" % id


static func make(id: int):
	var s = Sim.new()
	s.setup(quiet(id), SEED)
	if ResourceLoader.exists(path(id)):
		var note: Dictionary = (load(path(id)) as Resource).get_meta("note")
		for e in note["more"]:
			if e[0] == "house":
				s._add_house(e[1], e[2]).build_t = 0.0
			else:
				s._add_garage(e[3], e[1], e[2])
		for g in Replay.GRIDS:
			s.set(g, note[g].duplicate())
		for k in mini(note["b"].size(), s.buildings.size()):
			for f in Replay.FLAGS.size():
				s.buildings[k].set(Replay.FLAGS[f], note["b"][k][f])
		s.net_ver += 1
		s.tram.refresh(s)
		for i in s.NCELLS:
			if s.rail[i] > 0 and s.tram.trams.is_empty():
				s.tram.add(s, i)
	s._grow_t = 1.0e12                        # nobody new moves in
	return s


## Back in the tree: the weather and the quality are settings of the whole program, the stage has changed them.
func awake() -> void:
	town.env.take_over()
	town.set_quality()
	town.rig.cam.make_current()


func _look() -> void:
	var rig = town.rig
	var u := t * 0.035
	rig.yaw = 0.35 + 0.55 * sin(u)
	rig.dist = rig.far * (0.42 + 0.06 * sin(u * 1.7))
	rig.pitch = 0.5 + 0.08 * sin(u * 1.3 + 1.0)
	var c: Vector2 = rig.field.get_center()
	rig.focus = Vector3(c.x + rig.field.size.x * 0.10 * sin(u * 0.8), 0, c.y + rig.field.size.y * 0.06 * cos(u))
	rig.cam.h_offset = -rig.s_dist * 0.17 * _side


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	t += delta
	_side = lerpf(_side, side, 1.0 - exp(-delta * 3.0))
	sim.money = 0
	sim.over = false
	sim.time = fposmod(sim.time, 3600.0)
	sim.update(delta * 0.75)
	var u := 0.5 - 0.5 * cos(t / DAY * TAU)
	town.hour = 8.5 + 13.5 * u
	_look()
	town.refresh(delta, delta * 0.75)
