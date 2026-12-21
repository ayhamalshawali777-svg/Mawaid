extends Node2D
## Static map layer: grass, water + shores, trees, rocks, roads (curbs, markings, ambient shadows), roundabouts, bridges.
## Godot caches this node's draw commands, so it only re-runs when the road network changes.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL

const C_GRASS := Color(0.33, 0.52, 0.27)
const C_WATER := Color(0.13, 0.36, 0.58)
const C_WATER2 := Color(0.3, 0.58, 0.8)
const C_SAND := Color(0.82, 0.74, 0.54)
const C_ROAD := Color(0.235, 0.245, 0.275)
const C_AVE := Color(0.155, 0.165, 0.195)
const C_WALK := Color(0.66, 0.64, 0.6)

var sim
var _ver := -1
var _theme := "meadow"
var _grass := C_GRASS
var _sand := C_SAND

const THEME_GRASS := {
	"meadow": Color(0.33, 0.52, 0.27), "autumn": Color(0.5, 0.5, 0.23), "oldtown": Color(0.34, 0.44, 0.34),
	"desert": Color(0.8, 0.66, 0.42), "snow": Color(0.87, 0.91, 0.96),
}
const THEME_SAND := {
	"meadow": Color(0.82, 0.74, 0.54), "autumn": Color(0.78, 0.66, 0.42), "oldtown": Color(0.7, 0.66, 0.58),
	"desert": Color(0.9, 0.78, 0.5), "snow": Color(0.95, 0.97, 1.0),
}


func setup(s) -> void:
	sim = s
	_theme = str(s.st.get("theme", "meadow"))
	_grass = THEME_GRASS.get(_theme, C_GRASS)
	_sand = THEME_SAND.get(_theme, C_SAND)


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
	_draw_trees()


func _is_water(x: int, y: int) -> bool:
	return x >= 0 and x < COLS and y >= 0 and y < ROWS and sim.terrain[y * COLS + x] == 1


func _road_at(x: int, y: int) -> bool:
	return x >= 0 and x < COLS and y >= 0 and y < ROWS and sim.road[y * COLS + x] > 0


func _draw_ground() -> void:
	draw_rect(Rect2(0, 0, MAP_W, MAP_H), _grass)
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			var r := Rect2(x * CELL, y * CELL, CELL, CELL)
			if sim.terrain[i] == 1:
				var v := Art.hash2(x, y, 3)
				draw_rect(r, C_WATER.lightened(v * 0.08 + 0.03 * sin(float(x) * 0.5 + float(y) * 0.3)))
				continue
			# grass: large-scale tint + per-cell noise + subtle mowing stripes
			var n := Art.hash2(x, y, 1)
			var big := 0.035 * sin(float(x) * 0.33 + 0.7) * cos(float(y) * 0.41)
			var col := _grass
			col = Color(col.r + big + (n - 0.5) * 0.05, col.g + big * 1.4 + (n - 0.5) * 0.06, col.b + big * 0.5 + (n - 0.5) * 0.03)
			if x % 2 == 0:
				col = col.lightened(0.025)
			draw_rect(r, col)
			# blades and flowers
			for k in (3 if _theme != "snow" else 1):
				var bx: float = x * CELL + 4.0 + Art.hash2(x, y, 10 + k) * (CELL - 8.0)
				var by: float = y * CELL + 6.0 + Art.hash2(x, y, 20 + k) * (CELL - 10.0)
				draw_line(Vector2(bx, by), Vector2(bx + 1.5, by - 4.0), col.lightened(0.14), 1.2)
				draw_line(Vector2(bx + 3.0, by + 1.0), Vector2(bx + 2.0, by - 3.0), col.darkened(0.12), 1.2)
			if n > 0.93 and (_theme == "meadow" or _theme == "autumn"):
				var fc: Color = [Color(1, 1, 1), Color(1.0, 0.85, 0.3), Color(0.95, 0.55, 0.7)][int(n * 100.0) % 3]
				var fp := Vector2(x * CELL + 8.0 + Art.hash2(x, y, 5) * 22.0, y * CELL + 8.0 + Art.hash2(x, y, 6) * 22.0)
				draw_circle(fp, 2.0, fc)
				draw_circle(fp + Vector2(6, 3), 1.6, fc)
			if sim.terrain[i] == 2:
				Art.rock(self, Vector2((x + 0.5) * CELL, (y + 0.55) * CELL))
	# sand strip on land next to water, foam on the water side
	for y in ROWS:
		for x in COLS:
			var w: bool = _is_water(x, y)
			var base := Vector2(x * CELL, y * CELL)
			for d in 4:
				var nx: int = x + [0, 1, 0, -1][d]
				var ny: int = y + [-1, 0, 1, 0][d]
				if nx < 0 or nx >= COLS or ny < 0 or ny >= ROWS:
					continue
				if w and not _is_water(nx, ny):
					_edge(base, d, 3.0, Color(1, 1, 1, 0.55))
					_edge(base, d, 7.0, Color(1, 1, 1, 0.14))
				elif not w and _is_water(nx, ny):
					_edge(base, d, 6.0, _sand)
					_edge(base, d, 2.0, _sand.lightened(0.2))


## Draws a strip of `width` along side d (0 up, 1 right, 2 down, 3 left) of a cell.
func _edge(base: Vector2, d: int, width: float, col: Color) -> void:
	match d:
		0:
			draw_rect(Rect2(base.x, base.y, CELL, width), col)
		1:
			draw_rect(Rect2(base.x + CELL - width, base.y, width, CELL), col)
		2:
			draw_rect(Rect2(base.x, base.y + CELL - width, CELL, width), col)
		3:
			draw_rect(Rect2(base.x, base.y, width, CELL), col)


func _draw_roads() -> void:
	# pass 1: soft ambient shadow around the road so it reads as slightly raised
	for y in ROWS:
		for x in COLS:
			if not _road_at(x, y) or sim.ctrl[y * COLS + x] == 3:
				continue
			var base := Vector2(x * CELL, y * CELL)
			for d in 4:
				var nx: int = x + [0, 1, 0, -1][d]
				var ny: int = y + [-1, 0, 1, 0][d]
				if _road_at(nx, ny) or _is_water(nx, ny):
					continue
				match d:
					0:
						draw_rect(Rect2(base.x, base.y - 5.0, CELL, 5.0), Color(0, 0, 0, 0.16))
					1:
						draw_rect(Rect2(base.x + CELL, base.y, 5.0, CELL), Color(0, 0, 0, 0.16))
					2:
						draw_rect(Rect2(base.x, base.y + CELL, CELL, 5.0), Color(0, 0, 0, 0.2))
					3:
						draw_rect(Rect2(base.x - 5.0, base.y, 5.0, CELL), Color(0, 0, 0, 0.16))
	# pass 2: asphalt, sidewalks, markings
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.road[i] == 0:
				continue
			var base := Vector2(x * CELL, y * CELL)
			var r := Rect2(base, Vector2(CELL, CELL))
			var ave: bool = sim.road[i] == 2
			if sim.ctrl[i] != 3:
				var n := (Art.hash2(x, y, 7) - 0.5) * 0.02
				var ac: Color = C_AVE if ave else C_ROAD
				draw_rect(r, Color(ac.r + n, ac.g + n, ac.b + n))
				for d in 4:
					var nx: int = x + [0, 1, 0, -1][d]
					var ny: int = y + [-1, 0, 1, 0][d]
					if not _road_at(nx, ny):
						_edge(base, d, 4.0, C_WALK)
						_edge(base, d, 1.5, C_WALK.lightened(0.2))
				# fine asphalt speckle
				for k in 2:
					var sp := base + Vector2(3.0 + Art.hash2(x, y, 40 + k) * (CELL - 6.0), 3.0 + Art.hash2(x, y, 50 + k) * (CELL - 6.0))
					draw_rect(Rect2(sp, Vector2(2, 2)), Color(1, 1, 1, 0.05))
			var c := base + Vector2(CELL * 0.5, CELL * 0.5)
			if sim.fixed[i] == 1 and sim.ctrl[i] != 3:
				for k in 3:
					draw_rect(Rect2(base + Vector2(4.0 + Art.hash2(x, y, 60 + k) * 26.0, 4.0 + Art.hash2(x, y, 70 + k) * 26.0), Vector2(4, 3)), Color(1, 0.9, 0.7, 0.1))
			var col := Color(0.92, 0.93, 0.96, 0.55) if not ave else Color(1.0, 0.82, 0.25, 0.9)
			if _road_at(x + 1, y):
				if ave:
					draw_line(c + Vector2(0, -1.5), c + Vector2(CELL, -1.5), col, 1.6)
					draw_line(c + Vector2(0, 1.5), c + Vector2(CELL, 1.5), col, 1.6)
				else:
					draw_dashed_line(c, c + Vector2(CELL, 0), col, 1.8, 6.0)
			if _road_at(x, y + 1):
				if ave:
					draw_line(c + Vector2(-1.5, 0), c + Vector2(-1.5, CELL), col, 1.6)
					draw_line(c + Vector2(1.5, 0), c + Vector2(1.5, CELL), col, 1.6)
				else:
					draw_dashed_line(c, c + Vector2(0, CELL), col, 1.8, 6.0)


func _draw_static_controls() -> void:
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.road[i] == 0:
				continue
			var c := Vector2((x + 0.5) * CELL, (y + 0.5) * CELL)
			var ct: int = sim.ctrl[i]
			var ow: int = sim.oneway[i]
			if ow > 0:
				_arrow(c, ow - 1)
			if ct == 1:
				_zebras(x, y, c)
			elif ct == 2:
				draw_circle(c, 18.0, Color(0.62, 0.66, 0.74))
				draw_circle(c, 16.5, Color(0.18, 0.19, 0.22))
				draw_arc(c, 11.5, 0, TAU, 32, Color(1, 1, 1, 0.35), 1.2)
				draw_circle(c, 9.0, Color(0.64, 0.64, 0.6))
				draw_circle(c, 7.6, Color(0.28, 0.5, 0.26))
				Art.tree(self, c + Vector2(0, -0.5), 5.0, 0.5)
				for k in 4:
					var a := k * PI * 0.5 + 0.4
					draw_circle(c + Vector2(cos(a), sin(a)) * 13.8, 1.7, Color(1, 1, 1, 0.9))
			elif ct == 3:
				_bridge(x, y)


func _arrow(c: Vector2, d: int) -> void:
	var dv := Vector2([1.0, -1.0, 0.0, 0.0][d], [0.0, 0.0, 1.0, -1.0][d])
	var pv := Vector2(-dv.y, dv.x)
	var tip := c + dv * 11.0
	var poly := PackedVector2Array([tip, c + dv * 1.0 + pv * 8.0, c + dv * 1.0 - pv * 8.0])
	draw_colored_polygon(PackedVector2Array([tip + dv * 1.5, c + dv * -0.5 + pv * 9.5, c + dv * -0.5 - pv * 9.5]), Color(0, 0, 0, 0.35))
	draw_colored_polygon(poly, Color(1, 1, 1, 0.92))
	draw_line(c - dv * 11.0, c + dv * 2.0, Color(1, 1, 1, 0.92), 4.0)


func _zebras(x: int, y: int, c: Vector2) -> void:
	var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for d in 4:
		var dv: Vector2i = dirs[d]
		if not _road_at(x + dv.x, y + dv.y):
			continue
		var along := Vector2(dv.x, dv.y)
		var perp := Vector2(-dv.y, dv.x)
		var p0 := c + along * 14.0
		for k in range(-2, 3):
			var q := p0 + perp * (k * 4.2)
			draw_line(q - along * 2.6, q + along * 2.6, Color(1, 1, 1, 0.6), 2.2)


func _bridge(x: int, y: int) -> void:
	var hz := _road_at(x - 1, y) or _road_at(x + 1, y) or (not _road_at(x, y - 1) and not _road_at(x, y + 1))
	var vt := _road_at(x, y - 1) or _road_at(x, y + 1)
	var deck := Color(0.62, 0.45, 0.28)
	var rail := Color(0.28, 0.19, 0.11)
	var r := Rect2(x * CELL, y * CELL, CELL, CELL)
	if hz:
		draw_rect(Rect2(r.position.x, r.position.y + 9, CELL, CELL - 8), Color(0, 0, 0, 0.28))
		draw_rect(Rect2(r.position.x, r.position.y + 4, CELL, CELL - 8), deck)
		for k in 8:
			draw_line(r.position + Vector2(2 + k * 5, 5), r.position + Vector2(2 + k * 5, CELL - 5), deck.darkened(0.2), 1.0)
		draw_line(r.position + Vector2(0, 4), r.position + Vector2(CELL, 4), rail, 3.0)
		draw_line(r.position + Vector2(0, CELL - 4), r.position + Vector2(CELL, CELL - 4), rail, 3.0)
		draw_line(r.position + Vector2(0, 5.5), r.position + Vector2(CELL, 5.5), deck.lightened(0.3), 1.0)
	if vt:
		if not hz:
			draw_rect(Rect2(r.position.x + 9, r.position.y, CELL - 8, CELL), Color(0, 0, 0, 0.28))
		draw_rect(Rect2(r.position.x + 4, r.position.y, CELL - 8, CELL), deck)
		for k in 8:
			draw_line(r.position + Vector2(5, 2 + k * 5), r.position + Vector2(CELL - 5, 2 + k * 5), deck.darkened(0.2), 1.0)
		draw_line(r.position + Vector2(4, 0), r.position + Vector2(4, CELL), rail, 3.0)
		draw_line(r.position + Vector2(CELL - 4, 0), r.position + Vector2(CELL - 4, CELL), rail, 3.0)


func _draw_trees() -> void:
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.terrain[i] != 0 or sim.road[i] != 0 or sim.bld[i] >= 0:
				continue
			var n := Art.hash2(x, y, 99)
			if n < (0.9 if _theme != "desert" else 0.95):
				continue
			# keep a clear margin around buildings so canopies never hide them
			var near := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and nx < COLS and ny >= 0 and ny < ROWS and sim.bld[ny * COLS + nx] >= 0:
						near = true
			if near:
				continue
			var rad := 11.0 + Art.hash2(x, y, 98) * 6.0
			var c := Vector2(x * CELL + CELL * 0.5 + (Art.hash2(x, y, 97) - 0.5) * 6.0, y * CELL + CELL * 0.5 + (Art.hash2(x, y, 96) - 0.5) * 6.0)
			Art.tree(self, c, rad, Art.hash2(x, y, 95), _theme)
