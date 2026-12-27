extends Node2D
## The town behind the menus: a quiet evening scene with traffic driving around it.
## The town itself is thousands of shapes, so it is drawn once into a picture; only the cars are drawn anew (a few calls).

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const S = preload("res://scripts/game/sprites.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const LoopPath = preload("res://scripts/ui/loop_path.gd")
const SCREEN := Vector2(1280, 720)
const HALF := 21.0                 # half width of a street
const CELL := 54.0
const LANE := 9.5
const CAR_SIZE := 1.45
const ROUND_TIME := 34.0           # seconds a car needs for one side loop; the big loop takes exactly twice as long
## [loop, start]: chosen so that no two cars ever meet where the loops cross
const CARS := [[0, 0.192], [0, 0.37], [0, 0.593], [0, 0.635], [0, 0.671], [0, 0.824], [0, 0.909], [1, 0.259], [1, 0.395], [1, 0.507],
	[1, 0.714], [2, 0.351], [2, 0.474], [2, 0.861], [2, 0.92]]

static var _pic: ImageTexture = null
static var _pic_k := 0.0
var _t := 0.0
var _busy := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	S.bake(self)
	_bake.call_deferred()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _bake() -> void:
	if DisplayServer.get_name() == "headless" or _busy:
		return
	var k: float = clampf(get_viewport().get_final_transform().get_scale().x, 1.0, 1.5)
	if _pic != null and _pic_k == k:
		return
	_busy = true
	var town := Node2D.new()
	town.scale = Vector2(k, k)
	town.add_child(Ground.new())
	var dusk := Shade.new()
	dusk.material = _blend(CanvasItemMaterial.BLEND_MODE_MUL)
	town.add_child(dusk)
	var lights := Lights.new()
	lights.material = _blend(CanvasItemMaterial.BLEND_MODE_ADD)
	town.add_child(lights)
	var img: Image = await S.render(self, town, Vector2i(SCREEN * k))
	_busy = false
	if img != null:
		img.convert(Image.FORMAT_RGB8)
		_pic = ImageTexture.create_from_image(img)
		_pic_k = k


static func _blend(mode: int) -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = mode as CanvasItemMaterial.BlendMode
	return m


func _draw() -> void:
	if _pic == null:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.12, 0.17, 0.24))
		return
	draw_texture_rect(_pic, Rect2(Vector2.ZERO, SCREEN), false)
	if not S.has_pictures():
		return
	for i in CARS.size():
		var ring: int = CARS[i][0]
		var rc: Rect2 = LoopPath.RINGS[ring]
		var u: float = _t / ROUND_TIME
		var at: Array = LoopPath.at(rc, (float(CARS[i][1]) + (u * 0.5 if ring == 0 else -u)) * LoopPath.length(rc))
		var ang: float = at[1] + (0.0 if ring == 0 else PI)
		var fwd := Vector2.from_angle(ang)
		var pos: Vector2 = at[0] + Vector2(-fwd.y, fwd.x) * LANE
		S.glow(self, pos + fwd * 34.0, 34.0, Color(1.0, 0.93, 0.65, 0.33))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_car(pos, ang, i % 5)
		S.glow(self, pos - fwd * 15.0, 9.0, Color(1.0, 0.15, 0.1, 0.5))


## Like S.car, a little larger and in the dim evening light.
func _car(pos: Vector2, ang: float, kind: int) -> void:
	var sz := Vector2(S.CAR_TILE) / S.CAR_PX * CAR_SIZE
	var dst := Rect2(-sz * 0.5, sz)
	var row := func(col: int, line: int) -> Rect2: return Rect2(Vector2(col * S.CAR_TILE.x, S.CAR_Y + line * S.CAR_TILE.y), S.CAR_TILE)
	for part in [[Vector2(3, 5), 6, 0, Color(1, 1, 1, 0.7)], [Vector2(0, 3), kind, 3, Color(0.6, 0.66, 0.85)], [Vector2.ZERO, kind, 0, Color(0.72, 0.78, 0.95)]]:
		draw_set_transform(pos + part[0], ang, Vector2.ONE)
		draw_texture_rect_region(S.tex, dst, row.call(part[1], part[2]), part[3], false, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ------------------------------------------------------------------ the picture
## Where things stand.
class Plan:
	## Where things stand: [kind, x, y, seed]; the two blocks inside the side loops are full of houses, the middle is a park.
	static func plots() -> Array:
		var out: Array = []
		var garages := [[76.0, 92.0, 0], [184.0, 416.0, 1], [980.0, 254.0, 2], [1088.0, 524.0, 4]]
		for g in garages:
			out.append(["garage", g[0], g[1], g[2]])
		for x0 in [76.0, 980.0]:
			for cy in 10:
				for cx in 4:
					var p := Vector2(x0 + cx * CELL, 92.0 + cy * CELL)
					var free := true
					for g in garages:
						if Rect2(g[0] - 1.0, g[1] - 1.0, CELL * 2.0, CELL * 2.0).has_point(p):
							free = false
					if not free:
						continue
					var h := Art.hash2(int(p.x), int(p.y), 31)
					out.append(["house" if h < 0.56 else ("trees" if h < 0.9 else "flowers"), p.x, p.y, int(h * 9973.0)])
		return out


	static func lamps() -> Array:
		var out: Array = []
		for x in range(110, 1250, 118):
			out.append(Vector2(x, 44 - HALF - 4.0))
			out.append(Vector2(x, 676 - HALF - 4.0))
		for x in [340, 940]:
			for y in range(130, 640, 118):
				out.append(Vector2(x + (HALF + 7.0) * (1 if x == 340 else -1), y))
		return out


class Ground extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.33, 0.52, 0.27))
		for y in 24:
			for x in 42:
				var n := Art.hash2(x, y, 4)
				draw_circle(Vector2(x * 31.0 + n * 24.0, y * 31.0 + Art.hash2(x, y, 5) * 24.0), 14.0 + n * 16.0, Color(0.24 + n * 0.2, 0.45 + n * 0.16, 0.2 + n * 0.1, 0.16))
		# the park in the middle: mown stripes, a pond
		for k in 13:
			draw_rect(Rect2(362.0 + k * 43.0, 66, 21.5, 588), Color(1, 1, 1, 0.035))
		_pond(Vector2(640, 610), 150.0)
		_streets()
		var things: Array = Plan.plots()
		for i in 44:                              # trees along the edges of the park and outside the big loop
			var a := Art.hash2(i, 1, 9)
			var b := Art.hash2(i, 2, 9)
			var p := Vector2(374.0 + a * 60.0 if i % 2 == 0 else 846.0 + a * 60.0, 110.0 + b * 530.0)
			things.append(["tree", p.x, p.y, int(b * 9973.0)])
		for i in 26:
			var a2 := Art.hash2(i, 3, 9)
			things.append(["tree", float(i) * 51.0 + a2 * 18.0, 14.0 + a2 * 3.0, i * 37])
			things.append(["tree", float(i) * 51.0 + a2 * 18.0, 720.0 + a2 * 8.0, i * 53])
		things.sort_custom(func(u, v): return float(u[2]) + _depth(u[0]) < float(v[2]) + _depth(v[0]))
		var font := Tr.font()
		for t in things:
			var p2 := Vector2(t[1], t[2])
			match str(t[0]):
				"garage":
					Art.garage(self, p2.x, p2.y, CELL * 2.0, D.TYPES[t[3]]["color"], t[3], font)
				"house":
					Art.house(self, p2.x, p2.y, CELL, t[3], true)
				"trees":
					Art.tree(self, p2 + Vector2(CELL * 0.32, CELL * 0.72), 15.0, Art.hash2(t[3], 1))
					Art.tree(self, p2 + Vector2(CELL * 0.72, CELL * 0.95), 13.0, Art.hash2(t[3], 2))
				"flowers":
					Art.flower_patch(self, p2 + Vector2(CELL * 0.35, CELL * 0.6), t[3], "meadow")
					Art.tree(self, p2 + Vector2(CELL * 0.7, CELL * 0.8), 14.0, Art.hash2(t[3], 3))
				"tree":
					Art.tree(self, p2, 14.0 + Art.hash2(t[3], 4) * 7.0, Art.hash2(t[3], 5))
		for l in Plan.lamps():
			Art.lamp(self, l)

	static func _depth(kind: String) -> float:
		return CELL * 2.0 if kind == "garage" else (0.0 if kind == "tree" else CELL)

	func _pond(c: Vector2, w: float) -> void:
		for step in [[1.0, Color(0.72, 0.66, 0.46)], [0.93, Color(0.24, 0.5, 0.64)], [0.8, Color(0.2, 0.45, 0.62)], [0.55, Color(0.17, 0.4, 0.58)]]:
			var pts := PackedVector2Array()
			for i in 48:
				var a := TAU * float(i) / 48.0
				var r: float = w * step[0] * (1.0 + 0.06 * sin(a * 3.0) + 0.04 * sin(a * 5.0 + 1.0))
				pts.append(c + Vector2(cos(a) * r, sin(a) * r * 0.32))
			draw_colored_polygon(pts, step[1])
		for i in 7:
			var q := c + Vector2((Art.hash2(i, 1, 3) - 0.5) * w * 1.3, (Art.hash2(i, 2, 3) - 0.5) * w * 0.4)
			draw_line(q, q + Vector2(16, 0), Color(1, 1, 1, 0.25), 1.5, true)

	func _streets() -> void:
		var shapes: Array = []
		for rc in LoopPath.RINGS:
			var pts := PackedVector2Array()
			var per := LoopPath.length(rc)
			for i in 241:
				pts.append(LoopPath.at(rc, per * float(i) / 240.0)[0])
			shapes.append(pts)
		for layer in [[HALF * 2.0 + 16.0, Color(0, 0, 0, 0.1)], [HALF * 2.0 + 11.0, Color(0.72, 0.71, 0.67)], [HALF * 2.0 + 5.0, Color(0.6, 0.59, 0.56)], [HALF * 2.0, Color(0.27, 0.28, 0.31)]]:
			for pts in shapes:
				draw_polyline(pts, layer[1], layer[0], true)
		for rc in LoopPath.RINGS:
			var per2 := LoopPath.length(rc)
			var d := 0.0
			while d < per2:
				var a: Array = LoopPath.at(rc, d)
				if absf((a[0] as Vector2).x - 340.0) > 60.0 and absf((a[0] as Vector2).x - 940.0) > 60.0 or absf((a[0] as Vector2).y - 360.0) < 240.0:
					var f := Vector2.from_angle(a[1])
					draw_line(a[0] - f * 6.0, a[0] + f * 6.0, Color(1, 1, 1, 0.55), 1.8, true)
				d += 24.0


## Evening light.
class Shade extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.42, 0.52, 0.76))


class Lights extends Node2D:
	func _draw() -> void:
		S.ensure()
		for l in Plan.lamps():
			S.glow(self, Art.lamp_head(l) + Vector2(0, 14), 62.0, Color(1.0, 0.75, 0.36, 0.42))
			S.glow(self, Art.lamp_head(l), 11.0, Color(1.0, 0.9, 0.65, 0.9))
		for p in Plan.plots():
			var at := Vector2(p[1], p[2])
			if p[0] == "house":
				S.glow(self, at + Vector2(CELL * 0.5, CELL * 0.8), 34.0, Color(1.0, 0.7, 0.3, 0.42))
			elif p[0] == "garage":
				var c: Color = D.TYPES[p[3]]["color"]
				S.glow(self, at + Vector2(CELL, CELL * 1.3), 92.0, Color(c.r, c.g, c.b, 0.34))
				S.glow(self, at + Vector2(CELL, CELL * 0.6), 50.0, Color(1, 0.95, 0.85, 0.25))
