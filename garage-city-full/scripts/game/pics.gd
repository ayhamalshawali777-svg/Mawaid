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


## A garage whose foot (bottom left corner) is at `foot`; `rise` squashes it towards the ground (0..1) while it is built.
static func garage(ci: CanvasItem, foot: Vector2, type: int, font: Font, rise: float = 1.0, tint: Color = Color.WHITE) -> void:
	_draw(ci, "g%d%s" % [type, Tr.is_ar()], func(c: CanvasItem) -> void: Art.garage(c, 0.0, -W2, W2, D.TYPES[type]["color"], type, font),
		Rect2(-8, -W2 - 18, W2 + 22, W2 + 30), foot, rise, tint)


static func house(ci: CanvasItem, foot: Vector2, seed_i: int, theme: String, rise: float = 1.0) -> void:
	_draw(ci, "h%d%s" % [seed_i, theme], func(c: CanvasItem) -> void: Art.house(c, 0.0, -float(D.CELL), D.CELL, seed_i, false, theme),
		Rect2(-8, -D.CELL - 14, D.CELL + 20, D.CELL + 26), foot, rise, Color.WHITE)


static func _draw(ci: CanvasItem, key: String, fn: Callable, box: Rect2, foot: Vector2, rise: float, tint: Color) -> void:
	var t: ImageTexture = _pics.get(key)
	if t != null:
		ci.draw_texture_rect(t, Rect2(foot + box.position * Vector2(1.0, rise), box.size * Vector2(1.0, rise)), false, tint)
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
