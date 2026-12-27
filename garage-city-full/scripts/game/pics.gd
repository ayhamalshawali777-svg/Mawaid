extends RefCounted
## Single buildings (the garage that is being placed, built or torn down, a house under construction).
## The vector art needs over a hundred draw calls per building, so the garages are finished pictures (tools/art/make_pics.gd).
## Houses come in too many versions for that and only a few are ever under construction: they stay vector art.

const D = preload("res://scripts/core/data.gd")
const Art = preload("res://scripts/game/art.gd")
const Tr = preload("res://scripts/systems/i18n.gd")
const PX := 4.0                     # pixels per map unit
const W2 := float(D.CELL) * 2.0
const GARAGE_BOX := Rect2(-8, -W2 - 18, W2 + 22, W2 + 30)       # what the picture of a garage shows, from its foot

static var _pics := {}              # path -> Texture2D


static func garage_path(type: int, ar: bool) -> String:
	return "res://assets/pics/garage%d_%s.res" % [type, "ar" if ar else "en"]


static func _garage_pic(type: int) -> Texture2D:
	var path := garage_path(type, Tr.is_ar())
	if not _pics.has(path):
		_pics[path] = load(path)
	return _pics[path]


## A garage whose foot (bottom left corner) is at `foot`; `rise` shows only its lower part (0..1) while it is built.
static func garage(ci: CanvasItem, foot: Vector2, type: int, rise: float = 1.0, tint: Color = Color.WHITE) -> void:
	var box := GARAGE_BOX
	var cut: float = -box.position.y * (1.0 - rise)          # the walls go up from the ground
	ci.draw_texture_rect_region(_garage_pic(type), Rect2(foot + box.position + Vector2(0, cut), box.size - Vector2(0, cut)),
		Rect2(0, cut * PX, box.size.x * PX, (box.size.y - cut) * PX), tint)


## A garage coming down: it breaks into chunks that tip over and fall, from the side of the breaker (`dir` 1 = right).
static func garage_ruin(ci: CanvasItem, foot: Vector2, type: int, down: float, dir: float) -> void:
	var t := _garage_pic(type)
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
			var src := Rect2((at - GARAGE_BOX.position) * PX, c * PX)
			if k <= 0.0:
				ci.draw_texture_rect_region(t, Rect2(foot + at, c), src)
			else:
				var fall := Vector2(dir * 5.0 * k, (box.end.y - 14.0 - at.y) * 0.45 * k * k)
				ci.draw_set_transform(foot + at + c * 0.5 + fall, dir * k * (0.4 + Art.hash2(gy, gx, 912)), Vector2.ONE * (1.0 - 0.35 * k))
				ci.draw_texture_rect_region(t, Rect2(-c * 0.5, c), src, Color(0.8, 0.76, 0.72, 1.0 - 0.5 * k))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func house(ci: CanvasItem, foot: Vector2, seed_i: int, theme: String, rise: float = 1.0) -> void:
	ci.draw_set_transform(foot, 0.0, Vector2(1.0, rise))
	Art.house(ci, 0.0, -float(D.CELL), D.CELL, seed_i, false, theme)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
