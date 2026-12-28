extends Node2D
## Hides the part of the world that is not unlocked yet (the playable area grows with every stage) and draws a soft rim
## around the town. Sits above the map and below the HUD; it moves and scales together with the map layers.

const D = preload("res://scripts/core/data.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const CELL := D.CELL

var area := Rect2(0, 0, 100, 100)


func setup(a: Rect2i) -> void:
	area = Rect2(Vector2(a.position) * CELL, Vector2(a.size) * CELL)
	queue_redraw()


func _draw() -> void:
	var bg := Ui.C_BG
	var big := 4000.0
	var a := area
	draw_rect(Rect2(a.position.x - big, a.position.y - big, big * 2.0 + a.size.x, big), bg)
	draw_rect(Rect2(a.position.x - big, a.end.y, big * 2.0 + a.size.x, big), bg)
	draw_rect(Rect2(a.position.x - big, a.position.y, big, a.size.y), bg)
	draw_rect(Rect2(a.end.x, a.position.y, big, a.size.y), bg)
	# inner shade, then a thin light edge: the rim of a model table
	for k in 5:
		var c := Color(0.05, 0.08, 0.14, 0.26 * (1.0 - float(k) / 5.0))
		var o := float(k) * 1.6
		draw_rect(Rect2(a.position.x, a.end.y - o - 1.6, a.size.x, 1.6), c)
		draw_rect(Rect2(a.position.x, a.position.y + o, a.size.x, 1.6), c)
		draw_rect(Rect2(a.position.x + o, a.position.y, 1.6, a.size.y), c)
		draw_rect(Rect2(a.end.x - o - 1.6, a.position.y, 1.6, a.size.y), c)
	var edge := Color(0.62, 0.72, 0.92, 0.55)
	draw_rect(Rect2(a.position.x, a.end.y - 1.5, a.size.x, 1.5), edge)
	draw_rect(Rect2(a.position.x, a.position.y, a.size.x, 1.5), edge)
	draw_rect(Rect2(a.position.x, a.position.y, 1.5, a.size.y), edge)
	draw_rect(Rect2(a.end.x - 1.5, a.position.y, 1.5, a.size.y), edge)
