extends Node2D
## Roads of one block of cells: asphalt, kerbs, markings, soft shadows, crossings, arrows and roundabouts.
## Part of the static map (static_map.gd decides when it has to be drawn again). Bridges are drawn by bridge_layer.gd.

signal changed                      # the asphalt texture (made in the background) is ready

const D = preload("res://scripts/core/data.gd")
const TramArt = preload("res://scripts/game/tram_art.gd")
const Art = preload("res://scripts/game/art.gd")
const BridgeArt = preload("res://scripts/game/bridge_art.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL

const C_ROAD := Color(0.235, 0.245, 0.275)
const C_AVE := Color(0.155, 0.165, 0.195)
const C_WALK := Color(0.66, 0.64, 0.6)

var sim
var part := Rect2i(0, 0, COLS, ROWS)
static var _asph: NoiseTexture2D = null


func setup(s, cells: Rect2i) -> void:
	sim = s
	part = cells
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _asph == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.09
		n.fractal_octaves = 3
		n.seed = 7
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0.16), Color(0.5, 0.5, 0.5, 0.0), Color(1, 1, 1, 0.12)])
		_asph = NoiseTexture2D.new()
		_asph.noise = n
		_asph.color_ramp = g
		_asph.width = 608
		_asph.height = 304
	_asph.changed.connect(_on_texture)


func _on_texture() -> void:
	queue_redraw()
	changed.emit()


func _draw() -> void:
	if sim == null:
		return
	for y in range(part.position.y, part.end.y):
		for x in range(part.position.x, part.end.x):
			if sim.stop[y * COLS + x] > 0:
				TramArt.station_ground(self, sim, Vector2i(x, y), TramArt.SIDE[sim.stop[y * COLS + x] - 1])
	_draw_roads()
	_draw_static_controls()
	_draw_tracks()


func _draw_tracks() -> void:
	var any := false
	for y in range(part.position.y, part.end.y):
		for x in range(part.position.x, part.end.x):
			var p := Vector2i(x, y)
			var i: int = y * COLS + x
			if sim.rail[i] > 0:
				any = true
				TramArt.track(self, sim, p, str(sim.st.get("theme", "meadow")))
			elif sim.road[i] > 0:
				for d in 4:                 # the line where cars wait at a level crossing
					var n: int = sim.step_cell(i, d)
					if n >= 0 and sim.rail[n] > 0 and sim.road[n] > 0:
						TramArt.stopline(self, p, TramArt.SIDE[d])
	if not any:
		return
	for y in range(part.position.y, part.end.y):       # yellow edge of the platforms, over the kerb of the track
		for x in range(part.position.x, part.end.x):
			if sim.stop[y * COLS + x] > 0:
				TramArt.strip(self, Vector2i(x, y), TramArt.SIDE[sim.stop[y * COLS + x] - 1], -1.6, 3.8, Color(0.95, 0.95, 0.94))
	var box := Rect2(Vector2(part.position) * CELL, Vector2(part.size) * CELL)
	for l in sim.tram.lines:
		for pl in l.switches:
			if box.intersects(Rect2(pl[0], Vector2.ZERO).expand(pl[pl.size() - 1]).expand(pl[pl.size() / 2]).grow(8.0)):
				TramArt.switch_rails(self, pl)


func c_of(x: int, y: int) -> Vector2:
	return Vector2((x + 0.5) * CELL, (y + 0.5) * CELL)


func _is_water(x: int, y: int) -> bool:
	return x >= 0 and x < COLS and y >= 0 and y < ROWS and sim.terrain[y * COLS + x] == 1


func _road_at(x: int, y: int) -> bool:
	return x >= 0 and x < COLS and y >= 0 and y < ROWS and sim.road[y * COLS + x] > 0


func _rail_at(x: int, y: int) -> bool:
	return x >= 0 and x < COLS and y >= 0 and y < ROWS and sim.rail[y * COLS + x] > 0


func _tram_at(x: int, y: int) -> bool:
	return _rail_at(x, y) or (x >= 0 and x < COLS and y >= 0 and y < ROWS and sim.stop[y * COLS + x] > 0)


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


## A band of `width` px running along cell edge `d`, `off` px in from the outer edge.
func _strip(base: Vector2, d: int, off: float, width: float, col: Color) -> void:
	match d:
		0:
			draw_rect(Rect2(base.x, base.y + off, CELL, width), col)
		1:
			draw_rect(Rect2(base.x + CELL - off - width, base.y, width, CELL), col)
		2:
			draw_rect(Rect2(base.x, base.y + CELL - off - width, CELL, width), col)
		3:
			draw_rect(Rect2(base.x + off, base.y, width, CELL), col)


## Kerb + pavement along an edge where the road meets grass: paving slabs with joints, a raised kerb lip,
## the kerb face in shadow and a darker gutter strip on the asphalt.
func _curb(base: Vector2, d: int, x: int, y: int) -> void:
	var tone: float = (Art.hash2(x, y, 40 + d) - 0.5) * 0.05
	var walk := Color(C_WALK.r + tone, C_WALK.g + tone, C_WALK.b + tone)
	_strip(base, d, 0.0, 4.6, walk)
	_strip(base, d, 0.0, 1.0, walk.lightened(0.16))
	# slab joints
	var horiz: bool = d == 0 or d == 2
	for k in 3:
		var along: float = 4.0 + float(k) * 12.5 + (Art.hash2(x, y, 44) - 0.5) * 3.0
		if horiz:
			var yy: float = base.y + (0.0 if d == 0 else CELL - 4.6)
			draw_line(Vector2(base.x + along, yy + 1.0), Vector2(base.x + along, yy + 4.6), Color(0, 0, 0, 0.17), 0.8)
		else:
			var xx: float = base.x + (0.0 if d == 3 else CELL - 4.6)
			draw_line(Vector2(xx + 1.0, base.y + along), Vector2(xx + 4.6, base.y + along), Color(0, 0, 0, 0.17), 0.8)
	_strip(base, d, 4.6, 1.3, walk.lightened(0.3))            # kerb lip catching the light
	_strip(base, d, 5.9, 1.0, Color(0, 0, 0, 0.5))            # kerb face in shade
	_strip(base, d, 6.9, 2.4, Color(0, 0, 0, 0.17))           # gutter


func _draw_roads() -> void:
	# pass 1: soft ambient shadow around the road so it reads as slightly raised
	for y in range(part.position.y, part.end.y):
		for x in range(part.position.x, part.end.x):
			if not _road_at(x, y) or sim.ctrl[y * COLS + x] == 3:
				continue
			var base := Vector2(x * CELL, y * CELL)
			for d in 4:
				var nx: int = x + [0, 1, 0, -1][d]
				var ny: int = y + [-1, 0, 1, 0][d]
				if _road_at(nx, ny) or _is_water(nx, ny) or _tram_at(nx, ny):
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
	for y in range(part.position.y, part.end.y):
		for x in range(part.position.x, part.end.x):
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
						if _rail_at(nx, ny):
							TramArt.joint(self, Vector2i(x, y), d)
						else:
							_curb(base, d, x, y)
				# asphalt grain, tyre-worn lanes, cracks, patches
				draw_texture_rect_region(_asph, r, Rect2((x % 32) * 19, (y % 16) * 19, 19, 19), Color(1, 1, 1, 1))
				var wear := Color(0, 0, 0, 0.09)
				if _road_at(x + 1, y) or _road_at(x - 1, y):
					draw_rect(Rect2(base.x, base.y + 9.0, CELL, 4.0), wear)
					draw_rect(Rect2(base.x, base.y + CELL - 13.0, CELL, 4.0), wear)
				if _road_at(x, y + 1) or _road_at(x, y - 1):
					draw_rect(Rect2(base.x + 9.0, base.y, 4.0, CELL), wear)
					draw_rect(Rect2(base.x + CELL - 13.0, base.y, 4.0, CELL), wear)
				var hz: float = Art.hash2(x, y, 11)
				if hz > 0.9:
					var p0 := base + Vector2(6.0 + Art.hash2(x, y, 12) * 10.0, 6.0 + Art.hash2(x, y, 13) * 10.0)
					var p1 := p0 + Vector2(6.0, 4.0 + Art.hash2(x, y, 14) * 5.0)
					var p2 := p1 + Vector2(5.0 + Art.hash2(x, y, 15) * 4.0, 3.0)
					draw_polyline(PackedVector2Array([p0, p1, p2]), Color(0.05, 0.05, 0.07, 0.55), 1.0)
					draw_line(p1, p1 + Vector2(-3.0, 5.0), Color(0.05, 0.05, 0.07, 0.4), 0.8)
				elif hz < 0.07:
					var pc := base + Vector2(8.0 + Art.hash2(x, y, 16) * 12.0, 8.0 + Art.hash2(x, y, 17) * 12.0)
					draw_rect(Rect2(pc, Vector2(10, 8)), Color(0.0, 0.0, 0.0, 0.17))
					draw_rect(Rect2(pc, Vector2(10, 8)), Color(1, 1, 1, 0.05), false, 1.0)
				elif hz > 0.55 and hz < 0.58 and sim.fixed[i] == 0:
					draw_circle(c_of(x, y), 4.2, Color(0.1, 0.1, 0.12, 0.6))   # manhole
					draw_circle(c_of(x, y), 3.3, Color(0.3, 0.3, 0.33, 0.7))
					draw_line(c_of(x, y) + Vector2(-2.4, 0), c_of(x, y) + Vector2(2.4, 0), Color(0.1, 0.1, 0.12, 0.7), 0.8)
					draw_line(c_of(x, y) + Vector2(0, -2.4), c_of(x, y) + Vector2(0, 2.4), Color(0.1, 0.1, 0.12, 0.7), 0.8)
			if sim.ctrl[i] != 3:
				var ho: float = Art.hash2(x, y, 21)
				if ho > 0.3 and ho < 0.42:        # oil drips where cars idle
					for q in 3:
						draw_circle(base + Vector2(14.0 + Art.hash2(x, y, 22 + q) * 10.0, 14.0 + Art.hash2(x, y, 26 + q) * 10.0), 1.2 + Art.hash2(x, y, 30 + q) * 1.6, Color(0.02, 0.02, 0.03, 0.16))
				elif ho > 0.8 and ho < 0.88:      # tar-filled seam across the lane
					var sy: float = 10.0 + Art.hash2(x, y, 23) * 18.0
					draw_polyline(PackedVector2Array([base + Vector2(2.0, sy), base + Vector2(13.0, sy + 1.4), base + Vector2(25.0, sy - 0.8), base + Vector2(36.0, sy + 1.0)]), Color(0.03, 0.03, 0.04, 0.4), 1.2)
				elif ho > 0.62 and ho < 0.68:     # storm drain at the kerb
					for d in 4:
						if not _road_at(x + [0, 1, 0, -1][d], y + [-1, 0, 1, 0][d]) and not _rail_at(x + [0, 1, 0, -1][d], y + [-1, 0, 1, 0][d]):
							var gc := base + Vector2(CELL * 0.5, CELL * 0.5) + Vector2([0.0, 1.0, 0.0, -1.0][d], [-1.0, 0.0, 1.0, 0.0][d]) * 13.0
							var along2 := Vector2([1.0, 0.0, 1.0, 0.0][d], [0.0, 1.0, 0.0, 1.0][d])
							var gsz := Vector2(10.0, 3.2) if along2.x > 0.5 else Vector2(3.2, 10.0)
							draw_rect(Rect2(gc - gsz * 0.5, gsz), Color(0.06, 0.06, 0.08, 0.85))
							for q in 4:
								var gq: Vector2 = gc + along2 * (-3.6 + float(q) * 2.4)
								draw_line(gq - Vector2(along2.y, along2.x) * 1.3, gq + Vector2(along2.y, along2.x) * 1.3, Color(0.5, 0.52, 0.56, 0.7), 0.8)
							break
			var c := base + Vector2(CELL * 0.5, CELL * 0.5)
			if sim.fixed[i] == 1 and sim.ctrl[i] != 3:
				# pre-built roads: paved with setts / cobbles
				for k in 9:
					var kx: float = 4.0 + float(k % 3) * 11.0 + (Art.hash2(x, y, 60 + k) - 0.5) * 3.0
					var ky: float = 4.0 + float(k / 3) * 11.0 + (Art.hash2(x, y, 70 + k) - 0.5) * 3.0
					draw_rect(Rect2(base + Vector2(kx, ky), Vector2(8, 7)), Color(1, 0.92, 0.75, 0.05), false, 1.0)
			if sim.ctrl[i] != 3:
				_markings(x, y, c, ave)


## Centre lines from the middle of the tile to every side that has a road; junctions stay free of paint.
func _markings(x: int, y: int, c: Vector2, ave: bool) -> void:
	var i: int = y * COLS + x
	if sim.ctrl[i] == 2 or sim.is_junction(i) or sim.oneway[i] > 0:
		return
	var h := CELL * 0.5
	for d in 4:
		var dv := Vector2([0.0, 1.0, 0.0, -1.0][d], [-1.0, 0.0, 1.0, 0.0][d])
		if not _road_at(x + int(dv.x), y + int(dv.y)):
			continue
		if ave:
			var pv := Vector2(-dv.y, dv.x) * 1.5
			for s in [-1.0, 1.0]:
				draw_line(c + pv * s, c + dv * h + pv * s, Color(1.0, 0.82, 0.25, 0.9), 1.6)
		else:
			var col := Color(0.92, 0.93, 0.96, 0.6)
			draw_line(c, c + dv * 3.2, col, 1.8)
			draw_line(c + dv * 9.5, c + dv * 15.9, col, 1.8)


func _draw_static_controls() -> void:
	for y in range(part.position.y, part.end.y):
		for x in range(part.position.x, part.end.x):
			var i: int = y * COLS + x
			if sim.road[i] == 0:
				continue
			var c := Vector2((x + 0.5) * CELL, (y + 0.5) * CELL)
			var ct: int = sim.ctrl[i]
			var ow: int = sim.oneway[i]
			if ow > 0 and ct != 3:
				BridgeArt.arrow(self, c, ow - 1)
			if ct == 1:
				_zebras(x, y, c)
			elif ct == 0 and sim.is_junction(i):
				_zebras(x, y, c, 0.4, true)
			elif ct == 2:
				draw_circle(c, 18.0, Color(0.62, 0.66, 0.74))
				draw_circle(c, 16.5, Color(0.18, 0.19, 0.22))
				draw_arc(c, 11.5, 0, TAU, 32, Color(1, 1, 1, 0.35), 1.2)
				draw_circle(c, 9.0, Color(0.64, 0.64, 0.6))
				draw_circle(c, 7.6, Color(0.28, 0.5, 0.26))
				Art.tree(self, c + Vector2(0, 5.5), 6.5, 0.5, "meadow", "bush")
				for k in 4:
					var a := k * PI * 0.5 + 0.4
					draw_circle(c + Vector2(cos(a), sin(a)) * 13.8, 1.7, Color(1, 1, 1, 0.9))


func _zebras(x: int, y: int, c: Vector2, alpha: float = 0.6, open_arms_only: bool = false) -> void:
	var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for d in 4:
		var dv: Vector2i = dirs[d]
		if not _road_at(x + dv.x, y + dv.y):
			continue
		if open_arms_only and sim.is_junction((y + dv.y) * COLS + x + dv.x):
			continue      # crossings only where a quiet street meets the junction, not inside a dense grid
		var along := Vector2(dv.x, dv.y)
		var perp := Vector2(-dv.y, dv.x)
		var p0 := c + along * 14.0
		for k in range(-2, 3):
			var q := p0 + perp * (k * 4.2)
			draw_line(q - along * 2.6, q + along * 2.6, Color(1, 1, 1, alpha), 2.2)
