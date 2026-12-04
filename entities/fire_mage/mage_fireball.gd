class_name MageFireball
extends EnemyProjectile

const FIREBALL := preload("res://assets/enemies/mage_fireball.png")
const FIREBALL_REGION := Rect2(61, 35, 124, 153)

var time_to_target := 0.0


func launch(target: Vector2, facing: float) -> void:
	var offset := target - global_position
	_start_flight(offset if not offset.is_zero_approx() else Vector2(facing, 0), 0)
	time_to_target = offset.length() / maxf(_flight_speed(), 1.0)


func on_reflected(aim: Vector2) -> void:
	super.on_reflected(aim)
	_wall_mask = WALL_LAYER


func _flight_speed() -> float:
	return speed * global_transform.x.length()


func _draw() -> void:
	var progress := minf(elapsed / maxf(time_to_target, 0.001), 1.0)
	var height := lerpf(21.0, 5.0, progress)
	var center := Vector2(0, -height)
	var size := FIREBALL_REGION.size * 0.12
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 5.0, Color("#2c1519a0"))
	draw_set_transform(Vector2.ZERO)
	draw_circle(center, 10.0, Color(1.0, 0.3, 0.04, 0.18))
	draw_texture_rect_region(FIREBALL, Rect2(center - size / 2.0, size), FIREBALL_REGION)
