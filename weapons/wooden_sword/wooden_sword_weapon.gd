class_name WoodenSwordWeapon
extends Weapon

var _swing: WoodenSwordSwing


func _perform_attack() -> Node:
	var swing := super._perform_attack() as WoodenSwordSwing
	if swing == null:
		return null
	swing.wielder = get_parent().get_parent() as Node2D
	swing.finished.connect(func(): attack_finished.emit(), CONNECT_ONE_SHOT)
	_swing = swing
	return swing


func cancel_attack() -> void:
	if is_instance_valid(_swing):
		_swing.queue_free()
	_swing = null


func retarget_attack(direction: Vector2) -> void:
	if is_instance_valid(_swing) and not _swing.is_queued_for_deletion():
		_swing.retarget(direction)


func _exit_tree() -> void:
	cancel_attack()


func get_pose_direction(facing: Vector2) -> Vector2:
	return _swing.direction if is_instance_valid(_swing) else facing


func draw_held(canvas: CanvasItem, grip: Vector2, direction: Vector2) -> void:
	var base_angle := direction.angle() + PI * 0.75
	var idle_angle := -0.78 * signf(direction.x) if absf(direction.x) > absf(direction.y) else 0.72
	var angle := idle_angle
	var size := 13.0
	var reach := 0.0
	if is_instance_valid(_swing):
		var elapsed := _swing.elapsed
		var sweep := WoodenSwordSwing.HALF_ANGLE * signf(idle_angle)
		if elapsed < WoodenSwordSwing.WINDUP:
			var progress := smoothstep(0.0, WoodenSwordSwing.WINDUP, elapsed)
			angle = lerpf(idle_angle, -sweep, progress)
			size = lerpf(13.0, 14.5, progress)
			reach = -1.5 * progress
		elif elapsed < WoodenSwordSwing.SWING_END:
			var progress := smoothstep(WoodenSwordSwing.WINDUP, WoodenSwordSwing.SWING_END, elapsed)
			angle = lerpf(-sweep, sweep, progress)
			size = 14.5
			reach = lerpf(-1.5, 2.2, progress)
		else:
			var progress := smoothstep(WoodenSwordSwing.SWING_END, WoodenSwordSwing.DURATION, elapsed)
			angle = lerpf(sweep, idle_angle, progress)
			size = lerpf(14.5, 13.0, progress)
			reach = 2.2 * (1.0 - progress)
	canvas.draw_set_transform(grip + direction * reach, base_angle + angle)
	canvas.draw_texture_rect(data.texture, Rect2(Vector2(-0.67, -0.77) * size, Vector2.ONE * size), false)
	canvas.draw_set_transform(Vector2.ZERO)
