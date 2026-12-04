extends RefCounted


static func move(body: CharacterBody2D, motion: Vector2, bounds: Rect2) -> float:
	var start := body.position
	if bounds.has_area():
		motion = (start + motion).clamp(bounds.position, bounds.end) - start
	var transform := body.global_transform
	if not is_zero_approx(motion.x):
		body.move_and_collide(transform.basis_xform(Vector2(motion.x, 0)), false, 0.01)
	if not is_zero_approx(motion.y):
		body.move_and_collide(transform.basis_xform(Vector2(0, motion.y)), false, 0.01)
	return start.distance_to(body.position)
