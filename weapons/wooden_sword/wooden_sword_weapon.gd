class_name WoodenSwordWeapon
extends Weapon

const ATTACK_RANGE := 27.0
const ATTACK_HALF_ANGLE := PI / 3.0
const WINDUP := 0.26
const SWING_END := WINDUP + 0.16
const IMPACT_TIME := (WINDUP + SWING_END) / 2.0
const SWING_DURATION := SWING_END + 0.16

var _swing_elapsed := -1.0
var _swing_direction := Vector2.RIGHT


func _perform_attack() -> Node:
	_swing_elapsed = 0.0
	_swing_direction = aim_direction
	return self


func cancel_attack() -> void:
	_swing_elapsed = -1.0


func _physics_process(delta: float) -> void:
	if _swing_elapsed < 0.0:
		return
	var previous := _swing_elapsed
	_swing_elapsed += delta
	if previous < IMPACT_TIME and _swing_elapsed >= IMPACT_TIME:
		_apply_hit()
	if _swing_elapsed >= SWING_DURATION:
		cancel_attack()
		attack_finished.emit()


func _apply_hit() -> void:
	var wielder := get_parent().get_parent() as Node2D
	if wielder == null:
		return
	var min_alignment := cos(ATTACK_HALF_ANGLE)
	for node in get_tree().get_nodes_in_group("dungeon_damageable"):
		var target := node as Node2D
		if target == null or target.is_queued_for_deletion() or not target.has_method("take_damage"):
			continue
		var offset := wielder.to_local(target.global_position)
		var alignment := _swing_direction.dot(offset.normalized())
		if offset.length_squared() <= ATTACK_RANGE * ATTACK_RANGE and (alignment >= min_alignment or is_equal_approx(alignment, min_alignment)):
			target.call("take_damage", data.damage)


func get_pose_direction(facing: Vector2) -> Vector2:
	return _swing_direction if _swing_elapsed >= 0.0 else facing


func draw_held(canvas: CanvasItem, grip: Vector2, direction: Vector2) -> void:
	var base_angle := direction.angle() + PI * 0.75
	var idle_angle := -0.78 * signf(direction.x) if absf(direction.x) > absf(direction.y) else 0.72
	var angle := idle_angle
	var size := 13.0
	if _swing_elapsed >= 0.0:
		var sweep := ATTACK_HALF_ANGLE * signf(idle_angle)
		if _swing_elapsed < WINDUP:
			var progress := smoothstep(0.0, WINDUP, _swing_elapsed)
			angle = lerpf(idle_angle, -sweep, progress)
			size = lerpf(13.0, 16.0, progress)
		elif _swing_elapsed < SWING_END:
			angle = lerpf(-sweep, sweep, smoothstep(WINDUP, SWING_END, _swing_elapsed))
			size = 16.0
		else:
			var progress := smoothstep(SWING_END, SWING_DURATION, _swing_elapsed)
			angle = lerpf(sweep, idle_angle, progress)
			size = lerpf(16.0, 13.0, progress)
	canvas.draw_set_transform(grip, base_angle + angle)
	canvas.draw_texture_rect(data.texture, Rect2(Vector2(-0.67, -0.77) * size, Vector2.ONE * size), false)
	canvas.draw_set_transform(Vector2.ZERO)
