extends Control
## A small picture with rounded corners, e.g. the map of a stage. It is drawn once with the art of the game and then shown as
## one rectangle. Pictures are kept for the whole session.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const S = preload("res://scripts/game/sprites.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const Ground = preload("res://scripts/game/ground_layer.gd")
const SHARP := 1.5

static var _pics := {}             # key -> ImageTexture (null while it is being drawn)
var key := ""
var fn: Callable                   # draws the picture: fn(canvas_item, size)
var gray := false
var radius := 12.0


class Canvas extends Node2D:
	var fn: Callable
	var size := Vector2.ZERO

	func _draw() -> void:
		fn.call(self, size)


func _init(k: String, px: Vector2, f: Callable, locked: bool = false) -> void:
	key = "%s %dx%d" % [k, int(px.x), int(px.y)]
	fn = f
	gray = locked
	custom_minimum_size = px
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	if not _pics.has(key) and DisplayServer.get_name() != "headless":
		_pics[key] = null
		_bake()


func _process(_delta: float) -> void:
	if _pics.get(key) != null:
		queue_redraw()
		set_process(false)


func _bake() -> void:
	var n := Canvas.new()
	n.fn = fn
	n.size = custom_minimum_size
	n.scale = Vector2(SHARP, SHARP)
	var img: Image = await S.render(get_tree().root, n, Vector2i(custom_minimum_size * SHARP))
	if img == null:
		_pics.erase(key)
		return
	_round(img, radius * SHARP)
	_pics[key] = ImageTexture.create_from_image(img)


static func _round(img: Image, r: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in int(ceil(r)):
		for x in int(ceil(r)):
			var a := clampf(r + 0.5 - Vector2(r - x - 0.5, r - y - 0.5).length(), 0.0, 1.0)
			if a < 1.0:
				for p in [Vector2i(x, y), Vector2i(w - 1 - x, y), Vector2i(x, h - 1 - y), Vector2i(w - 1 - x, h - 1 - y)]:
					var c := img.get_pixelv(p)
					img.set_pixelv(p, Color(c.r, c.g, c.b, a))


func _draw() -> void:
	var t: ImageTexture = _pics.get(key)
	var rc := Rect2(Vector2.ZERO, size)
	if t == null:
		Icons.rr(self, rc, Color(0.24, 0.3, 0.38), radius)
	else:
		draw_texture_rect(t, rc, false, Color(0.62, 0.66, 0.74) if gray else Color.WHITE)
	if gray:
		Icons.rr(self, rc, Color(0.16, 0.2, 0.27, 0.35), radius)


# ------------------------------------------------------------------ what can be shown
## The map of a stage as the player will find it, seen from high above.
static func stage_map(s: Dictionary) -> Callable:
	return func(ci: CanvasItem, px: Vector2) -> void:
		var ar := Rect2(s["area"][0], s["area"][1], s["area"][2], s["area"][3])
		var k: float = maxf(px.x / ar.size.x, px.y / ar.size.y)
		var off: Vector2 = (px - ar.size * k) * 0.5 - ar.position * k
		var theme: String = str(s.get("theme", "meadow"))
		var pal: Array = Ground.PAL[theme]
		var night: bool = str(s["weather"]) in ["night", "nightfog", "storm"]
		var at := func(x: float, y: float, w: float, h: float) -> Rect2: return Rect2(off + Vector2(x, y) * k, Vector2(w, h) * k)
		ci.draw_rect(Rect2(Vector2.ZERO, px), pal[1])
		for i in 90:
			var p := Vector2(Art.hash2(i, 1, 5) * px.x, Art.hash2(i, 2, 5) * px.y)
			ci.draw_circle(p, k * (0.5 + Art.hash2(i, 3, 5)), Color((pal[2] as Color), 0.2) if i % 2 == 0 else Color((pal[0] as Color), 0.2))
		for w in s["water"]:
			ci.draw_rect((at.call(w[0], w[1], w[2], w[3]) as Rect2).grow(k * 0.22), Ground.SAND[theme])
		for w in s["water"]:
			ci.draw_rect(at.call(w[0], w[1], w[2], w[3]), Color(0.5, 0.72, 0.86) if theme == "snow" else Color(0.22, 0.52, 0.7))
		for r in s["rocks"]:
			var rr: Rect2 = at.call(r[0], r[1], 1, 1)
			ci.draw_circle(rr.get_center() + Vector2(k, k) * 0.08, k * 0.36, Color(0, 0, 0, 0.2))
			ci.draw_circle(rr.get_center(), k * 0.33, Color(0.55, 0.54, 0.53))
		var road := {}
		for r in s.get("roads", []) + s.get("bridges", []):
			road[Vector2i(r[0], r[1])] = true
		for pass_i in 2:
			var hw: float = 0.42 if pass_i == 0 else 0.33
			var col := Color(0.8, 0.79, 0.75) if pass_i == 0 else Color(0.28, 0.29, 0.33)
			for c in road:
				ci.draw_rect(at.call(c.x + 0.5 - hw, c.y + 0.5 - hw, hw * 2.0, hw * 2.0), col)
				if road.has(c + Vector2i(1, 0)):
					ci.draw_rect(at.call(c.x + 0.5, c.y + 0.5 - hw, 1.0, hw * 2.0), col)
				if road.has(c + Vector2i(0, 1)):
					ci.draw_rect(at.call(c.x + 0.5 - hw, c.y + 0.5, hw * 2.0, 1.0), col)
		for i in 70:                                      # trees on free ground
			var tc := Vector2(ar.position.x + Art.hash2(i, 5, int(s["id"])) * ar.size.x, ar.position.y + Art.hash2(i, 6, int(s["id"])) * ar.size.y)
			var ok: bool = not road.has(Vector2i(tc))
			for w in s["water"]:
				if Rect2(w[0], w[1], w[2], w[3]).grow(0.4).has_point(tc):
					ok = false
			if ok:
				var q: Vector2 = off + tc * k
				var leaf: Color = {"meadow": Color(0.2, 0.42, 0.16), "autumn": Color(0.78, 0.42, 0.14), "oldtown": Color(0.22, 0.38, 0.22), "desert": Color(0.42, 0.52, 0.26), "snow": Color(0.35, 0.5, 0.48)}[theme]
				ci.draw_circle(q + Vector2(1, 1.5), k * 0.3, Color(0, 0, 0, 0.2))
				ci.draw_circle(q, k * 0.29, leaf)
				ci.draw_circle(q - Vector2(k, k) * 0.07, k * 0.17, leaf.lightened(0.18))
		for h in s["houses"]:
			var hr: Rect2 = at.call(h[0] + 0.1, h[1] + 0.1, 0.8, 0.8)
			var roof: Color = Color(0.95, 0.97, 1.0) if theme == "snow" else (Color(0.9, 0.78, 0.58) if theme == "desert" else Color(0.8, 0.34, 0.22))
			ci.draw_rect(Rect2(hr.position + Vector2(1.5, 2.5), hr.size), Color(0, 0, 0, 0.28))
			ci.draw_rect(hr, Color(0.93, 0.88, 0.78))
			ci.draw_rect(Rect2(hr.position, Vector2(hr.size.x, hr.size.y * 0.62)), roof)
			ci.draw_rect(Rect2(hr.position + Vector2(0, hr.size.y * 0.28), Vector2(hr.size.x, 1.0)), roof.darkened(0.25))
			if night:
				ci.draw_rect(Rect2(hr.position + hr.size * Vector2(0.35, 0.7), hr.size * Vector2(0.3, 0.22)), Color(1.0, 0.85, 0.4))
		for g in s["garages"]:
			var gr: Rect2 = at.call(g[1] + 0.08, g[2] + 0.08, 1.84, 1.84)
			var gc: Color = D.TYPES[int(g[0])]["color"]
			ci.draw_rect(Rect2(gr.position + Vector2(2, 3), gr.size), Color(0, 0, 0, 0.28))
			ci.draw_rect(gr, Color(0.36, 0.38, 0.43))
			ci.draw_rect(Rect2(gr.position, Vector2(gr.size.x, gr.size.y * 0.66)), gc)
			ci.draw_rect(Rect2(gr.position, Vector2(gr.size.x, gr.size.y * 0.12)), gc.lightened(0.3))
			var ink := Color(0.1, 0.12, 0.18) if int(g[0]) == D.T_WASH else (Color(0.9, 0.12, 0.12) if int(g[0]) == D.T_ER else Color.WHITE)
			Icons.draw(ci, "t%d" % int(g[0]), gr.position + gr.size * Vector2(0.5, 0.38), gr.size.x * 0.2, ink)
		match str(s["weather"]):
			"night", "nightfog", "storm":
				ci.draw_rect(Rect2(Vector2.ZERO, px), Color(0.05, 0.08, 0.28, 0.42))
			"fog":
				ci.draw_rect(Rect2(Vector2.ZERO, px), Color(0.85, 0.88, 0.92, 0.3))
			"rain":
				ci.draw_rect(Rect2(Vector2.ZERO, px), Color(0.15, 0.25, 0.4, 0.22))
			"sand":
				ci.draw_rect(Rect2(Vector2.ZERO, px), Color(0.9, 0.65, 0.3, 0.25))


## A street corner of a region, drawn with its own houses and trees.
static func region_view(r: int, theme: String) -> Callable:
	return func(ci: CanvasItem, px: Vector2) -> void:
		var pal: Array = Ground.PAL[theme]
		ci.draw_rect(Rect2(Vector2.ZERO, px), pal[1])
		for i in 60:
			ci.draw_circle(Vector2(Art.hash2(i, 1, r) * px.x, Art.hash2(i, 2, r) * px.y), 6.0 + 14.0 * Art.hash2(i, 3, r), Color((pal[2] as Color), 0.22) if i % 2 == 0 else Color((pal[0] as Color), 0.2))
		var ry := px.y * 0.62
		if r == 1:
			ci.draw_rect(Rect2(px.x * 0.54, 0, 54, px.y), Ground.SAND[theme])
			ci.draw_rect(Rect2(px.x * 0.54 + 5, 0, 44, px.y), Color(0.22, 0.52, 0.7))
			ci.draw_rect(Rect2(px.x * 0.54, ry + 15, 54, 7), Color(0, 0, 0, 0.25))
		ci.draw_rect(Rect2(0, ry - 16, px.x, 32), Color(0.76, 0.75, 0.71))
		ci.draw_rect(Rect2(0, ry - 13, px.x, 26), Color(0.28, 0.29, 0.33))
		for i in 12:
			ci.draw_rect(Rect2(i * 22.0, ry - 0.8, 11, 1.6), Color(1, 1, 1, 0.7))
		if r == 1:
			ci.draw_rect(Rect2(px.x * 0.54 - 2, ry - 17, 58, 4), Color(0.88, 0.88, 0.85))
			ci.draw_rect(Rect2(px.x * 0.54 - 2, ry + 13, 58, 4), Color(0.88, 0.88, 0.85))
		var font := Tr.font()
		var gt: int = [0, 1, 2, 4, 3][r]
		var top := ry - 18.0
		Art.tree(ci, Vector2(px.x * 0.47, top - 6), 13.0, 0.3 + r * 0.1, theme)
		Art.house(ci, 12, top - 46.0, 46.0, 7 + r * 13, r == 2, theme)
		Art.garage(ci, px.x - 82.0, top - 72.0, 72.0, D.TYPES[gt]["color"], gt, font, theme)
		if r != 1:
			Art.house(ci, px.x * 0.33 + 4.0, top - 46.0, 46.0, 33 + r * 5, r == 2, theme)
		Art.tree(ci, Vector2(26, px.y - 3), 14.0, 0.62, theme)
		Art.tree(ci, Vector2(px.x * 0.4, px.y - 1), 12.0, 0.15, theme)
		Art.tree(ci, Vector2(px.x - 30, px.y - 2), 14.0, 0.8, theme)
		Art.car(ci, Vector2(px.x * 0.3, ry + 6.5), 0.0, D.TYPES[gt]["color"], false, 0.0, false, gt)
		Art.car(ci, Vector2(px.x * 0.74, ry - 6.5), PI, D.TYPES[(gt + 1) % 5]["color"], false, 0.0, false, (gt + 1) % 5)
		if r == 2:
			ci.draw_rect(Rect2(Vector2.ZERO, px), Color(0.05, 0.08, 0.28, 0.25))
