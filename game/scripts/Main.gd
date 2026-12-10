extends Node2D

# Phase 0 placeholder: confirms the project boots and draws on every platform.
func _ready() -> void:
	print("Golden Chicken booted")

func _draw() -> void:
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.55, 0.25))
	draw_circle(size / 2.0, 40.0, Color(1.0, 0.82, 0.2))

func _process(_delta: float) -> void:
	queue_redraw()
