class_name ChainKnockbackComponent
extends Node

## Переиспользуемый цепной импульс: пока родительский моб летит от удара,
## он передаёт часть импульса и небольшой урон ближайшим врагам.
## Список visited общий для всей цепочки, поэтому каждый враг получает
## урон и импульс только один раз.

signal chain_hit(target: Node2D, damage: float)

@export var enemy_group: StringName = &"dungeon_slime"
@export var chain_radius: float = 20.0
@export var active_time: float = 0.6
@export var min_speed: float = 12.0
@export var force_multiplier: float = 0.78
@export var damage_multiplier: float = 0.5
@export var max_chain_depth: int = 4
@export var max_chain_targets: int = 24
## Цепочка не передаёт импульс сквозь стены.
@export var wall_collision_mask: int = 2

var _time_left: float = 0.0
var _depth: int = 0
var _force: float = 0.0
var _damage: float = 0.0
var _source: Node
var _visited: Array = []


func _ready() -> void:
	set_physics_process(false)


func set_source(node: Node) -> void:
	_source = node


## Вызывается после того, как щит уже применил к этому мобу урон и импульс.
func start_chain(
	direction: Vector2,
	force: float,
	damage: float,
	visited: Array = [],
	depth: int = 0
) -> void:
	var parent := get_parent()
	if parent == null or depth > max_chain_depth:
		return
	# Цель, погибшая от этого удара, уже выключена из физики: не толкаем труп
	# и не продолжаем от него цепочку.
	if _is_dead(parent):
		return
	if parent not in visited:
		visited.append(parent)
	if visited.size() > max_chain_targets:
		return
	_visited = visited
	_force = maxf(force, 0.0)
	_damage = maxf(damage, 0.0)
	_depth = depth
	_time_left = active_time
	if not parent.has_method("get_knockback_speed") or parent.call("is_knockback_blocked"):
		return
	if parent.call("get_knockback_speed") < min_speed and _force > 0.0:
		KnockbackComponent.push(parent, direction, _force)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _time_left <= 0.0:
		set_physics_process(false)
		return
	_time_left = maxf(0.0, _time_left - delta)

	var parent := get_parent() as Node2D
	if parent == null or _depth >= max_chain_depth:
		set_physics_process(false)
		return
	if _is_dead(parent):
		set_physics_process(false)
		return
	if parent.call("get_knockback_speed") < min_speed:
		return
	if parent.call("is_knockback_blocked"):
		set_physics_process(false)
		return
	var chain_radius_world := chain_radius * _world_scale(parent)

	for node in get_tree().get_nodes_in_group(enemy_group):
		var enemy := node as Node2D
		if enemy == null or enemy == parent or enemy in _visited:
			continue
		if not enemy.visible or _is_dead(enemy):
			continue
		if parent.global_position.distance_to(enemy.global_position) > chain_radius_world:
			continue
		if _visited.size() >= max_chain_targets:
			set_physics_process(false)
			return
		if _has_wall_between(parent, enemy):
			continue

		_visited.append(enemy)
		var direction := (enemy.global_position - parent.global_position).normalized()
		if direction == Vector2.ZERO:
			direction = Vector2.RIGHT
		var hit_damage := _damage * damage_multiplier
		var hit_force := _force * force_multiplier
		var source := _source if is_instance_valid(_source) else null
		var hurtbox := _find_hurtbox(enemy)
		if hurtbox != null:
			hurtbox.receive_hit(hit_damage, source, direction, hit_force, parent.global_position)
		else:
			var health := _find_health(enemy)
			if health != null:
				health.take_damage(hit_damage, source)
			KnockbackComponent.push(enemy, direction, hit_force)

		var next_chain := enemy.get_node_or_null("ChainKnockbackComponent") as ChainKnockbackComponent
		if next_chain == null:
			next_chain = ChainKnockbackComponent.new()
			next_chain.name = "ChainKnockbackComponent"
			enemy.add_child(next_chain)
		next_chain.set_source(source)
		next_chain.start_chain(direction, hit_force, hit_damage, _visited, _depth + 1)
		chain_hit.emit(enemy, hit_damage)


func _has_wall_between(from: Node2D, to: Node2D) -> bool:
	if from == null or to == null:
		return false
	if from.global_position.distance_squared_to(to.global_position) < 0.0001:
		return false
	var world := from.get_world_2d()
	if world == null:
		return false
	var space := world.direct_space_state
	if space == null:
		return false
	var query := PhysicsRayQueryParameters2D.create(
		from.global_position,
		to.global_position,
		wall_collision_mask
	)
	query.hit_from_inside = true
	var excluded: Array[RID] = []
	_add_body_rid(excluded, from)
	_add_body_rid(excluded, to)
	var tree := get_tree()
	if tree != null:
		for player in tree.get_nodes_in_group(&"player"):
			if player is Node2D:
				_add_body_rid(excluded, player as Node2D)
	query.exclude = excluded
	return not space.intersect_ray(query).is_empty()


func _add_body_rid(target: Array[RID], node: Node2D) -> void:
	if node is CollisionObject2D:
		target.append((node as CollisionObject2D).get_rid())


func _find_hurtbox(root: Node) -> HurtboxComponent:
	if root is HurtboxComponent:
		return root as HurtboxComponent
	var direct := root.get_node_or_null("HurtboxComponent")
	if direct is HurtboxComponent:
		return direct as HurtboxComponent
	for child in root.get_children():
		if child is HurtboxComponent:
			return child as HurtboxComponent
	return null


func _find_health(root: Node) -> HealthComponent:
	if root is HealthComponent:
		return root as HealthComponent
	var direct := root.get_node_or_null("HealthComponent")
	if direct is HealthComponent:
		return direct as HealthComponent
	for child in root.get_children():
		if child is HealthComponent:
			return child as HealthComponent
	return null


func _is_dead(root: Node) -> bool:
	var health := _find_health(root)
	return health != null and health.is_dead


func _world_scale(root: Node) -> float:
	var root_2d := root as Node2D
	if root_2d == null:
		return 1.0
	var scale_value := absf(root_2d.get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
