class_name Necroball
extends EnemyProjectile

const TEXTURE := preload("res://assets/enemies/skull_boss/necroball.png")
const REGION := Rect2(34, 22, 190, 178)
const SIZE := Vector2(14, 13)


func launch(aim: Vector2) -> void:
	_start_flight(aim)


func on_reflected(aim: Vector2) -> void:
	super.on_reflected(aim)
	_remaining = lifetime


func _flight_speed() -> float:
	return speed * global_transform.x.length()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 7.5, Color("#a66de030"))
	draw_set_transform(Vector2.ZERO, elapsed * 7.0)
	draw_texture_rect_region(TEXTURE, Rect2(-SIZE * 0.5, SIZE), REGION)
