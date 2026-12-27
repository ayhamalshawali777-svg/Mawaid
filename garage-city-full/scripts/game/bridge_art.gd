extends RefCounted
## Bridges: a straight concrete deck with railings that joins the road at both ends.
## Neighbouring bridge tiles with the same direction form one long bridge (no gaps, no double rails); where the bridge meets
## a road it gets an approach slab with wing walls; an end that leads nowhere is closed with a barrier.
## `u` runs along the deck, `v` across it (positive v = south or east side).

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const CELL := float(D.CELL)
const H := CELL * 0.5
const LANE := 12.8                 # half width of the asphalt
const EDGE := 16.2                 # half width including the parapets
const RAMP := 13.0                 # length of the approach slab on the neighbouring road

const CONCRETE := Color(0.73, 0.73, 0.7)
const ASPHALT := Color(0.275, 0.285, 0.315)
const ASPHALT_AVE := Color(0.19, 0.2, 0.235)
const STEEL := Color(0.3, 0.36, 0.44)


static func at(c: Vector2, axis: int, u: float, v: float) -> Vector2:
	return c + (Vector2(u, v) if axis == 0 else Vector2(v, u))


static func bar(ci: CanvasItem, c: Vector2, axis: int, u0: float, u1: float, v0: float, v1: float, col: Color) -> void:
	var a := at(c, axis, minf(u0, u1), minf(v0, v1))
	var b := at(c, axis, maxf(u0, u1), maxf(v0, v1))
	ci.draw_rect(Rect2(a, b - a), col)


## What lies at the end `s` (-1 / +1) of the deck: "deck" = the bridge goes on, "road" = it joins a road, "" = nothing.
static func end_kind(sim, i: int, axis: int, s: int) -> String:
	var x: int = i % D.COLS + (s if axis == 0 else 0)
	var y: int = i / D.COLS + (s if axis == 1 else 0)
	if not sim.inb(x, y):
		return ""
	var n: int = sim.idx(x, y)
	if sim.road[n] == 0:
		return ""
	return "deck" if sim.ctrl[n] == 3 and sim.bridge_axis(n) == axis else "road"


## Does another road pass underneath this deck?
static func crosses(sim, i: int, axis: int) -> bool:
	return sim.bridge_axis_ok(i, 1 - axis)


## A bridge looks like the road it carries: an avenue if it is one or joins one.
static func is_avenue(sim, i: int, axis: int) -> bool:
	if sim.road[i] == 2:
		return true
	for s in [-1, 1]:
		var n: int = i + (s if axis == 0 else s * D.COLS)
		while n >= 0 and n < sim.NCELLS and sim.road[n] > 0 and sim.ctrl[n] == 3 and sim.bridge_axis(n) == axis:
			n += s if axis == 0 else s * D.COLS
		if n >= 0 and n < sim.NCELLS and sim.road[n] == 2:
			return true
	return false


## Everything below the deck: the shadow and, over water, the piers.
static func under(ci: CanvasItem, sim, i: int, axis: int) -> void:
	var c: Vector2 = sim.center(i)
	var water: bool = sim.terrain[i] == 1
	if axis == 0:
		bar(ci, c + Vector2(3, 9), axis, -H, H, -EDGE + 4.0, EDGE + 2.0, Color(0, 0.02, 0.08, 0.3))
	else:
		bar(ci, c + Vector2(9, 3), axis, -H, H, -EDGE + 4.0, EDGE + 2.0, Color(0, 0.02, 0.08, 0.3))
	if not water:
		return
	# a pair of piers in the middle of each tile, standing in the water
	if axis == 0:
		for u in [-9.0, 9.0]:
			var p := c + Vector2(u, EDGE + 7.0)
			ci.draw_set_transform(p + Vector2(0, 3.0), 0.0, Vector2(1.5, 0.6))
			ci.draw_circle(Vector2.ZERO, 5.0, Color(1, 1, 1, 0.28))
			ci.draw_circle(Vector2.ZERO, 3.6, Color(0.1, 0.25, 0.4, 0.5))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			ci.draw_rect(Rect2(p + Vector2(-3.0, -6.0), Vector2(6.0, 9.0)), CONCRETE.darkened(0.45))
			ci.draw_rect(Rect2(p + Vector2(-3.0, -6.0), Vector2(2.2, 9.0)), CONCRETE.darkened(0.25))
	else:
		for s in [-1.0, 1.0]:
			var p2 := c + Vector2(s * (EDGE + 1.0), 0)
			ci.draw_circle(p2, 5.2, Color(1, 1, 1, 0.2))
			ci.draw_circle(p2, 4.0, CONCRETE.darkened(0.45))
			ci.draw_circle(p2 + Vector2(-0.8, -0.8), 2.8, CONCRETE.darkened(0.25))


## The deck itself: parapets, railings, asphalt, lane marking and whatever each end needs.
static func deck(ci: CanvasItem, sim, i: int, axis: int, arrow: int = -1) -> void:
	var c: Vector2 = sim.center(i)
	var ave: bool = is_avenue(sim, i, axis)
	var ends := [end_kind(sim, i, axis, -1), end_kind(sim, i, axis, 1)]
	var u0 := -H
	var u1 := H
	var asph: Color = ASPHALT_AVE if ave else ASPHALT
	# south face of the slab (only seen when the bridge runs east-west)
	if axis == 0:
		bar(ci, c, axis, u0, u1, EDGE, EDGE + 4.6, CONCRETE.darkened(0.42))
		bar(ci, c, axis, u0, u1, EDGE, EDGE + 1.2, CONCRETE.darkened(0.2))
	else:
		bar(ci, c, axis, u0, u1, EDGE, EDGE + 1.6, CONCRETE.darkened(0.42))
	bar(ci, c, axis, u0, u1, -EDGE, EDGE, CONCRETE)
	bar(ci, c, axis, u0, u1, -LANE, LANE, asph)
	bar(ci, c, axis, u0, u1, -LANE, -LANE + 1.8, Color(0, 0, 0, 0.3))         # parapet shade on the lane
	bar(ci, c, axis, u0, u1, -EDGE, -EDGE + 0.9, CONCRETE.lightened(0.35))
	bar(ci, c, axis, u0, u1, EDGE - 0.9, EDGE, CONCRETE.darkened(0.15))
	# tyre marks
	for v in [-7.0, 7.0]:
		bar(ci, c, axis, u0, u1, v - 1.8, v + 1.8, Color(0, 0, 0, 0.08))
	# railing: a steel rail on posts along both parapets
	for v in [-EDGE + 1.9, EDGE - 1.9]:
		for k in 4:
			var pu := -H + CELL * (float(k) + 0.5) / 4.0
			bar(ci, c, axis, pu - 0.9, pu + 0.9, v - 1.5, v + 1.5, STEEL.darkened(0.35))
		bar(ci, c, axis, u0, u1, v - 0.75, v + 0.75, STEEL)
		bar(ci, c, axis, u0, u1, v - 0.75, v - 0.15, STEEL.lightened(0.45))
	# lane marking
	if arrow < 0 or (arrow >> 1) != axis:
		if ave:
			for v in [-1.5, 1.5]:
				bar(ci, c, axis, u0, u1, v - 0.8, v + 0.8, Color(1.0, 0.82, 0.25, 0.9))
		else:
			for k in 3:
				var m := -H + CELL * (float(k) + 0.5) / 3.0
				bar(ci, c, axis, m - 3.2, m + 3.2, -0.9, 0.9, Color(0.92, 0.93, 0.96, 0.6))
	for e in 2:
		var s := -1.0 if e == 0 else 1.0
		match ends[e]:
			"deck":
				bar(ci, c, axis, s * H - 0.5, s * H + 0.5, -LANE, LANE, Color(0, 0, 0, 0.28))    # expansion joint
			"road":
				_approach(ci, c, axis, s, asph, ave, _ramp(sim, i, axis, int(s)))
			_:
				_barrier(ci, c, axis, s)


## Room for the approach slab on the neighbouring road (none when that tile is a junction, signal or roundabout).
static func _ramp(sim, i: int, axis: int, s: int) -> float:
	var n: int = i + (s if axis == 0 else s * D.COLS)
	return 2.4 if sim.ctrl[n] != 0 or sim.nbr_count(n) >= 3 else RAMP


## A planned bridge tile: see-through deck with its railings. `join` = [does it go on at the - end, at the + end].
static func ghost(ci: CanvasItem, c: Vector2, axis: int, col: Color, join: Array) -> void:
	var u0 := -H if bool(join[0]) else -H + 3.0
	var u1 := H if bool(join[1]) else H - 3.0
	bar(ci, c + Vector2(3, 4), axis, u0, u1, -EDGE, EDGE, Color(0, 0.02, 0.08, 0.22))
	bar(ci, c, axis, u0, u1, -LANE, LANE, Color(col.r, col.g, col.b, 0.5))
	for v in [-1.0, 1.0]:
		bar(ci, c, axis, u0, u1, v * LANE, v * EDGE, Color(1, 1, 1, 0.9))
		for k in 4:
			var pu := -H + CELL * (float(k) + 0.5) / 4.0
			bar(ci, c, axis, pu - 0.8, pu + 0.8, v * LANE, v * EDGE, Color(col.r * 0.5, col.g * 0.5, col.b * 0.5, 0.9))
	for k in 3:
		var m := -H + CELL * (float(k) + 0.5) / 3.0
		bar(ci, c, axis, m - 3.0, m + 3.0, -0.9, 0.9, Color(1, 1, 1, 0.8))


## Bridge works. Step 1: the piers stand and two steel girders with cross beams lie on them.
static func works_steel(ci: CanvasItem, sim, i: int, axis: int) -> void:
	under(ci, sim, i, axis)
	var c: Vector2 = sim.center(i)
	for k in 4:
		var u := -H + CELL * (float(k) + 0.5) / 4.0
		bar(ci, c, axis, u - 1.4, u + 1.4, -LANE, LANE, STEEL.darkened(0.25))
		bar(ci, c, axis, u - 1.4, u - 0.4, -LANE, LANE, STEEL.lightened(0.15))
	for v in [-11.0, 0.0, 11.0]:
		bar(ci, c, axis, -H, H, v - 2.4, v + 2.4, Color(0.62, 0.27, 0.16))
		bar(ci, c, axis, -H, H, v - 2.4, v - 1.0, Color(0.84, 0.43, 0.27))
		bar(ci, c, axis, -H, H, v + 1.6, v + 2.4, Color(0.4, 0.16, 0.1))


## Step 2: the concrete slab is poured between timber edge boards; no asphalt and no railings yet.
static func works_slab(ci: CanvasItem, sim, i: int, axis: int) -> void:
	under(ci, sim, i, axis)
	var c: Vector2 = sim.center(i)
	if axis == 0:
		bar(ci, c, axis, -H, H, EDGE, EDGE + 4.6, CONCRETE.darkened(0.42))
	bar(ci, c, axis, -H, H, -EDGE, EDGE, CONCRETE.lightened(0.05))
	for v in [-LANE, -4.3, 4.3, LANE]:
		bar(ci, c, axis, -H, H, v - 0.4, v + 0.4, Color(0.35, 0.33, 0.32, 0.5))
	for k in 5:
		var u := -H + CELL * (float(k) + 0.5) / 5.0
		bar(ci, c, axis, u - 0.4, u + 0.4, -LANE, LANE, Color(0.35, 0.33, 0.32, 0.4))
	for v in [-1.0, 1.0]:
		bar(ci, c, axis, -H, H, v * (EDGE - 2.2), v * EDGE, Color(0.62, 0.44, 0.24))
		bar(ci, c, axis, -H, H, v * (EDGE - 2.2), v * (EDGE - 1.4), Color(0.8, 0.6, 0.36))


## The slab on the neighbouring road where the bridge begins: asphalt that rises to the deck between two wing walls.
static func _approach(ci: CanvasItem, c: Vector2, axis: int, s: float, asph: Color, ave: bool, ramp: float) -> void:
	var a := s * H
	var b := s * (H + ramp)
	if ramp < RAMP:             # straight into a junction or roundabout: only the joint and the two end posts
		bar(ci, c, axis, a - 0.8, a + 0.8, -LANE, LANE, Color(0.08, 0.08, 0.1, 0.75))
		for v in [-1.0, 1.0]:
			bar(ci, c, axis, a - s * 2.0, b, v * (LANE - 0.6), v * (EDGE + 0.8), CONCRETE.darkened(0.3))
			bar(ci, c, axis, a - s * 1.4, b - s * 0.7, v * (LANE + 0.2), v * (EDGE + 0.2), CONCRETE.lightened(0.2))
		return
	bar(ci, c, axis, a, b, -LANE, LANE, asph.lightened(0.02))
	for k in 4:          # lighter towards the deck: the road climbs
		bar(ci, c, axis, a, s * (H + RAMP * (1.0 - float(k) * 0.25)), -LANE, LANE, Color(1, 1, 1, 0.03))
	for v in [-1.0, 1.0]:
		bar(ci, c, axis, a, b, v * LANE, v * EDGE, CONCRETE.darkened(0.06))
		bar(ci, c, axis, a, b, v * (EDGE - 0.9), v * EDGE, CONCRETE.lightened(0.3) if v < 0.0 else CONCRETE.darkened(0.3))
		# end post
		bar(ci, c, axis, b - s * 1.0, b + s * 3.0, v * (LANE - 0.6), v * (EDGE + 0.8), CONCRETE.darkened(0.3))
		bar(ci, c, axis, b - s * 0.4, b + s * 2.2, v * (LANE + 0.2), v * (EDGE + 0.2), CONCRETE.lightened(0.2))
	bar(ci, c, axis, a - 0.8, a + 0.8, -LANE, LANE, Color(0.08, 0.08, 0.1, 0.75))      # steel joint
	bar(ci, c, axis, a - s * 0.2, a - s * 1.2, -LANE, LANE, Color(0.8, 0.82, 0.86, 0.35))
	bar(ci, c, axis, b - 0.4, b + 0.4, -LANE, LANE, Color(0, 0, 0, 0.35))
	if ave:
		for v in [-1.5, 1.5]:
			bar(ci, c, axis, a, b, v - 0.8, v + 0.8, Color(1.0, 0.82, 0.25, 0.9))
	else:
		var m := s * (H + RAMP * 0.5)
		bar(ci, c, axis, m - 3.2, m + 3.2, -0.9, 0.9, Color(0.92, 0.93, 0.96, 0.6))


## Red and white barrier at an end that leads nowhere.
static func _barrier(ci: CanvasItem, c: Vector2, axis: int, s: float) -> void:
	var u := s * (H - 3.0)
	bar(ci, c + Vector2(1, 2), axis, u - 1.8, u + 1.8, -LANE, LANE, Color(0, 0, 0, 0.3))
	bar(ci, c, axis, u - 1.8, u + 1.8, -LANE, LANE, Color(0.96, 0.96, 0.96))
	for k in 4:
		var v := -LANE + 1.0 + float(k) * 6.6
		bar(ci, c, axis, u - 1.8, u + 1.8, v, v + 3.3, Color(0.88, 0.2, 0.16))


## White direction arrow (dir 0 east, 1 west, 2 south, 3 north), readable on asphalt and on a bridge.
static func arrow(ci: CanvasItem, c: Vector2, d: int) -> void:
	var dv := Vector2([1.0, -1.0, 0.0, 0.0][d], [0.0, 0.0, 1.0, -1.0][d])
	var pv := Vector2(-dv.y, dv.x)
	for q in [[Vector2(0.8, 1.2), Color(0, 0, 0, 0.35)], [Vector2.ZERO, Color(1, 1, 1, 0.95)]]:
		var o: Vector2 = c + (q[0] as Vector2)
		ci.draw_colored_polygon(PackedVector2Array([o + dv * 12.0, o + dv * 2.0 + pv * 8.0, o + dv * 2.0 + pv * 2.4, o - dv * 11.0 + pv * 2.4, o - dv * 11.0 - pv * 2.4, o + dv * 2.0 - pv * 2.4, o + dv * 2.0 - pv * 8.0]), q[1])
