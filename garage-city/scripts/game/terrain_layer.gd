extends Node2D
## Static map layer (grass, water, rocks, roads, roundabouts, bridges).
## Godot caches this node's draw commands, so it only re-runs when the road network changes.

const D = preload("res://scripts/core/data.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL

const C_GRASS := Color(0.80, 0.88, 0.70)
const C_GRASS2 := Color(0.77, 0.86, 0.67)
const C_WATER := Color(0.42, 0.68, 0.90)
const C_WATER2 := Color(0.55, 0.78, 0.95)
const C_ROAD := Color(0.27, 0.31, 0.38)
const C_AVE := Color(0.19, 0.22, 0.29)
const C_CURB := Color(0.62, 0.67, 0.76)
const C_LANE := Color(0.72, 0.76, 0.84, 0.8)

var sim
var _ver := -1


func setup(s) -> void:
	sim = s


func _process(_delta: float) -> void:
	if sim != null and sim.net_ver != _ver:
		_ver = sim.net_ver
		queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	_draw_ground()
	_draw_roads()
	_draw_static_controls()


func _draw_ground() -> void:
	draw_rect(Rect2(0, 0, MAP_W, MAP_H), C_GRASS)
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			var r := Rect2(x * CELL, y * CELL, CELL, CELL)
			if sim.terrain[i] == 1:
				draw_rect(r, C_WATER)
				var wy: float = y * CELL + CELL * 0.5 + float((x * 7 + y * 3) % 5 - 2)
				draw_line(Vector2(x * CELL + 8, wy), Vector2(x * CELL + 20, wy), C_WATER2, 2.0)
				draw_line(Vector2(x * CELL + 22, wy + 9), Vector2(x * CELL + 31, wy + 9), C_WATER2, 2.0)
			else:
				if (x + y) % 2 == 0:
					draw_rect(r, C_GRASS2)
				if sim.terrain[i] == 2:
					var c := Vector2((x + 0.5) * CELL, (y + 0.55) * CELL)
					draw_colored_polygon(PackedVector2Array([c + Vector2(-14, 8), c + Vector2(-8, -10), c + Vector2(6, -13), c + Vector2(15, 2), c + Vector2(10, 11)]), Color(0.52, 0.55, 0.6))
					draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -10), c + Vector2(6, -13), c + Vector2(2, -2), c + Vector2(-6, -1)]), Color(0.66, 0.69, 0.74))



func _road_at(x: int, y: int) -> bool:
	return x >= 0 and x < COLS and y >= 0 and y < ROWS and sim.road[y * COLS + x] > 0


func _draw_roads() -> void:
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.road[i] == 0:
				continue
			var r := Rect2(x * CELL, y * CELL, CELL, CELL)
			if sim.ctrl[i] != 3:
				draw_rect(r, C_ROAD if sim.road[i] == 1 else C_AVE)
				if not _road_at(x, y - 1):
					draw_line(r.position, r.position + Vector2(CELL, 0), C_CURB, 3.0)
				if not _road_at(x, y + 1):
					draw_line(r.position + Vector2(0, CELL), r.position + Vector2(CELL, CELL), C_CURB, 3.0)
				if not _road_at(x - 1, y):
					draw_line(r.position, r.position + Vector2(0, CELL), C_CURB, 3.0)
				if not _road_at(x + 1, y):
					draw_line(r.position + Vector2(CELL, 0), r.position + Vector2(CELL, CELL), C_CURB, 3.0)
			var c := Vector2((x + 0.5) * CELL, (y + 0.5) * CELL)
			var col := C_LANE if sim.road[i] == 1 else Color(1.0, 0.85, 0.3, 0.9)
			if _road_at(x + 1, y):
				if sim.road[i] == 1:
					draw_dashed_line(c, c + Vector2(CELL, 0), col, 1.5, 5.0)
				else:
					draw_line(c, c + Vector2(CELL, 0), col, 2.0)
			if _road_at(x, y + 1):
				if sim.road[i] == 1:
					draw_dashed_line(c, c + Vector2(0, CELL), col, 1.5, 5.0)
				else:
					draw_line(c, c + Vector2(0, CELL), col, 2.0)


func _draw_static_controls() -> void:
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.road[i] == 0:
				continue
			var c := Vector2((x + 0.5) * CELL, (y + 0.5) * CELL)
			var ct: int = sim.ctrl[i]
			if ct == 2:
				draw_circle(c, 16.0, Color(0.55, 0.62, 0.74))
				draw_circle(c, 11.5, Color(0.3, 0.55, 0.3))
				draw_circle(c, 7.5, Color(0.38, 0.65, 0.36))
				for k in 4:
					var a := k * PI * 0.5 + 0.4
					draw_circle(c + Vector2(cos(a), sin(a)) * 13.6, 1.8, Color(1, 1, 1, 0.9))
			elif ct == 3:
				var hz := _road_at(x - 1, y) or _road_at(x + 1, y) or (not _road_at(x, y - 1) and not _road_at(x, y + 1))
				var vt := _road_at(x, y - 1) or _road_at(x, y + 1)
				var deck := Color(0.70, 0.54, 0.34)
				var rail := Color(0.38, 0.27, 0.16)
				var r := Rect2(x * CELL, y * CELL, CELL, CELL)
				if hz:
					draw_rect(Rect2(r.position.x, r.position.y + 5, CELL, CELL - 10), deck)
					draw_line(r.position + Vector2(0, 5), r.position + Vector2(CELL, 5), rail, 3.0)
					draw_line(r.position + Vector2(0, CELL - 5), r.position + Vector2(CELL, CELL - 5), rail, 3.0)
				if vt:
					draw_rect(Rect2(r.position.x + 5, r.position.y, CELL - 10, CELL), deck)
					draw_line(r.position + Vector2(5, 0), r.position + Vector2(5, CELL), rail, 3.0)
					draw_line(r.position + Vector2(CELL - 5, 0), r.position + Vector2(CELL - 5, CELL), rail, 3.0)
				if hz and vt:
					draw_rect(Rect2(r.position.x + 5, r.position.y + 5, CELL - 10, CELL - 10), deck)
				for k in 4:
					if hz:
						draw_line(r.position + Vector2(5 + k * 9, 6), r.position + Vector2(5 + k * 9, CELL - 6), Color(0.55, 0.4, 0.24), 1.5)
