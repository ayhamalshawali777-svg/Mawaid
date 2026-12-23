extends Node2D
## Static ground: textured grass / sand / snow, shaded water with beaches, small ground details and rocks.
## Drawn once (the terrain never changes during a level), so it can be as detailed as we like.

const D = preload("res://scripts/core/data.gd")
const WaterLayer = preload("res://scripts/game/water_layer.gd")
const Art = preload("res://scripts/game/art.gd")
const CELL := D.CELL
const COLS := D.COLS
const ROWS := D.ROWS
const MAP_W := D.COLS * D.CELL
const MAP_H := D.ROWS * D.CELL

# [shadow, mid, light, patch tint] per theme
const PAL := {
	"meadow": [Color(0.2, 0.4, 0.16), Color(0.32, 0.54, 0.24), Color(0.44, 0.64, 0.3), Color(0.12, 0.3, 0.1)],
	"autumn": [Color(0.4, 0.38, 0.15), Color(0.56, 0.5, 0.2), Color(0.68, 0.58, 0.26), Color(0.45, 0.22, 0.08)],
	"oldtown": [Color(0.26, 0.37, 0.25), Color(0.36, 0.48, 0.32), Color(0.46, 0.57, 0.38), Color(0.2, 0.28, 0.2)],
	"desert": [Color(0.7, 0.54, 0.32), Color(0.83, 0.68, 0.43), Color(0.93, 0.8, 0.56), Color(0.62, 0.42, 0.24)],
	"snow": [Color(0.74, 0.82, 0.92), Color(0.88, 0.93, 0.98), Color(0.98, 1.0, 1.0), Color(0.62, 0.74, 0.9)],
}
const SAND := {
	"meadow": Color(0.82, 0.74, 0.54), "autumn": Color(0.74, 0.64, 0.42), "oldtown": Color(0.68, 0.65, 0.58),
	"desert": Color(0.9, 0.78, 0.5), "snow": Color(0.92, 0.95, 1.0),
}

var sim
var theme := "meadow"
var build_ref = null
var _tex_base: NoiseTexture2D
var _tex_patch: NoiseTexture2D
var _tex_grain: NoiseTexture2D
var _tex_water: NoiseTexture2D
var _wdist := PackedInt32Array()


## Rocks live in their own node so one can disappear (the excavation crew breaks it) without redrawing the whole ground.
class RockNode extends Node2D:
	var sim
	var theme := "meadow"
	var _cv := -1

	func _process(_d: float) -> void:
		var b = get_parent().build_ref
		var cv: int = b.clear_ver if b != null else 0
		if cv != _cv:
			_cv = cv
			queue_redraw()

	func _draw() -> void:
		for i in sim.NCELLS:
			if sim.terrain[i] == 2:
				var x: int = i % D.COLS
				var y: int = i / D.COLS
				Art.rock(self, Vector2((x + 0.5) * D.CELL, (y + 0.55) * D.CELL), theme)


func setup(s) -> void:
	sim = s
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	theme = str(s.st.get("theme", "meadow"))
	var rn := RockNode.new()
	rn.sim = s
	rn.theme = theme
	add_child(rn)
	var pal: Array = PAL.get(theme, PAL["meadow"])
	_tex_base = _noise(608, 304, 0.011, 4, 11, _ramp([0.0, 0.5, 1.0], [pal[0], pal[1], pal[2]]))
	_tex_patch = _noise(608, 304, 0.03, 3, 29, _ramp([0.0, 0.55, 1.0], [Color(pal[3].r, pal[3].g, pal[3].b, 0.0), Color(pal[3].r, pal[3].g, pal[3].b, 0.0), Color(pal[3].r, pal[3].g, pal[3].b, 0.34)]))
	_tex_grain = _noise(1216, 608, 0.5, 1, 5, _ramp([0.0, 0.5, 1.0], [Color(0, 0, 0, 0.09), Color(0.5, 0.5, 0.5, 0.0), Color(1, 1, 1, 0.1)]), FastNoiseLite.TYPE_SIMPLEX)
	_tex_water = _noise(608, 304, 0.03, 3, 77, _ramp([0.0, 0.5, 1.0], [Color(0.0, 0.1, 0.3, 0.35), Color(0.1, 0.3, 0.5, 0.0), Color(0.6, 0.85, 1.0, 0.32)]))
	for t in [_tex_base, _tex_patch, _tex_grain, _tex_water]:
		t.changed.connect(queue_redraw)
	_compute_water_dist()
	var wl := WaterLayer.new()
	wl.setup(s, _wdist)
	add_child(wl)


func _ramp(offs: Array, cols: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(cols)
	return g


func _noise(w: int, h: int, freq: float, oct: int, sd: int, ramp: Gradient, nt: int = FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = nt as FastNoiseLite.NoiseType
	n.frequency = freq
	n.fractal_octaves = oct
	n.seed = sd + int(sim.st.get("id", 0)) * 13
	var t := NoiseTexture2D.new()
	t.noise = n
	t.width = w
	t.height = h
	t.color_ramp = ramp
	t.seamless = false
	return t


func _compute_water_dist() -> void:
	_wdist.resize(COLS * ROWS)
	_wdist.fill(0)
	var q: Array = []
	for i in COLS * ROWS:
		if sim.terrain[i] == 3:
			_wdist[i] = 99                  # outside the stage area: not shore
		elif sim.terrain[i] != 1:
			_wdist[i] = 0
			q.append(i)
		else:
			_wdist[i] = 99
	var head := 0
	while head < q.size():
		var c: int = q[head]
		head += 1
		var x: int = c % COLS
		var y: int = c / COLS
		for d in 4:
			var nx: int = x + [1, -1, 0, 0][d]
			var ny: int = y + [0, 0, 1, -1][d]
			if nx < 0 or ny < 0 or nx >= COLS or ny >= ROWS:
				continue
			var ni: int = ny * COLS + nx
			if sim.terrain[ni] == 1 and _wdist[ni] > _wdist[c] + 1:
				_wdist[ni] = _wdist[c] + 1
				q.append(ni)


func _is_water(x: int, y: int) -> bool:
	return x >= 0 and x < COLS and y >= 0 and y < ROWS and sim.terrain[y * COLS + x] == 1


func _draw() -> void:
	if sim == null:
		return
	var pal: Array = PAL.get(theme, PAL["meadow"])
	draw_rect(Rect2(0, 0, MAP_W, MAP_H), pal[1])
	var full := Rect2(0, 0, MAP_W, MAP_H)
	draw_texture_rect(_tex_base, full, false)
	draw_texture_rect(_tex_patch, full, false)
	draw_texture_rect(_tex_grain, full, false)
	_draw_water()
	_draw_land_details(pal)
	_draw_beaches()


func _draw_water() -> void:
	var deep := Color(0.1, 0.32, 0.55)
	var shallow := Color(0.3, 0.64, 0.8)
	if theme == "desert":
		deep = Color(0.12, 0.42, 0.55)
		shallow = Color(0.35, 0.78, 0.8)
	elif theme == "snow":
		deep = Color(0.16, 0.34, 0.52)
		shallow = Color(0.5, 0.74, 0.86)
	elif theme == "autumn":
		deep = Color(0.14, 0.3, 0.4)
		shallow = Color(0.34, 0.56, 0.62)
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.terrain[i] != 1:
				continue
			var r := Rect2(x * CELL, y * CELL, CELL, CELL)
			var d: int = _wdist[i]
			var col: Color = deep.lerp(shallow, clampf(1.0 - float(d - 1) * 0.38, 0.0, 1.0) * 0.8)
			draw_rect(r, col)
			draw_texture_rect_region(_tex_water, r, Rect2(x * 19, y * 19, 19, 19))
	# soft shallow gradients along the shore (overlap neighbouring cells for a smooth fade)
	for y in ROWS:
		for x in COLS:
			if not _is_water(x, y):
				continue
			var base := Vector2(x * CELL, y * CELL)
			for d in 4:
				var nx: int = x + [0, 1, 0, -1][d]
				var ny: int = y + [-1, 0, 1, 0][d]
				if _is_water(nx, ny) or nx < 0 or nx >= COLS or ny < 0 or ny >= ROWS or sim.terrain[ny * COLS + nx] == 3:
					continue
				for k in 4:
					_edge(base, d, 18.0 - float(k) * 4.5, Color(shallow.r, shallow.g, shallow.b, 0.16))
				# (the animated foam is drawn by WaterLayer)


func _draw_beaches() -> void:
	var sand: Color = SAND.get(theme, SAND["meadow"])
	for y in ROWS:
		for x in COLS:
			if _is_water(x, y):
				continue
			var base := Vector2(x * CELL, y * CELL)
			for d in 4:
				var nx: int = x + [0, 1, 0, -1][d]
				var ny: int = y + [-1, 0, 1, 0][d]
				if not _is_water(nx, ny):
					continue
				_edge(base, d, 9.0, Color(sand.r, sand.g, sand.b, 0.4))
				_edge(base, d, 6.5, sand)
				_edge(base, d, 5.0, sand.lightened(0.12))
				_edge(base, d, 1.6, sand.darkened(0.22))    # wet sand next to the water
				# pebbles
				for k in 3:
					var t: float = 3.0 + Art.hash2(x * 4 + d, y, 300 + k) * (CELL - 6.0)
					var off: float = 2.0 + Art.hash2(x, y * 4 + d, 310 + k) * 4.0
					var p := base
					match d:
						0:
							p += Vector2(t, off)
						1:
							p += Vector2(CELL - off, t)
						2:
							p += Vector2(t, CELL - off)
						3:
							p += Vector2(off, t)
					draw_circle(p, 0.9 + Art.hash2(x, y, 320 + k) * 0.8, sand.darkened(0.15 + Art.hash2(x, y, 330 + k) * 0.2))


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


func _draw_land_details(pal: Array) -> void:
	var light: Color = pal[2]
	var shade: Color = pal[0]
	for y in ROWS:
		for x in COLS:
			var i: int = y * COLS + x
			if sim.terrain[i] == 1 or sim.terrain[i] == 3:
				continue
			var ox: float = x * CELL
			var oy: float = y * CELL
			var n: float = Art.hash2(x, y, 1)
			match theme:
				"desert":
					# wind ripples, pebbles, cracks
					if n < 0.4:
						var rx: float = ox + 4.0 + Art.hash2(x, y, 10) * 22.0
						var ry: float = oy + 6.0 + Art.hash2(x, y, 20) * 26.0
						var rl: float = 9.0 + Art.hash2(x, y, 25) * 8.0
						var ra: float = (Art.hash2(x, y, 26) - 0.5) * 0.5
						draw_arc(Vector2(rx, ry), rl, 3.5 + ra, 5.6 + ra, 10, Color(shade.r, shade.g, shade.b, 0.35), 1.6)
						draw_arc(Vector2(rx + 1.0, ry + 1.8), rl, 3.5 + ra, 5.6 + ra, 10, Color(light.r, light.g, light.b, 0.5), 1.2)
					if n > 0.55:
						var p := Vector2(ox + 6.0 + Art.hash2(x, y, 5) * 26.0, oy + 6.0 + Art.hash2(x, y, 6) * 26.0)
						draw_circle(p, 1.6, Color(0.55, 0.42, 0.3, 0.8))
						draw_circle(p + Vector2(-0.4, -0.4), 1.0, Color(0.75, 0.62, 0.48, 0.8))
					if n > 0.9:
						var q := Vector2(ox + 8.0 + Art.hash2(x, y, 7) * 20.0, oy + 8.0 + Art.hash2(x, y, 8) * 20.0)
						draw_line(q, q + Vector2(6, 3), shade.darkened(0.2), 1.0)
						draw_line(q + Vector2(3, 1.5), q + Vector2(4, 6), shade.darkened(0.2), 1.0)
					if n < 0.12:
						_dry_tuft(Vector2(ox + 6.0 + Art.hash2(x, y, 40) * 26.0, oy + 12.0 + Art.hash2(x, y, 41) * 22.0))
				"snow":
					# bluish drifts and glitter
					if n < 0.3:
						var rx2: float = ox + 4.0 + Art.hash2(x, y, 10) * 24.0
						var ry2: float = oy + 8.0 + Art.hash2(x, y, 20) * 24.0
						var rl2: float = 12.0 + Art.hash2(x, y, 25) * 8.0
						var ra2: float = (Art.hash2(x, y, 26) - 0.5) * 0.6
						draw_arc(Vector2(rx2, ry2), rl2, 0.5 + ra2, 2.4 + ra2, 12, Color(0.6, 0.72, 0.9, 0.22), 2.4)
						draw_arc(Vector2(rx2, ry2 - 1.5), rl2, 0.5 + ra2, 2.4 + ra2, 12, Color(1, 1, 1, 0.5), 1.2)
					for k in 3:
						var gp := Vector2(ox + 3.0 + Art.hash2(x, y, 50 + k) * 32.0, oy + 3.0 + Art.hash2(x, y, 60 + k) * 32.0)
						draw_circle(gp, 0.8, Color(1, 1, 1, 0.95))
					if n > 0.88:
						_dry_tuft(Vector2(ox + 8.0 + Art.hash2(x, y, 40) * 22.0, oy + 14.0 + Art.hash2(x, y, 41) * 18.0))
				"autumn":
					for k in 2:
						var lp := Vector2(ox + 3.0 + Art.hash2(x, y, 70 + k) * 32.0, oy + 3.0 + Art.hash2(x, y, 80 + k) * 32.0)
						var lc: Color = Art.AUTUMN_LEAVES[int(Art.hash2(x, y, 90 + k) * 5.0) % 5]
						draw_set_transform(lp, Art.hash2(x, y, 95 + k) * TAU, Vector2(1.0, 0.55))
						draw_circle(Vector2.ZERO, 2.0, lc)
						draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					_blades(x, y, ox, oy, light.lightened(0.05), shade, 3)
					if n > 0.95:
						_mushroom(Vector2(ox + 10.0 + Art.hash2(x, y, 5) * 18.0, oy + 12.0 + Art.hash2(x, y, 6) * 18.0))
				"oldtown":
					_blades(x, y, ox, oy, light, shade, 3)
					if n > 0.8:
						draw_circle(Vector2(ox + 6.0 + Art.hash2(x, y, 5) * 26.0, oy + 6.0 + Art.hash2(x, y, 6) * 26.0), 1.3, Color(1, 0.95, 0.5))
				_:
					_blades(x, y, ox, oy, light, shade, 4)
					if n > 0.84:
						var fc: Color = [Color(1, 1, 1), Color(1.0, 0.85, 0.3), Color(0.95, 0.5, 0.7), Color(0.7, 0.55, 1.0)][int(n * 100.0) % 4]
						var fp := Vector2(ox + 6.0 + Art.hash2(x, y, 5) * 26.0, oy + 6.0 + Art.hash2(x, y, 6) * 26.0)
						for k in 3:
							var fo := Vector2(Art.hash2(x, y, 100 + k) - 0.5, Art.hash2(x, y, 110 + k) - 0.5) * 9.0
							draw_circle(fp + fo, 1.5, fc)
							draw_circle(fp + fo, 0.6, Color(1, 0.85, 0.2))
					elif n < 0.08:
						var cp := Vector2(ox + 8.0 + Art.hash2(x, y, 5) * 22.0, oy + 8.0 + Art.hash2(x, y, 6) * 22.0)
						for k in 3:
							draw_circle(cp + Vector2(cos(float(k) * 2.1), sin(float(k) * 2.1)) * 2.2, 2.0, shade.lightened(0.18))


func _blades(x: int, y: int, ox: float, oy: float, light: Color, shade: Color, count: int) -> void:
	for k in count:
		var bx: float = ox + 3.0 + Art.hash2(x, y, 10 + k) * (CELL - 6.0)
		var by: float = oy + 7.0 + Art.hash2(x, y, 20 + k) * (CELL - 10.0)
		var h: float = 3.0 + Art.hash2(x, y, 30 + k) * 3.0
		draw_line(Vector2(bx, by), Vector2(bx + 1.8, by - h), light, 1.1)
		draw_line(Vector2(bx + 2.0, by + 0.5), Vector2(bx + 1.0, by - h + 0.8), shade.lightened(0.1), 1.1)
		draw_line(Vector2(bx - 1.6, by + 0.5), Vector2(bx - 2.4, by - h + 1.2), light.darkened(0.12), 1.0)


func _dry_tuft(p: Vector2) -> void:
	var c := Color(0.55, 0.48, 0.28)
	for k in 5:
		var a: float = -PI / 2.0 + (float(k) - 2.0) * 0.4
		draw_line(p, p + Vector2(cos(a), sin(a)) * 5.0, c, 1.0)


func _mushroom(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(-0.7, 0), Vector2(1.4, 3)), Color(0.9, 0.86, 0.75))
	draw_circle(p + Vector2(0, -0.5), 2.6, Color(0.8, 0.25, 0.18))
	draw_circle(p + Vector2(-0.8, -1.2), 0.6, Color(1, 1, 1))
