extends SceneTree
## Per-layer load profile (headless ok): godot --headless --path . -s tools/tests/prof2_test.gd
const Sim = preload("res://scripts/core/sim.gd")
const D = preload("res://scripts/core/data.gd")
const GroundLayer = preload("res://scripts/game/ground_layer.gd")
const TerrainLayer = preload("res://scripts/game/terrain_layer.gd")
const SceneryLayer = preload("res://scripts/game/scenery_layer.gd")
const TreeLayer = preload("res://scripts/game/tree_layer.gd")
const WorldView = preload("res://scripts/game/world_view.gd")
const Construction = preload("res://scripts/game/construction.gd")
var frame := 0
var host: Node2D
func ms(t0: int) -> String:
	return "%.1f" % ((Time.get_ticks_usec() - t0) / 1000.0)
func _init() -> void:
	host = Node2D.new()
	root.add_child(host)
func _process(_d: float) -> bool:
	frame += 1
	if frame == 2:
		for id in [1, 23, 30]:
			var t0 := Time.get_ticks_usec()
			var sim = Sim.new()
			sim.setup(D.stage_by_id(id).duplicate(true), 5)
			var a := ms(t0)
			t0 = Time.get_ticks_usec()
			var build = Construction.new()
			build.setup(sim)
			var g = GroundLayer.new()
			g.setup(sim)
			g.build_ref = build
			host.add_child(g)
			var b := ms(t0)
			t0 = Time.get_ticks_usec()
			var tl = TerrainLayer.new()
			tl.setup(sim)
			host.add_child(tl)
			var c := ms(t0)
			t0 = Time.get_ticks_usec()
			var sc = SceneryLayer.new()
			sc.setup(sim)
			sc.build_ref = build
			host.add_child(sc)
			var d := ms(t0)
			t0 = Time.get_ticks_usec()
			var tr = TreeLayer.new()
			tr.setup(sim)
			tr.build_ref = build
			host.add_child(tr)
			var e := ms(t0)
			t0 = Time.get_ticks_usec()
			var w = WorldView.new()
			t0 = Time.get_ticks_usec()
			tr._sync()
			var f := ms(t0)
			print("stage ", id, " sim ", a, " ground ", b, " terrain ", c, " scenery ", d, " trees ", e, " treesync ", f, " tree nodes ", tr.get_child_count())
			for n in [g, tl, sc, tr]:
				n.queue_free()
	if frame == 5:
		return true
	return false
