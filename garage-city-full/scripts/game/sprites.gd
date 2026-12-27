extends RefCounted
## Sprite bank for everything that is drawn anew every frame.
## Circles, rings and polygons cost one draw call (and one GPU buffer) each; textured rectangles from ONE shared texture are
## batched into a single call however many there are. So the moving parts of the game use this bank:
##   dot / ring / arc / box / rr / glow   simple shapes, drawn from a small image made at start (works everywhere)
##   car / icon                           pictures of the vector art in art.gd / icons.gd, rendered once by bake()
## Until bake() has finished (or without a screen, e.g. in the headless tests) car and icon fall back to the vector art.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const Icons = preload("res://scripts/ui/icons.gd")

const SIZE := Vector2i(1024, 1024)
const T := 64                      # one shape tile, pixels
const R_IN := 28.0                 # radius of the shapes inside a tile (the rest is a transparent border)
const ARC_STEPS := 24
const RING_W := [0.1, 0.16, 0.24, 0.34]      # line width / radius of the four ring tiles
const CAR_PX := 4.0                # pixels per map unit of the baked cars
const CAR_TILE := Vector2i(128, 88)
const CAR_Y := 256
const ICON_Y := 620
const ICON_PX := 80
## Icons used on the map: [name, id, colour]
const ICON_LIST := [
	["t0", "t0", Color.WHITE], ["t1", "t1", Color.WHITE], ["t2", "t2", Color.WHITE], ["t3", "t3", Color.WHITE],
	["t4", "t4", Color(0.1, 0.12, 0.18)], ["t5", "t5", Color(0.9, 0.12, 0.12)], ["vip", "vip", Color.WHITE], ["warn", "warn", Color.WHITE],
	["turbo", "turbo", Color.WHITE], ["lock", "lock", Color.WHITE], ["car", "car", Color.WHITE], ["road", "road", Color.WHITE],
	["avenue", "avenue", Color.WHITE], ["signal", "signal", Color.WHITE], ["bolt", "bolt", Color.WHITE], ["round", "round", Color.WHITE],
	["erase", "erase", Color.WHITE], ["bay", "bay", Color.WHITE], ["bridge", "bridge", Color.WHITE], ["check", "check", Color.WHITE],
]

static var tex: ImageTexture = null
static var _img: Image = null
static var _baked := false
static var _baking := false
static var _icons := {}


## The texture with the simple shapes; made on first use (about 20 ms).
static func ensure() -> void:
	if tex != null:
		return
	_img = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	_img.fill(Color(1, 1, 1, 0))
	# tile (0,0): disc, (1,0): soft glow, (2,0): solid, (3..6,0): rings
	for y in T:
		for x in T:
			var d := Vector2(x + 0.5 - T * 0.5, y + 0.5 - T * 0.5).length()
			_img.set_pixel(x, y, Color(1, 1, 1, clampf(R_IN + 0.5 - d, 0.0, 1.0)))
			_img.set_pixel(T * 2 + x, y, Color.WHITE)
			for k in RING_W.size():
				_img.set_pixel(T * (3 + k) + x, y, Color(1, 1, 1, _band(d, float(RING_W[k]))))
	# glow: 128 px at (0, 64)
	for y in 128:
		for x in 128:
			var g := Vector2(x + 0.5 - 64.0, y + 0.5 - 64.0).length() / 62.0
			var a := lerpf(1.0, 0.35, g / 0.35) if g < 0.35 else lerpf(0.35, 0.0, (g - 0.35) / 0.65)
			_img.set_pixel(x, T + y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	# clock-wise arcs, 1/24 .. 24/24 of a circle, starting at the top: 12 per row at (128, 64) and (128, 128)
	for y in T:
		for x in T:
			var v := Vector2(x + 0.5 - T * 0.5, y + 0.5 - T * 0.5)
			var b := _band(v.length(), 0.27)
			if b <= 0.0:
				continue
			var turn := fposmod(v.angle() + PI * 0.5, TAU) / TAU
			for k in ARC_STEPS:
				if turn <= float(k + 1) / ARC_STEPS:
					_img.set_pixel(128 + (k % 12) * T + x, T + (k / 12) * T + y, Color(1, 1, 1, b))
	_img.generate_mipmaps()
	tex = ImageTexture.create_from_image(_img)


static func _band(d: float, w: float) -> float:
	var half := R_IN * w * 0.5
	return clampf(half + 0.5 - absf(d - (R_IN - half)), 0.0, 1.0)


# ------------------------------------------------------------------ shapes
static func dot(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var h := r * (T * 0.5 / R_IN)
	ci.draw_texture_rect_region(tex, Rect2(c.x - h, c.y - h, h * 2.0, h * 2.0), Rect2(0, 0, T, T), col, false, false)


## Like draw_rect: filled, or (with `filled` false) an outline of width `w` centred on the edge.
static func fill(ci: CanvasItem, r: Rect2, col: Color, filled: bool = true, w: float = 1.0) -> void:
	if filled:
		box(ci, r, col)
	else:
		frame(ci, r.grow(w * 0.5), w, col)


static func box(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_texture_rect_region(tex, r, Rect2(T * 2 + 24, 24, 16, 16), col, false, false)


## A full circle line of width `w`; `r` is its middle radius (like draw_arc).
static func ring(ci: CanvasItem, c: Vector2, r: float, w: float, col: Color) -> void:
	var ro := r + w * 0.5
	var want := w / ro
	var best := 0
	for k in RING_W.size():
		if absf(float(RING_W[k]) - want) < absf(float(RING_W[best]) - want):
			best = k
	var h := ro * (T * 0.5 / R_IN)
	ci.draw_texture_rect_region(tex, Rect2(c.x - h, c.y - h, h * 2.0, h * 2.0), Rect2(T * (3 + best), 0, T, T), col, false, false)


## A progress ring: `frac` of a circle, clockwise from the top, outer radius `ro`.
static func arc(ci: CanvasItem, c: Vector2, ro: float, frac: float, col: Color) -> void:
	var k := clampi(int(ceil(frac * ARC_STEPS)), 0, ARC_STEPS) - 1
	if k < 0:
		return
	var h := ro * (T * 0.5 / R_IN)
	ci.draw_texture_rect_region(tex, Rect2(c.x - h, c.y - h, h * 2.0, h * 2.0), Rect2(128 + (k % 12) * T, T + (k / 12) * T, T, T), col, false, false)


static func glow(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect_region(tex, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), Rect2(1, T + 1, 126, 126), col, false, false)


## Rounded rectangle out of disc quarters and boxes.
static func rr(ci: CanvasItem, r: Rect2, col: Color, rad: float) -> void:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	if rad < 1.0:
		box(ci, r, col)
		return
	var p := r.position
	var e := r.end
	var q := 32.0 - R_IN            # where the disc starts inside its tile
	var s := R_IN
	var rs := Vector2(rad, rad)
	ci.draw_texture_rect_region(tex, Rect2(p, rs), Rect2(q, q, s, s), col, false, false)
	ci.draw_texture_rect_region(tex, Rect2(Vector2(e.x - rad, p.y), rs), Rect2(32, q, s, s), col, false, false)
	ci.draw_texture_rect_region(tex, Rect2(Vector2(p.x, e.y - rad), rs), Rect2(q, 32, s, s), col, false, false)
	ci.draw_texture_rect_region(tex, Rect2(e - rs, rs), Rect2(32, 32, s, s), col, false, false)
	if r.size.x > rad * 2.0:
		box(ci, Rect2(p.x + rad, p.y, r.size.x - rad * 2.0, r.size.y), col)
	if r.size.y > rad * 2.0:
		box(ci, Rect2(p.x, p.y + rad, rad, r.size.y - rad * 2.0), col)
		box(ci, Rect2(e.x - rad, p.y + rad, rad, r.size.y - rad * 2.0), col)


## Like draw_line; straight ones (across or down) come from the bank.
static func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float = 1.0) -> void:
	if absf(a.y - b.y) < 0.01:
		box(ci, Rect2(minf(a.x, b.x), a.y - w * 0.5, absf(a.x - b.x), w), col)
	elif absf(a.x - b.x) < 0.01:
		box(ci, Rect2(a.x - w * 0.5, minf(a.y, b.y), w, absf(a.y - b.y)), col)
	else:
		ci.draw_line(a, b, col, w)


## Dashed line across or down.
static func dashes(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float, dash: float) -> void:
	var len := a.distance_to(b)
	var dv := (b - a) / maxf(len, 0.001)
	var n := maxi(1, int(roundf((len / dash + 1.0) * 0.5)))
	var step := len / (float(n) * 2.0 - 1.0)
	for k in n:
		line(ci, a + dv * step * float(k * 2), a + dv * step * float(k * 2 + 1), col, w)


## Outline of a rectangle, `w` wide, inside `r`.
static func frame(ci: CanvasItem, r: Rect2, w: float, col: Color) -> void:
	box(ci, Rect2(r.position, Vector2(r.size.x, w)), col)
	box(ci, Rect2(r.position.x, r.end.y - w, r.size.x, w), col)
	box(ci, Rect2(r.position.x, r.position.y + w, w, r.size.y - w * 2.0), col)
	box(ci, Rect2(r.end.x - w, r.position.y + w, w, r.size.y - w * 2.0), col)


# ------------------------------------------------------------------ pictures
static func has_pictures() -> bool:
	return _baked


## A car seen from above; draws exactly what Art.car draws, from the picture of it.
static func car(ci: CanvasItem, pos: Vector2, angle: float, em: bool, t: float, crashed: bool, kind: int) -> void:
	if not _baked:
		Art.car(ci, pos, angle, D.TYPES[kind]["color"], em, t, crashed, kind)
		return
	var sz := Vector2(CAR_TILE) / CAR_PX
	var dst := Rect2(-sz * 0.5, sz)
	ci.draw_set_transform(pos + Vector2(2.8, 4.0), angle, Vector2.ONE)
	ci.draw_texture_rect_region(tex, dst, Rect2(Vector2(6 * CAR_TILE.x, CAR_Y), CAR_TILE), Color.WHITE, false, false)
	ci.draw_set_transform(pos + Vector2(0, 2.8), angle, Vector2.ONE)
	ci.draw_texture_rect_region(tex, dst, Rect2(Vector2((6 if crashed else kind) * CAR_TILE.x, CAR_Y + (3 if not crashed else 1) * CAR_TILE.y), CAR_TILE), Color.WHITE, false, false)
	ci.draw_set_transform(pos, angle, Vector2.ONE)
	ci.draw_texture_rect_region(tex, dst, Rect2(Vector2(kind * CAR_TILE.x, CAR_Y + (2 if crashed else 0) * CAR_TILE.y), CAR_TILE), Color.WHITE, false, false)
	if em and not crashed:
		var fl := int(t * 8.0) % 2 == 0
		box(ci, Rect2(-3.5, -4.4, 3.0, 4.2), Color(1, 0.1, 0.1) if fl else Color(0.2, 0.3, 1.0))
		box(ci, Rect2(-3.5, 0.2, 3.0, 4.2), Color(0.2, 0.3, 1.0) if fl else Color(1, 0.1, 0.1))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One of ICON_LIST, centred at `c`, half size `r`. Other icons are drawn as vectors.
static func icon(ci: CanvasItem, id: String, c: Vector2, r: float, a: float = 1.0) -> void:
	if not _baked or not _icons.has(id):
		var col := Color.WHITE
		for e in ICON_LIST:
			if e[0] == id:
				col = e[2]
		Icons.draw(ci, id, c, r, Color(col.r, col.g, col.b, a))
		return
	var h := r * 1.25
	ci.draw_texture_rect_region(tex, Rect2(c.x - h, c.y - h, h * 2.0, h * 2.0), _icons[id], Color(1, 1, 1, a), false, false)


class Sheet extends Node2D:
	func _draw() -> void:
		var S := CAR_PX
		var sz := Vector2(CAR_TILE)
		for k in 6:
			Art.car_body(self, Vector2(k * sz.x, 0) + sz * 0.5, S, D.TYPES[k]["color"], false, k)
			Art.car_body(self, Vector2(k * sz.x, 2.0 * sz.y) + sz * 0.5, S, D.TYPES[k]["color"], true, k)
			Art.car_wall(self, Vector2(k * sz.x, 3.0 * sz.y) + sz * 0.5, S, (D.TYPES[k]["color"] as Color).darkened(0.7))
		Art.car_shadow(self, Vector2(6.0 * sz.x, 0) + sz * 0.5, S)
		Art.car_wall(self, Vector2(6.0 * sz.x, sz.y) + sz * 0.5, S, Color(0.1, 0.08, 0.08))
		for k in ICON_LIST.size():
			var c := Vector2(k % 12, k / 12) * ICON_PX + Vector2(ICON_PX, ICON_PX) * 0.5 + Vector2(0, ICON_Y - CAR_Y)
			Icons.draw(self, ICON_LIST[k][1], c, ICON_PX * 0.4, ICON_LIST[k][2])


## Renders the pictures once (needs a node in the tree to work from). Safe to call again; does nothing without a screen.
static func bake(host: Node) -> void:
	ensure()
	if _baked or _baking or DisplayServer.get_name() == "headless":
		return
	_baking = true
	var got: Image = await render(host, Sheet.new(), Vector2i(1024, ICON_Y - CAR_Y + ICON_PX * 2))
	_baking = false
	if got == null:
		return
	_img.clear_mipmaps()
	_img.blit_rect(got, Rect2i(Vector2i.ZERO, got.get_size()), Vector2i(0, CAR_Y))
	_img.generate_mipmaps()
	tex.set_image(_img)
	for k in ICON_LIST.size():
		_icons[ICON_LIST[k][0]] = Rect2(Vector2(k % 12, k / 12) * ICON_PX + Vector2(0, ICON_Y), Vector2(ICON_PX, ICON_PX))
	_baked = true


## Draws `node` into a transparent picture of `size` pixels and returns it with straight (not premultiplied) colours.
static func render(host: Node, node: Node2D, size: Vector2i) -> Image:
	var a := SubViewport.new()
	a.size = size
	a.transparent_bg = true
	a.disable_3d = true
	a.world_2d = World2D.new()
	a.render_target_update_mode = SubViewport.UPDATE_ONCE
	a.add_child(node)
	host.add_child(a)
	# second pass: a transparent target collects premultiplied colours; divide them again
	var b := SubViewport.new()
	b.size = size
	b.transparent_bg = true
	b.disable_3d = true
	b.world_2d = World2D.new()
	b.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sp := Sprite2D.new()
	sp.centered = false
	sp.texture = a.get_texture()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nrender_mode blend_disabled, unshaded;\nvoid fragment() { vec4 c = texture(TEXTURE, UV); COLOR = vec4(c.a > 0.003 ? c.rgb / c.a : c.rgb, c.a); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	sp.material = m
	b.add_child(sp)
	host.add_child(b)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(b):
		return null
	b.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_instance_valid(b):
		return null
	var img := b.get_texture().get_image()
	a.queue_free()
	b.queue_free()
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	img.fix_alpha_edges()
	return img
