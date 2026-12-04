class_name ReflectableProjectileComponent
extends Node

## Переиспользуемый компонент для вражеских снарядов.
## Сковородка вызывает reflect(): снаряд разворачивается к ближайшему врагу,
## меняет слои/маски с игрока на врагов и становится игровой атакой.
## Если врагов нет, снаряд летит строго обратно.

signal reflected(direction: Vector2, target: Node2D)

@export var enemy_group: StringName = &"dungeon_slime"
@export var enemy_projectile_group: StringName = &"enemy_projectile"
@export var player_attack_group: StringName = &"player_attack"
@export var reflected_collision_layer: int = 0
@export var reflected_collision_mask: int = 4
@export var search_radius: float = 360.0
@export var rotate_to_direction: bool = true

var is_reflected: bool = false


func _ready() -> void:
	var parent := get_parent()
	if parent is Node2D:
		parent.add_to_group(enemy_projectile_group)


func reflect(fallback_direction: Vector2 = Vector2.ZERO) -> bool:
	if is_reflected:
		return false
	var host := get_parent() as Node2D
	if host == null:
		return false

	var target := _find_nearest_enemy(host)
	var current_direction := _get_current_direction(host)
	var direction := Vector2.ZERO
	if target != null:
		direction = (target.global_position - host.global_position).normalized()
	elif current_direction != Vector2.ZERO:
		direction = -current_direction
	elif fallback_direction != Vector2.ZERO:
		direction = fallback_direction.normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT

	is_reflected = true
	if host is Area2D:
		var area := host as Area2D
		area.collision_layer = reflected_collision_layer
		area.collision_mask = reflected_collision_mask
	var hitboxes: Array[HitboxComponent] = []
	_collect_hitboxes(host, hitboxes)
	for hitbox in hitboxes:
		hitbox.target_mask = reflected_collision_mask
		hitbox.collision_mask = reflected_collision_mask
		hitbox.collision_layer = reflected_collision_layer
		hitbox.set_source(host)

	_apply_direction(host, direction)
	host.remove_from_group(enemy_projectile_group)
	host.add_to_group(player_attack_group)
	host.set_meta(&"reflected", true)
	reflected.emit(direction, target)
	return true


func _apply_direction(host: Node2D, direction: Vector2) -> void:
	var speed := 240.0
	if _has_property(host, "speed"):
		speed = maxf(float(host.get("speed")), 1.0)
	elif _has_property(host, "velocity"):
		var current: Vector2 = host.get("velocity")
		speed = maxf(current.length(), 1.0)

	if _has_property(host, "velocity"):
		host.set("velocity", direction * speed)
	if _has_property(host, "direction"):
		host.set("direction", direction)
	if _has_property(host, "_direction"):
		host.set("_direction", direction)
	if rotate_to_direction:
		host.rotation = direction.angle()
	if host.has_method("on_reflected"):
		host.call("on_reflected", direction)


func _find_nearest_enemy(host: Node2D) -> Node2D:
	var best: Node2D = null
	var best_distance := search_radius * search_radius
	for node in get_tree().get_nodes_in_group(enemy_group):
		var enemy := node as Node2D
		if enemy == null or not enemy.visible:
			continue
		var health := _find_health(enemy)
		if health != null and (health.is_dead or health.invulnerable):
			continue
		var distance := host.global_position.distance_squared_to(enemy.global_position)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best


func _get_current_direction(host: Node2D) -> Vector2:
	for property_name in ["velocity", "direction", "_direction"]:
		if not _has_property(host, property_name):
			continue
		var value = host.get(property_name)
		if value is Vector2 and value.length() > 0.01:
			return value.normalized()
	var axis := host.global_transform.x.normalized()
	return axis if axis != Vector2.ZERO else Vector2.ZERO


func _collect_hitboxes(root: Node, result: Array[HitboxComponent]) -> void:
	for child in root.get_children():
		if child is HitboxComponent:
			result.append(child as HitboxComponent)
		_collect_hitboxes(child, result)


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


func _has_property(object: Object, property_name: String) -> bool:
	if object == null:
		return false
	for property in object.get_property_list():
		if property.name == property_name:
			return true
	return false


static func find_on(target: Node) -> ReflectableProjectileComponent:
	if target == null:
		return null
	if target is ReflectableProjectileComponent:
		return target as ReflectableProjectileComponent
	var direct := target.get_node_or_null("ReflectableProjectileComponent")
	if direct is ReflectableProjectileComponent:
		return direct as ReflectableProjectileComponent
	for child in target.get_children():
		if child is ReflectableProjectileComponent:
			return child as ReflectableProjectileComponent
	return null
