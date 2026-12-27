extends RefCounted
## Pictures of single buildings (the garage that is being placed or built, a house under construction).
## The vector art needs over a hundred draw calls per building; here it is rendered once and then drawn as one rectangle.
## Until the picture is ready (a few frames) or without a screen the vector art is used.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const S = preload("res://scripts/game/sprites.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const PX := 4.0                     # pixels per map unit
const W2 := float(D.CELL) * 2.0

static var _pics := {}              # key -> ImageTexture (null while it is being rendered)


class Canvas extends Node2D:
	var fn: Callable

	func _draw() -> void:
		fn.call(self)


## A garage whose foot (bottom left corner) is at `foot`; `rise` shows only its lower part (0..1) while it is built.
static func garage(ci: CanvasItem, foot: Vector2, type: int, font: Font, rise: float = 1.0, tint: Color = Color.WHITE) -> void:
	_draw(ci, "g%d%s" % [type, Tr.is_ar()], func(c: CanvasItem) -> void: Art.garage(c, 0.0, -W2, W2, D.TYPES[type]["color"], type, font),
		Rect2(-8, -W2 - 18, W2 + 22, W2 + 30), foot, rise, tint)


## A garage coming down: it breaks into chunks that tip over and fall, from the side of the breaker (`dir` 1 = right).
static func garage_ruin(ci: CanvasItem, foot: Vector2, type: int, font: Font, down: float, dir: float) -> void:
	var t: ImageTexture = _pics.get("g%d%s" % [type, Tr.is_ar()])
	if t == null:
		garage(ci, foot, type, font, 1.0 - down * 0.8)
		return
	const NX := 7
	const NY := 6
	var box := Rect2(0, -W2 - 18, W2 + 14, W2 + 22)
	var c := box.size / Vector2(NX, NY)
	for gy in NY:
		for gx in NX:
			var side: float = float(gx) / (NX - 1)
			if dir > 0.0:
				side = 1.0 - side
			var start: float = 0.62 * side + 0.16 * float(gy) / NY + 0.14 * Art.hash2(gx, gy, 911)
			var k: float = clampf((down - start) / 0.1, 0.0, 1.0)
			if k >= 1.0:
				continue
			var at := box.position + Vector2(gx, gy) * c
			var src := Rect2((at - Vector2(-8, -W2 - 18)) * PX, c * PX)
			if k <= 0.0:
				ci.draw_texture_rect_region(t, Rect2(foot + at, c), src)
			else:
				var fall := Vector2(dir * 5.0 * k, (box.end.y - 14.0 - at.y) * 0.45 * k * k)
				ci.draw_set_transform(foot + at + c * 0.5 + fall, dir * k * (0.4 + Art.hash2(gy, gx, 912)), Vector2.ONE * (1.0 - 0.35 * k))
				ci.draw_texture_rect_region(t, Rect2(-c * 0.5, c), src, Color(0.8, 0.76, 0.72, 1.0 - 0.5 * k))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func house(ci: CanvasItem, foot: Vector2, seed_i: int, theme: String, rise: float = 1.0) -> void:
	_draw(ci, "h%d%s" % [seed_i, theme], func(c: CanvasItem) -> void: Art.house(c, 0.0, -float(D.CELL), D.CELL, seed_i, false, theme),
		Rect2(-8, -D.CELL - 14, D.CELL + 20, D.CELL + 26), foot, rise, Color.WHITE)


static func _draw(ci: CanvasItem, key: String, fn: Callable, box: Rect2, foot: Vector2, rise: float, tint: Color) -> void:
	var t: ImageTexture = _pics.get(key)
	if t != null:
		if rise >= 1.0:
			ci.draw_texture_rect(t, Rect2(foot + box.position, box.size), false, tint)
		else:                                     # the walls go up from the ground
			var cut: float = -box.position.y * (1.0 - rise)
			ci.draw_texture_rect_region(t, Rect2(foot + box.position + Vector2(0, cut), box.size - Vector2(0, cut)),
				Rect2(0, cut * PX, box.size.x * PX, (box.size.y - cut) * PX), tint)
		return
	ci.draw_set_transform(foot, 0.0, Vector2(1.0, rise))
	fn.call(ci)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _pics.has(key) and DisplayServer.get_name() != "headless":
		_pics[key] = null
		_bake.call_deferred(ci, key, fn, box)


static func _bake(host: Node, key: String, fn: Callable, box: Rect2) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree():
		_pics.erase(key)
		return
	var n := Canvas.new()
	n.fn = fn
	n.scale = Vector2(PX, PX)
	n.position = -box.position * PX
	var img: Image = await S.render(host, n, Vector2i(box.size * PX))
	if img == null:
		_pics.erase(key)
		return
	img.generate_mipmaps()
	_pics[key] = ImageTexture.create_from_image(img)
