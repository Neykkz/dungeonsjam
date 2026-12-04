extends Node2D

var _star := PackedVector2Array([
	Vector2(0, -3), Vector2(1, -1), Vector2(3, 0), Vector2(1, 1),
	Vector2(0, 3), Vector2(-1, 1), Vector2(-3, 0), Vector2(-1, -1),
])

var _elapsed := 0.0
var _opacity := 0.0


func _ready() -> void:
	z_index = 3
	self_modulate = Color.WHITE


func update_orbit(elapsed: float, remaining: float) -> void:
	_elapsed = elapsed
	_opacity = lerpf(0.5, 1.0, smoothstep(0.0, 0.12, elapsed)) * smoothstep(0.0, 0.16, remaining)
	queue_redraw()


func _draw() -> void:
	for index in range(3):
		var angle := _elapsed * 4.6 + TAU * index / 3.0
		var depth := sin(angle)
		var center := Vector2(cos(angle) * 10.0, depth * 2.8).round()
		var size := lerpf(0.63, 1.0, (depth + 1.0) * 0.5)
		draw_set_transform(center + Vector2(0, 1), 0.0, Vector2.ONE * size)
		draw_colored_polygon(_star, Color(0.21, 0.12, 0.15, _opacity * 0.85))
		draw_set_transform(center, 0.0, Vector2.ONE * size)
		draw_colored_polygon(_star, Color(1.0, 0.79 + depth * 0.1, 0.38, _opacity))
		draw_rect(Rect2(0, -1, 1, 1), Color(1.0, 0.96, 0.73, _opacity))
	draw_set_transform(Vector2.ZERO)
