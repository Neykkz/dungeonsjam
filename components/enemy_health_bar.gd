extends Node2D

const BAR := Rect2(-8, -1, 16, 2)

var _ratio := 0.0


func _ready() -> void:
	var health := get_parent().get_node("HealthComponent") as HealthComponent
	health.health_changed.connect(_update_health)
	_update_health(health.health, health.max_health)


func _update_health(current: float, maximum: float) -> void:
	visible = current > 0.0 and maximum > 0.0
	_ratio = clampf(current / maximum, 0.0, 1.0) if visible else 0.0
	queue_redraw()


func _draw() -> void:
	draw_rect(BAR.grow(1.0), Color("#1b1323"))
	draw_rect(BAR, Color("#512737"))
	var fill := BAR
	fill.size.x = maxf(1.0, roundf(BAR.size.x * _ratio))
	draw_rect(fill, Color("#e65a58"))
