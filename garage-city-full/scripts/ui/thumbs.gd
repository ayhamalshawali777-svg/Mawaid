extends Control
## A small picture with rounded corners: the map of a stage or a view of a region. The pictures are finished files, made with
## the art of the game by tools/art/make_pics.gd.

const Icons = preload("res://scripts/ui/icons.gd")
const RADIUS := 12.0

var gray := false
var _pic: Texture2D


func _init(picture: String, px: Vector2, locked: bool = false) -> void:
	_pic = load("res://assets/pics/%s.res" % picture)
	gray = locked
	custom_minimum_size = px
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var rc := Rect2(Vector2.ZERO, size)
	draw_texture_rect(_pic, rc, false, Color(0.62, 0.66, 0.74) if gray else Color.WHITE)
	if gray:
		Icons.rr(self, rc, Color(0.16, 0.2, 0.27, 0.35), RADIUS)
