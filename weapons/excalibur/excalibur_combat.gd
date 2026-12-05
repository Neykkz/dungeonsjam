extends RefCounted

const HURTBOX_MASK := 4
const WALL_MASK := 2


static func hurtboxes(space: PhysicsDirectSpaceState2D, shape: Shape2D, pose: Transform2D) -> Array[HurtboxComponent]:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = pose
	query.collision_mask = HURTBOX_MASK
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var targets: Array[HurtboxComponent] = []
	for result in space.intersect_shape(query, 128):
		var hurtbox := result.get("collider") as HurtboxComponent
		if hurtbox != null:
			var actor := hurtbox.get_actor()
			if actor != null and not actor.is_queued_for_deletion() \
				and (actor.is_in_group("enemies") or actor is BreakableBarrel or actor is BreakableFurniture):
				targets.append(hurtbox)
	return targets


static func wall_hit(
	space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2, pass_breakables: bool = false
) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	var ray := PhysicsRayQueryParameters2D.create(from, to, WALL_MASK)
	ray.hit_from_inside = true
	var hit := space.intersect_ray(ray)
	if not pass_breakables:
		return hit

	var excluded: Array[RID] = []
	while hit.get("collider") is BreakableBarrel:
		excluded.append(hit["rid"])
		ray.exclude = excluded
		hit = space.intersect_ray(ray)
	return hit


static func stun(target: Node2D, source: Node) -> void:
	var pain := target.get_node_or_null("PainStunComponent") as PainStunComponent
	if pain == null:
		pain = PainStunComponent.new()
		pain.name = "PainStunComponent"
		target.add_child(pain)
	pain.apply_pain(1.0, source)
