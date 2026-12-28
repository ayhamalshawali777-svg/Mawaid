extends Node2D
## The part of the map that does not move: ground, roads, buildings, props. Thousands of shapes, far too many to draw anew
## 60 times a second, so they are drawn once into a few textures (tiles) and only the tiles whose cells changed are drawn again.
##
##   parts   small blocks of cells; each has one GroundPart, one TerrainLayer and one SceneryLayer node. They live in a
##           separate 2D world that the screen never shows.
##   tiles   SubViewports looking at that world. The screen shows their textures: about ten draw calls for the whole map.
##
## A tile is drawn a little finer than the screen needs (smooth edges). When the player zooms in, the visible tiles are
## drawn again in the finer resolution a moment later, one per frame.
##
## Never draw the whole map in one frame, not even the first time: 20 000 shapes at once can stall a phone's graphics chip
## for good. tools/dev/draws.gd measures it.

const D = preload("res://scripts/core/data.gd")
const GroundLayer = preload("res://scripts/game/ground_layer.gd")
const TerrainLayer = preload("res://scripts/game/terrain_layer.gd")
const SceneryLayer = preload("res://scripts/game/scenery_layer.gd")
const CELL := D.CELL
const TILE := Vector2i(8, 11)          # cells per tile
const PART_W := 4
const PART_Y := [0, 6, 11, 17, 22]     # row borders of the parts
const BLEED := 2                       # extra pixels around a tile, so neighbours join without a seam
const K_MIN := 1.5
const K_MAX := 5.0
const PARTS_PER_FRAME := 3
const BUDGET := 9.0e6                  # pixels all tiles together may use at the base resolution (4 bytes each)

var sim
var build_ref
var lamps := PackedVector2Array()      # glow points of all street lamps, for the night
var ground: GroundLayer
var _hub: SubViewport
var _parts: Array = []                 # {cells, ground, terrain, scenery, hash}
var _tiles: Array = []                 # {vp, cells, rect, k, dirty, seen}
var _ver := -1
var _cver := -1
var _zoom_t := 0.0                     # seconds the zoom has been steady
var _last_zoom := 0.0
var _first := true                     # still being drawn for the first time (behind the loading screen)
var _shown := 0                        # how many parts have been drawn so far
var _alive := true


func setup(s, build) -> void:
	sim = s
	build_ref = build
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_alive = DisplayServer.get_name() != "headless"
	_hub = SubViewport.new()
	_hub.size = Vector2i(2, 2)
	_hub.disable_3d = true
	_hub.world_2d = World2D.new()
	_hub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_hub)
	ground = GroundLayer.new()
	ground.setup(s)
	ground.changed.connect(_all_dirty)
	_hub.add_child(ground)
	var roads := Node2D.new()
	var props := Node2D.new()
	var grounds := Node2D.new()
	for n in [grounds, roads, props]:
		_hub.add_child(n)
	var area: Rect2i = s.area
	for py in PART_Y.size() - 1:
		for px in D.COLS / PART_W:
			var cells := Rect2i(px * PART_W, PART_Y[py], PART_W, PART_Y[py + 1] - PART_Y[py])
			if not cells.intersects(area):
				continue
			var g := GroundLayer.Part.new()
			g.setup(ground, cells)
			grounds.add_child(g)
			var t := TerrainLayer.new()
			t.setup(s, cells)
			t.changed.connect(_all_dirty)
			roads.add_child(t)
			var c := SceneryLayer.new()
			c.setup(s, build, cells)
			props.add_child(c)
			for n in [g, t, c]:
				n.visible = false                # shown (and drawn) a few at a time, see _process
			_parts.append({"cells": cells, "nodes": [g, t, c], "hash": 0})
	for ty in D.ROWS / TILE.y:
		for tx in D.COLS / TILE.x:
			var cells2 := Rect2i(tx * TILE.x, ty * TILE.y, TILE.x, TILE.y).intersection(area)
			if cells2.size.x <= 0 or cells2.size.y <= 0:
				continue
			var vp := SubViewport.new()
			vp.disable_3d = true
			vp.world_2d = _hub.world_2d
			vp.gui_disable_input = true
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
			add_child(vp)
			_tiles.append({"vp": vp, "cells": cells2, "rect": Rect2(Vector2(cells2.position) * CELL, Vector2(cells2.size) * CELL), "k": 0.0, "dirty": true, "first": true, "seen": 0.0})


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN and OS.has_feature("mobile"):
		_all_dirty()          # the graphics memory may have been lost while the app was in the background


func _all_dirty() -> void:
	for t in _tiles:
		t["dirty"] = true


## Everything that decides how the cells of a part look (neighbours included).
func _hash_part(cells: Rect2i) -> int:
	var r := cells.grow(2).intersection(Rect2i(0, 0, D.COLS, D.ROWS))
	var h := 17
	for y in range(r.position.y, r.end.y):
		var a: int = y * D.COLS + r.position.x
		var b: int = a + r.size.x
		h = hash([h, sim.road.slice(a, b), sim.ctrl.slice(a, b), sim.oneway.slice(a, b), sim.terrain.slice(a, b), sim.bld.slice(a, b), sim.rail.slice(a, b), sim.stop.slice(a, b), build_ref.cleared_row(a, b)])
	return h


func _refresh_parts() -> void:
	var per := {}
	sim.tram.refresh(sim)
	for l in sim.tram.lines:              # the crossovers at the ends of a tram line depend on the whole line
		for pl in l.switches:
			var box := Rect2(pl[0], Vector2.ZERO).expand(pl[pl.size() - 1]).expand(pl[pl.size() / 2]).grow(8.0)
			for k in _parts.size():
				var pc: Rect2i = _parts[k]["cells"]
				if Rect2(Vector2(pc.position) * D.CELL, Vector2(pc.size) * D.CELL).intersects(box):
					per[k] = hash([per.get(k, 0), pl])
	for b in sim.buildings:
		if not b.removed:
			for k in _parts.size():
				if (_parts[k]["cells"] as Rect2i).has_point(Vector2i(b.x, b.y)):
					per[k] = hash([per.get(k, 0), b.kind, b.type, b.x, b.y, b.lm, b.unlocked, b.build_t > 0.0, b.get("bays"), b.get("turbo")])
					break
	lamps.clear()
	for k in _parts.size():
		var p: Dictionary = _parts[k]
		var h := hash([_hash_part(p["cells"]), per.get(k, 0)])
		if h != p["hash"]:
			p["hash"] = h
			for n in p["nodes"]:
				n.queue_redraw()
			p["nodes"][2].collect_lamps()
			var grown: Rect2i = (p["cells"] as Rect2i).grow(1)
			for t in _tiles:
				if grown.intersects(t["cells"]):
					t["dirty"] = true
					t["first"] = t["first"] or (p["cells"] as Rect2i).intersects(t["cells"])
		lamps.append_array(p["nodes"][2].lamps)


## Redraw the texts on the buildings (the language changed).
func refresh_all() -> void:
	for p in _parts:
		p["hash"] = 0
	_ver = -1


func _process(delta: float) -> void:
	if sim == null:
		return
	var cv: int = build_ref.clear_ver
	if sim.net_ver != _ver or cv != _cver:
		_ver = sim.net_ver
		_cver = cv
		_refresh_parts()
	if not _alive:
		return
	if _shown < _parts.size():
		for k in PARTS_PER_FRAME:
			if _shown < _parts.size():
				for n in _parts[_shown]["nodes"]:
					n.visible = true
				_shown += 1
		return
	_bake(delta)


## True until the whole map has been drawn once.
func loading() -> bool:
	return _alive and _first


func _bake(delta: float) -> void:
	var on_screen: float = get_global_transform_with_canvas().get_scale().x * get_viewport().get_final_transform().get_scale().x
	if absf(on_screen - _last_zoom) > 0.001:
		_last_zoom = on_screen
		_zoom_t = 0.0
	else:
		_zoom_t += delta
	var map_px: float = float(sim.area.size.x * sim.area.size.y) * CELL * CELL
	var base: float = clampf(_step(minf(on_screen * 1.3, sqrt(BUDGET / map_px))), K_MIN, K_MAX)
	if on_screen > base:                    # zoomed in: the whole map stays at the base resolution, only visible tiles get finer
		base = clampf(_step(sqrt(BUDGET / map_px)), K_MIN, 3.0)
	var fine: float = clampf(_step(on_screen * 1.2), base, K_MAX)
	var inv := get_global_transform_with_canvas().affine_inverse()
	var view := (inv * Rect2(Vector2.ZERO, get_viewport_rect().size)).grow(8.0)
	var sharpen := 1                        # at most one change of resolution per frame
	for t in _tiles:
		var vis: bool = view.intersects(t["rect"])
		t["seen"] = 0.0 if vis else float(t["seen"]) + delta
		var k: float = t["k"]
		var want: float = fine if vis else base
		if k == 0.0:
			k = want
		elif absf(k - want) > 0.01 and sharpen > 0 and _zoom_t > 0.25 and (vis or float(t["seen"]) > 4.0) and not (vis and k > want and k <= want * 1.6):
			k = want
			sharpen -= 1
		if k != float(t["k"]):
			t["k"] = k
			t["dirty"] = true
			t["empty"] = true               # a new size empties the picture: it is drawn again in this very frame
			var vp: SubViewport = t["vp"]
			var r: Rect2 = t["rect"]
			vp.size = Vector2i((r.size * k).round()) + Vector2i(BLEED, BLEED) * 2
			vp.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, -r.position * k + Vector2(BLEED, BLEED))
			queue_redraw()
	# Drawing a tile takes several milliseconds, so only one per frame: first the visible ones that hold the changed cells,
	# then those that only see a bit of them, hidden ones last.
	var next := {}
	var best := -1
	for t in _tiles:
		if t["dirty"]:
			var rank: int = (2 if float(t["seen"]) == 0.0 else 0) + (1 if t["first"] else 0) + (4 if t.get("empty", false) and not _first else 0)
			if rank > best:
				best = rank
				next = t
	if best < 0:
		_first = false
		return
	next["dirty"] = false
	next["first"] = false
	next["empty"] = false
	(next["vp"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE


func _step(k: float) -> float:
	return roundf(k * 2.0) / 2.0           # half steps keep every tile a whole number of pixels


func _draw() -> void:
	for t in _tiles:
		var vp: SubViewport = t["vp"]
		if float(t["k"]) > 0.0:
			draw_texture_rect_region(vp.get_texture(), t["rect"], Rect2(Vector2(BLEED, BLEED), Vector2(vp.size - Vector2i(BLEED, BLEED) * 2)), Color.WHITE, false, false)
