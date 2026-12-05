class_name SummonedEye
extends EnemyProjectile

const Hero := preload("res://entities/hero/hero.gd")
const TEXTURE := preload("res://assets/enemies/eye_boss/summoned_eye.png")
const REGION := Rect2(89, 75, 73, 56)
const SIZE := Vector2(17, 13)

var _target: Hero
var _windup_left := 0.0
var _flying := false


func prepare(target: Hero, delay: float) -> void:
	_target = target
	_windup_left = delay


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if not _flying:
		if not is_instance_valid(_target) or _target.hp <= 0:
			queue_free()
			return
		var aim := global_position.direction_to(_target.global_position)
		direction = aim
		_windup_left -= delta
		if _windup_left <= 0.0:
			_start_flight(aim)
			_flying = true
		queue_redraw()
		return
	super._physics_process(delta)


func _flight_speed() -> float:
	var acceleration := lerpf(0.38, 1.0, smoothstep(0.0, 0.24, elapsed))
	return speed * acceleration * global_transform.x.length()


func _draw() -> void:
	var size := SIZE * (1.0 if _flying else 0.85 + 0.12 * sin(_windup_left * 22.0))
	if direction.x > 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect_region(TEXTURE, Rect2(-size * 0.5, size), REGION)
