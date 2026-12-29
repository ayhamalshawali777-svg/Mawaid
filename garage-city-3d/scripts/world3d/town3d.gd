extends Node3D
## The whole town in 3D: puts the parts together and keeps them in step with the rules (sim) and the building crews (build).

const W3 = preload("res://scripts/world3d/w3.gd")
const Env = preload("res://scripts/world3d/env.gd")
const Ground = preload("res://scripts/world3d/ground.gd")
const Roads = preload("res://scripts/world3d/roads.gd")
const Rails3D = preload("res://scripts/world3d/rails3d.gd")
const Nature3D = preload("res://scripts/world3d/nature3d.gd")
const Buildings3D = preload("res://scripts/world3d/buildings3d.gd")
const Cars3D = preload("res://scripts/world3d/cars3d.gd")
const Emergency3D = preload("res://scripts/world3d/emergency3d.gd")
const Life3D = preload("res://scripts/world3d/life3d.gd")
const Works3D = preload("res://scripts/world3d/works3d.gd")
const Rig = preload("res://scripts/world3d/rig.gd")
const Rays = preload("res://scripts/world3d/rays.gd")
const Save = preload("res://scripts/systems/save.gd")

var sim
var build
var theme := "meadow"
var env := Env.new()
var ground := Ground.new()
var roads := Roads.new()
var rails := Rails3D.new()
var nature := Nature3D.new()
var buildings := Buildings3D.new()
var cars := Cars3D.new()
var emergency := Emergency3D.new()
var life := Life3D.new()
var works := Works3D.new()
var rig := Rig.new()
var rays := Rays.new()           # the map of the town for the ray-traced reflections
var t := 0.0
var hour := -1.0                 # a fixed time of day (-1: the sim's clock)
var _hour_t := 0.0
var _lots_key := 0


func setup(s, b = null) -> void:
	sim = s
	build = b
	add_to_group("town3d")
	theme = str(s.st.get("theme", "meadow"))
	var w: String = str(s.st.get("weather", "clear"))
	add_child(env)
	env.setup(theme, w)
	ground.setup(s, theme)
	add_child(ground)
	roads.setup(s, theme)
	add_child(roads)
	rails.setup(s)
	add_child(rails)
	nature.setup(s, theme, b, ground)
	add_child(nature)
	buildings.setup(s, theme, roads)
	add_child(buildings)
	cars.setup(s, roads, buildings)
	add_child(cars)
	emergency.setup(s, cars, buildings)
	add_child(emergency)
	life.setup(s, theme, roads, buildings, w in ["rain", "storm", "sand"])
	add_child(life)
	works.setup(s, b, theme, roads, cars, nature, ground)
	add_child(works)
	rig.setup(ground.rect, ground)
	add_child(rig)
	refresh(0.0, 0.0)
	_light()


func _light() -> void:
	env.set_hour(hour if hour >= 0.0 else sim.hour(), 0.0 if sim.is_blackout() else 1.0)
	buildings.light(env.night, env.power)
	cars.night = env.night
	emergency.night = env.night


## `delta`: real seconds, `dt`: seconds of the game (0 while it stands still).
func refresh(delta: float, dt: float) -> void:
	t += delta
	roads.update()
	rails.update(t)
	nature.update()
	buildings.update(dt, t)
	cars.update(dt, t)
	emergency.update(dt, t)
	life.crowd.near = rig.s_dist < 130.0
	life.update(dt, t, env.night)
	works.update(dt)
	_paint_ground()
	_hour_t -= delta
	if _hour_t <= 0.0:
		_hour_t = 0.25
		rays.update(sim, theme, build, buildings)
		_light()
	rig.update(delta)
	env.update(delta, rig.s_focus, rig.s_dist)


func _paint_ground() -> void:
	var earth: Dictionary = works.earth()
	var key := hash([sim.net_ver, sim.buildings.size(), earth])
	if key == _lots_key:
		return
	_lots_key = key
	ground.paint_lots(earth)


func set_quality() -> void:
	env.quality()
	rays.take_over()
	buildings._lkey = 0
	buildings._ver = -1
	nature._ver = -1
	nature._key = 0
