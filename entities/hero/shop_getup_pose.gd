extends RefCounted

const SIDE_TEXTURE := preload("res://assets/hero/Hero0side.png")
const HELMET_REGION := Rect2(94, 63, 53, 60)
const TORSO_REGION := Rect2(100, 122, 47, 40)
const INK := Color("#201518")
const ARMOR := Color("#a6aab6")
const ARMOR_LIGHT := Color("#d9dce3")
const BOOT := Color("#88513b")

enum Joint { FRONT_BOOT, FRONT_KNEE, BACK_BOOT, BACK_KNEE, HIP, SHOULDER, ELBOW, HAND }

# Coordinates relative to the floor, facing left.
const PRONE := [
	Vector2(9, 0), Vector2(5, -1), Vector2(10, -2), Vector2(5, -3),
	Vector2(1, -2.5), Vector2(-6, -2.5), Vector2(-7, -1), Vector2(-11, 0),
]
const BRACED := [
	Vector2(4, 0), Vector2(1, -2), Vector2(10, 0), Vector2(6, -0.5),
	Vector2(2, -3), Vector2(-4, -5), Vector2(-6, -2), Vector2(-11, 0),
]
const KNEELING := [
	Vector2(-3, 0), Vector2(-4, -4.5), Vector2(9, 0), Vector2(6, -0.8),
	Vector2(2.5, -5), Vector2(-1, -10), Vector2(-5, -4.5), Vector2(-11, 0),
]
# The helmet reaches -16.5 and the boot soles touch 0, matching the idle sprite.
const STANDING := [
	Vector2(-2.5, -1.1), Vector2(-2, -3.4), Vector2(3, -1.1), Vector2(2.5, -3.4),
	Vector2(0, -5.7), Vector2(0, -9.0), Vector2(-1.8, -6.8), Vector2(-2.3, -5.4),
]
const POSES := [PRONE, BRACED, KNEELING, STANDING]
const POSE_TIMES := [0.0, 0.30, 0.62, 0.98]


static func draw_pose(
	canvas: CanvasItem, ground: Vector2, progress: float, opacity: float, limb_scale := 1.0
) -> void:
	var joints := _sample_joints(progress, limb_scale)
	var hip := ground + joints[Joint.HIP]
	var shoulder := ground + joints[Joint.SHOULDER]
	var up := hip.direction_to(shoulder)
	var angle := up.angle() + PI * 0.5

	canvas.draw_set_transform(ground - Vector2(0, 1), 0.0, Vector2(1.0, 0.38))
	canvas.draw_circle(Vector2.ZERO, 9.2, Color(0.09, 0.07, 0.13, 0.53 * opacity))
	canvas.draw_set_transform(Vector2.ZERO)

	_draw_leg(canvas, hip, ground + joints[Joint.BACK_KNEE], ground + joints[Joint.BACK_BOOT], ARMOR.darkened(0.26), opacity)
	_draw_leg(canvas, hip, ground + joints[Joint.FRONT_KNEE], ground + joints[Joint.FRONT_BOOT], ARMOR, opacity)

	var torso := shoulder.lerp(hip, 0.46)
	canvas.draw_set_transform(torso, angle, Vector2(-1, 1))
	canvas.draw_texture_rect_region(SIDE_TEXTURE, Rect2(-3.6, -3.7, 7.2, 7.4), TORSO_REGION, Color(1, 1, 1, opacity))
	canvas.draw_set_transform(shoulder + up * 3.4, angle * 0.82, Vector2(-1, 1))
	canvas.draw_texture_rect_region(SIDE_TEXTURE, Rect2(-4.3, -4.1, 8.6, 8.2), HELMET_REGION, Color(1, 1, 1, opacity))
	canvas.draw_set_transform(Vector2.ZERO)

	var elbow := ground + joints[Joint.ELBOW]
	var hand := ground + joints[Joint.HAND]
	_draw_joint(canvas, shoulder + Vector2(-0.4, 1.2), elbow, 3.1, ARMOR_LIGHT, opacity)
	_draw_joint(canvas, elbow, hand, 2.5, ARMOR, opacity)
	canvas.draw_rect(Rect2(hand - Vector2(1.5, 1.25), Vector2(3.5, 2.25)), Color(INK, opacity))
	canvas.draw_rect(Rect2(hand - Vector2(1.1, 1.0), Vector2(2.6, 1.15)), Color(BOOT.lightened(0.28), opacity))


static func head_position(progress: float, limb_scale: float) -> Vector2:
	var joints := _sample_joints(progress, limb_scale)
	var shoulder := joints[Joint.SHOULDER]
	return shoulder + joints[Joint.HIP].direction_to(shoulder) * 3.4


static func free_hand_position(progress: float, limb_scale := 1.0) -> Vector2:
	var joints := _sample_joints(progress, limb_scale)
	var grip: Vector2 = joints[Joint.HIP]
	return grip + Vector2(2.6, 2.6) * limb_scale


static func _sample_joints(progress: float, limb_scale := 1.0) -> PackedVector2Array:
	var segment := 0
	while segment < POSES.size() - 2 and progress >= POSE_TIMES[segment + 1]:
		segment += 1
	var start: float = POSE_TIMES[segment]
	var finish: float = POSE_TIMES[segment + 1]
	var weight := clampf(inverse_lerp(start, finish, progress), 0.0, 1.0)
	var joints := PackedVector2Array()
	for joint in PRONE.size():
		var from: Vector2 = POSES[segment][joint]
		var to: Vector2 = POSES[segment + 1][joint]
		# Match joint velocity on both sides of each middle pose.
		var handle_time := (finish - start) / 3.0
		joints.append(from.bezier_interpolate(
			from + _joint_velocity(segment, joint) * handle_time,
			to - _joint_velocity(segment + 1, joint) * handle_time,
			to, weight
		))
	if limb_scale < 1.0:
		var floor_before := maxf(joints[Joint.FRONT_BOOT].y, joints[Joint.BACK_BOOT].y)
		for joint in [Joint.FRONT_BOOT, Joint.FRONT_KNEE, Joint.BACK_BOOT, Joint.BACK_KNEE]:
			joints[joint] = joints[Joint.HIP].lerp(joints[joint], limb_scale)
		for joint in [Joint.ELBOW, Joint.HAND]:
			joints[joint] = joints[Joint.SHOULDER].lerp(joints[joint], limb_scale)
		var floor_after := maxf(joints[Joint.FRONT_BOOT].y, joints[Joint.BACK_BOOT].y)
		for index in joints.size():
			joints[index] += Vector2(0, floor_before - floor_after)
	return joints


static func _joint_velocity(pose: int, joint: int) -> Vector2:
	if pose == 0 or pose == POSES.size() - 1:
		return Vector2.ZERO
	var previous: Vector2 = POSES[pose - 1][joint]
	var next: Vector2 = POSES[pose + 1][joint]
	return (next - previous) / (POSE_TIMES[pose + 1] - POSE_TIMES[pose - 1])


static func _draw_leg(canvas: CanvasItem, hip: Vector2, knee: Vector2, boot: Vector2, tint: Color, opacity: float) -> void:
	_draw_joint(canvas, hip, knee, 4.0, tint, opacity)
	_draw_joint(canvas, knee, boot - Vector2(0, 0.8), 3.2, tint.lightened(0.09), opacity)
	canvas.draw_rect(Rect2(boot - Vector2(2.6, 1.5), Vector2(5.1, 2.6)), Color(INK, opacity))
	canvas.draw_rect(Rect2(boot - Vector2(2.2, 1.1), Vector2(4.1, 1.4)), Color(BOOT, opacity))


static func _draw_joint(canvas: CanvasItem, start: Vector2, finish: Vector2, width: float, tint: Color, opacity: float) -> void:
	canvas.draw_line(start, finish, Color(INK, opacity), width + 1.35)
	canvas.draw_circle(finish, width * 0.5 + 0.55, Color(INK, opacity))
	canvas.draw_line(start, finish, Color(tint, opacity), width)
	canvas.draw_circle(finish, width * 0.44, Color(tint, opacity))
