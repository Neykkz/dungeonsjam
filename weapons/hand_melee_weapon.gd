extends Weapon

## Held art is drawn at the grip supplied by the wielder, with the handle
## as the pivot. Source coordinates are measured from the texture's top left.
@export var grip_pixel := Vector2.ZERO
@export var tip_pixel := Vector2.RIGHT
@export var held_scale := 1.0
@export var idle_tilt := 0.0
@export var swing_half_angle := 0.0

var _thrust: BaguetteSpearEffect


func _perform_attack() -> Node:
	var attack_node := super._perform_attack()
	_thrust = attack_node as BaguetteSpearEffect
	if _thrust != null:
		_thrust.trail_in_hand = true
	return attack_node


func get_pose_direction(facing: Vector2) -> Vector2:
	return _recoil_direction if is_instance_valid(_thrust) or _recoil_left > 0.0 else facing


func draw_held(canvas: CanvasItem, grip: Vector2, direction: Vector2) -> void:
	if data == null or data.texture == null:
		return
	var side := -1.0 if direction.x < 0.0 else 1.0
	var direction_angle := direction.angle()
	var hand := grip
	var tilt := idle_tilt
	var texture_axis := tip_pixel - grip_pixel
	var art_scale := data.texture_scale * held_scale

	if is_instance_valid(_thrust):
		var progress := _thrust.get_progress()
		var strike := smoothstep(0.0, 0.37, progress)
		var recover := smoothstep(0.39, 1.0, progress)
		hand += direction * (4.0 * strike * (1.0 - recover))
	elif _recoil_left > 0.0:
		var progress := 1.0 - _recoil_left / RECOIL_DURATION
		var swing := -0.62 * smoothstep(0.0, 0.14, progress) + 1.62 * smoothstep(0.10, 0.55, progress) - smoothstep(0.55, 1.0, progress)
		tilt += swing * swing_half_angle

	canvas.draw_set_transform(hand, direction_angle + tilt * side - texture_axis.angle() * side, Vector2(1.0, side))
	canvas.draw_texture_rect(data.texture, Rect2(-grip_pixel * art_scale, data.texture.get_size() * art_scale), false)
	if is_instance_valid(_thrust):
		canvas.draw_set_transform(hand, direction_angle)
		var tip_reach := (texture_axis * art_scale).length()
		_thrust.draw_trail(canvas, tip_reach + 8.0)
	canvas.draw_set_transform(Vector2.ZERO)
