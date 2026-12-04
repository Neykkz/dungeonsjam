class_name AreaSplashComponent
extends Node2D

## Мгновенный круговой урон с отбрасыванием через CircleShape2D.
## Не требует дочерней Area2D и работает в любой сцене.

signal target_hit(target: Node2D, damage: float)

@export var radius: float = 26.0
@export_range(0.0, 180.0) var half_angle_degrees := 180.0
@export var damage: float = 50.0
@export var knockback_force: float = 220.0
@export var collision_mask: int = 2
@export var max_targets: int = 0
@export var trigger_on_ready: bool = false

var source: Node


func _ready() -> void:
	if source == null:
		source = get_parent()
	if trigger_on_ready:
		explode.call_deferred()


func set_source(node: Node) -> void:
	source = node


func explode(origin: Vector2 = global_position, override_damage: float = -1.0, forward: Vector2 = Vector2.ZERO) -> int:
	var space := get_world_2d().direct_space_state
	if space == null:
		return 0
	var shape := CircleShape2D.new()
	var world_scale := maxf(absf(get_global_transform().get_scale().x), 0.001)
	shape.radius = maxf(radius * world_scale, 1.0)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, origin)
	query.collision_mask = collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var results := space.intersect_shape(query, 64)
	var hit_targets: Array[Node2D] = []
	var hit_count := 0
	var applied_damage := damage if override_damage < 0.0 else override_damage
	var min_alignment := cos(deg_to_rad(half_angle_degrees))

	for result in results:
		var collider := result.get("collider") as Node
		if collider == null:
			continue
		var hurtbox := collider as HurtboxComponent
		if hurtbox == null:
			hurtbox = _find_hurtbox(collider)
		var target: Node2D = null
		if hurtbox != null:
			target = hurtbox.get_actor()
		elif collider is Node2D:
			target = collider as Node2D
		if target == null or target in hit_targets:
			continue
		var direction := origin.direction_to(target.global_position)
		if not forward.is_zero_approx():
			var hit_direction := direction
			if target.has_method("get_melee_hit_position"):
				hit_direction = origin.direction_to(target.get_melee_hit_position(origin))
			var alignment := hit_direction.dot(forward)
			if not hit_direction.is_zero_approx() and alignment < min_alignment and not is_equal_approx(alignment, min_alignment):
				continue
		hit_targets.append(target)
		if direction == Vector2.ZERO:
			direction = Vector2.RIGHT
		if hurtbox != null:
			if not hurtbox.receive_hit(applied_damage, source, direction, knockback_force, origin):
				continue
		elif target.has_method("take_damage"):
			target.take_damage(applied_damage, direction * knockback_force, source)
		else:
			continue
		target_hit.emit(target, applied_damage)
		hit_count += 1
		if max_targets > 0 and hit_count >= max_targets:
			break
	return hit_count


func _find_hurtbox(root: Node) -> HurtboxComponent:
	if root is HurtboxComponent:
		return root as HurtboxComponent
	var direct := root.get_node_or_null("HurtboxComponent")
	if direct is HurtboxComponent:
		return direct as HurtboxComponent
	for child in root.get_children():
		if child is HurtboxComponent:
			return child as HurtboxComponent
		var nested := _find_hurtbox(child)
		if nested != null:
			return nested
	return null
