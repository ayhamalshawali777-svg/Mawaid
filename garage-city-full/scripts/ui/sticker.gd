extends RefCounted
## One sticker of the album: a coloured picture with a white rim, slightly turned, a glossy top and a lifted corner.
## Not yet earned: only its pale outline with a lock.

const Icons = preload("res://scripts/ui/icons.gd")
const Ach = preload("res://scripts/core/achievements.gd")
const Tr = preload("res://scripts/systems/i18n.gd")


static func draw(ci: CanvasItem, c: Vector2, r: float, id: String, on: bool, secret: bool = false) -> void:
	var info: Array = Ach.LIST[id]
	var col: Color = info[1]
	var turn: float = (float(hash(id) % 100) / 100.0 - 0.5) * 0.3
	if not on:
		_shape(ci, c, r, Color(1, 1, 1, 0.16), hash(id) % 3)
		_shape(ci, c, r * 0.88, Color(0.2, 0.25, 0.33), hash(id) % 3)
		Icons.draw(ci, "lock" if secret else info[0], c, r * 0.42, Color(1, 1, 1, 0.4))
		_shape(ci, c, r * 0.6, Color(0.2, 0.25, 0.33, 0.62), 0)
		return
	_shape(ci, c + Vector2(r * 0.06, r * 0.1), r, Color(0, 0, 0, 0.35), hash(id) % 3)
	_shape(ci, c, r, Color.WHITE, hash(id) % 3)
	_shape(ci, c, r * 0.88, col, hash(id) % 3)
	_shape(ci, c - Vector2(0, r * 0.06), r * 0.74, col.lightened(0.14), hash(id) % 3)
	# rays behind the picture
	for k in 8:
		var d := Vector2.from_angle(turn + k * TAU / 8.0)
		var e := d.rotated(0.17)
		ci.draw_colored_polygon(PackedVector2Array([c, c + d * r * 0.72, c + e * r * 0.72]), Color(1, 1, 1, 0.13))
	Icons.draw(ci, info[0], c + Vector2(r * 0.03, r * 0.05), r * 0.46, Color(0, 0, 0, 0.25))
	Icons.draw(ci, info[0], c, r * 0.46, Color.WHITE)
	# gloss
	ci.draw_arc(c, r * 0.76, PI * 1.12, PI * 1.55, 14, Color(1, 1, 1, 0.55), r * 0.07, true)
	# the number it stands for
	if int(info[3]) > 1 and not ["skills", "stages"].has(info[2]):
		var f := Tr.font()
		var px := int(r * 0.36)
		var text := str(info[3])
		var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var b := Rect2(c.x - w * 0.5 - r * 0.14, c.y + r * 0.56, w + r * 0.28, r * 0.42)
		Icons.rr(ci, b.grow(r * 0.05), Color.WHITE, r * 0.24)
		Icons.rr(ci, b, col.darkened(0.35), r * 0.2)
		ci.draw_string(f, Vector2(c.x - w * 0.5, b.position.y + r * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)


## 0 = round, 1 = scalloped like a seal, 2 = soft square.
static func _shape(ci: CanvasItem, c: Vector2, r: float, col: Color, kind: int) -> void:
	match kind:
		0:
			ci.draw_circle(c, r, col)
		1:
			var pts := PackedVector2Array()
			for k in 72:
				var a := TAU * k / 72.0
				pts.append(c + Vector2.from_angle(a) * r * (0.955 + 0.045 * cos(a * 12.0)))
			ci.draw_colored_polygon(pts, col)
		_:
			Icons.rr(ci, Rect2(c - Vector2(r, r) * 0.93, Vector2(r, r) * 1.86), col, r * 0.42)
