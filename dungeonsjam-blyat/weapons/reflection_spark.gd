class_name ReflectionSpark
extends Node2D

## Короткая пиксельная искра при отражении вражеского снаряда.

@export var duration: float = 0.22
@export var ray_count: int = 8

var _elapsed: float = 0.0


func _ready() -> void:
	add_to_group("player_attack")
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _elapsed >= duration:
		queue_free()


func _draw() -> void:
	var progress := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	var alpha := 1.0 - progress
	var radius := 2.0 + progress * 5.0
	for i in range(ray_count):
		var angle := TAU * float(i) / float(ray_count) + progress * 1.4
		var inner := Vector2.from_angle(angle) * (radius * 0.35)
		var outer := Vector2.from_angle(angle) * (radius + 2.0)
		draw_line(inner, outer, Color(1.0, 0.95, 0.55, alpha), 1.0)
	draw_circle(Vector2.ZERO, maxf(1.0, 2.5 * (1.0 - progress)), Color(1.0, 1.0, 0.8, alpha))
