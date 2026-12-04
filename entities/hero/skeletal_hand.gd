extends RefCounted

const INK := Color("#302737")
const BONE := Color("#c8beaf")
const HIGHLIGHT := Color("#f3e5ce")
const FINGERS := [
	Vector2(-3.0, 7.1), Vector2(-0.8, 8.8), Vector2(1.5, 8.2), Vector2(3.5, 6.4),
]


static func draw_hand(
	canvas: CanvasItem, ground: Vector2, palm: Vector2, grip: float, opacity: float
) -> void:
	var angle := lerpf(-0.95, -1.24, grip)
	var wrist := palm + Vector2(0, 4).rotated(angle)
	var elbow := ground.lerp(wrist, 0.44) + Vector2(4, 1.5)
	for offset in [-1.5, 1.5]:
		var side := Vector2(offset, 0)
		_draw_bone(canvas, ground + side, elbow + side, 1.8, opacity)
		_draw_bone(canvas, elbow + side, wrist + side, 1.7, opacity)

	canvas.draw_set_transform(palm, angle)
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(-4.9, -3.5), Vector2(4.7, -3.8), Vector2(3.2, 1.7),
		Vector2(1.7, 4.7), Vector2(-2.2, 4.7), Vector2(-4.2, 1.5),
	]), Color(INK, opacity))
	for finger: Vector2 in FINGERS:
		var base := Vector2(finger.x, -2.4)
		var joint := Vector2(finger.x * 1.24, -2.4 - finger.y * 0.58)
		var tip := Vector2(finger.x * 1.5, -2.4 - finger.y)
		joint = joint.lerp(Vector2(finger.x, -5.4), grip)
		tip = tip.lerp(Vector2(finger.x * 0.78 - 0.8, -2.9), grip)
		_draw_bone(canvas, Vector2(finger.x * 0.43, 3.3), base, 1.15, opacity)
		_draw_bone(canvas, base, joint, 1.45, opacity)
		_draw_bone(canvas, joint, tip, 1.2, opacity)

	var thumb_joint := Vector2(-6.4, -0.8).lerp(Vector2(-5.2, -1.8), grip)
	var thumb_tip := Vector2(-7.7, -4.0).lerp(Vector2(-2.7, -4.4), grip)
	_draw_bone(canvas, Vector2(-2.4, 2), thumb_joint, 1.7, opacity)
	_draw_bone(canvas, thumb_joint, thumb_tip, 1.45, opacity)
	canvas.draw_set_transform(Vector2.ZERO)


static func _draw_bone(
	canvas: CanvasItem, start: Vector2, finish: Vector2, width: float, opacity: float
) -> void:
	canvas.draw_line(start, finish, Color(INK, opacity), width + 1.15)
	canvas.draw_circle(finish, width * 0.5 + 0.55, Color(INK, opacity))
	canvas.draw_line(start, finish, Color(BONE, opacity), width)
	canvas.draw_circle(finish, width * 0.5, Color(HIGHLIGHT, opacity))
