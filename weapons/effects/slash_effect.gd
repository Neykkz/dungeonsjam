class_name SlashEffect
extends Node2D

## Мгновенный круговой удар + короткая визуальная дуга.
## Используется сковородкой и базовым мечом, но может стоять у ловушек/врагов.

signal finished

const REFLECTION_SPARK_SCENE := preload("res://weapons/effects/reflection_spark.tscn")

@export var radius: float = 26.0
@export var duration: float = 0.32
@export var knockback_force: float = 220.0
@export var arc_color: Color = Color(1.0, 0.84, 0.42, 1.0)
@export var inner_arc_color: Color = Color(1.0, 1.0, 1.0, 0.8)
@export var reflect_projectiles: bool = false
@export var projectile_reflect_radius: float = 34.0

@onready var splash: AreaSplashComponent = $AreaSplashComponent

var _elapsed: float = 0.0
var _angle: float = 0.0
var _is_finished: bool = false


func _ready() -> void:
	add_to_group("player_attack")


func launch(origin: Vector2, direction: Vector2, base_damage: float) -> void:
	global_position = origin
	if direction != Vector2.ZERO:
		_angle = direction.angle()
	splash.set_source(self)
	splash.radius = radius
	splash.knockback_force = knockback_force
	splash.explode(global_position, base_damage)
	if reflect_projectiles:
		_reflect_enemy_projectiles(global_position)
	queue_redraw()


func _process(delta: float) -> void:
	if _is_finished:
		return
	_elapsed += delta
	queue_redraw()
	if _elapsed >= duration:
		_finish()


func _draw() -> void:
	var progress := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.20, 0.85, progress)
	if fade <= 0.0:
		return
	var sweep := smoothstep(0.0, 0.68, progress)
	var tip := _angle + lerpf(-0.55, 0.98, sweep)
	var span := lerpf(0.82, 1.55, sweep)
	var outer_radius := radius * lerpf(0.81, 0.97, sweep)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for point in range(13):
		var t := point / 12.0
		var ray := Vector2.from_angle(tip - span * (1.0 - t))
		outer.append(ray * outer_radius)
		inner.append(ray * (outer_radius - 0.15 - sin(t * PI) * 2.6 * fade))
	inner.reverse()
	outer.append_array(inner)
	var color := arc_color
	color.a *= fade
	draw_colored_polygon(outer, color)
	var edge := inner_arc_color
	edge.a *= fade
	draw_arc(Vector2.ZERO, outer_radius - 0.6, tip - span * 0.35, tip - 0.04, 6, edge, 0.9)


func _reflect_enemy_projectiles(origin: Vector2) -> void:
	var radius_world := maxf(projectile_reflect_radius * _world_scale(), 1.0)
	var seen: Array[Node] = []

	# Групповой поиск нужен и для снарядов со слоем коллизий 0.
	for node in get_tree().get_nodes_in_group("enemy_projectile"):
		var node_2d := node as Node2D
		if node_2d != null and node_2d.global_position.distance_to(origin) <= radius_world:
			_try_reflect(node_2d, seen)

	var space := get_world_2d().direct_space_state
	if space == null:
		return
	var shape := CircleShape2D.new()
	shape.radius = radius_world
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, origin)
	query.collision_mask = 0xFFFFFFFF
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for result in space.intersect_shape(query, 64):
		var collider := result.get("collider") as Node
		if collider != null:
			_try_reflect(collider, seen)


func _try_reflect(node: Node, seen: Array[Node]) -> void:
	if node == null or node in seen:
		return
	seen.append(node)
	var component := ReflectableProjectileComponent.find_on(node)
	if component != null:
		if component.reflect():
			_spawn_reflection_spark((node as Node2D).global_position)
		return
	if node is Node2D and node.is_in_group("enemy_projectile"):
		_reflect_plain_projectile(node as Node2D)


func _reflect_plain_projectile(node: Node2D) -> void:
	var direction := _nearest_enemy_direction(node.global_position)
	if direction == Vector2.ZERO:
		direction = -_current_direction(node)
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT

	if node is Area2D:
		var area := node as Area2D
		area.collision_layer = 0
		area.collision_mask = 4
	var hitboxes: Array[HitboxComponent] = []
	_collect_hitboxes(node, hitboxes)
	for hitbox in hitboxes:
		hitbox.target_mask = 4
		hitbox.collision_mask = 4
		hitbox.collision_layer = 0
		hitbox.set_source(node)

	for property_name in ["velocity", "direction", "_direction"]:
		if not _has_property(node, property_name):
			continue
		if property_name == "velocity":
			var speed := 240.0
			var current = node.get(property_name)
			if current is Vector2:
				var current_vector: Vector2 = current
				if current_vector.length() > 0.01:
					speed = current_vector.length()
			node.set(property_name, direction * speed)
		else:
			node.set(property_name, direction)
	node.rotation = direction.angle()
	if node.has_method("on_reflected"):
		node.call("on_reflected", direction)
	node.set_meta(&"reflected", true)
	node.remove_from_group("enemy_projectile")
	node.add_to_group("player_attack")
	_spawn_reflection_spark(node.global_position)


func _nearest_enemy_direction(origin: Vector2) -> Vector2:
	var best: Node2D = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node2D
		if enemy == null or not enemy.visible:
			continue
		var health := _find_health(enemy)
		if health != null and (health.is_dead or health.invulnerable):
			continue
		var distance := origin.distance_squared_to(enemy.global_position)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	if best == null:
		return Vector2.ZERO
	return (best.global_position - origin).normalized()


func _current_direction(node: Node2D) -> Vector2:
	for property_name in ["velocity", "direction", "_direction"]:
		if not _has_property(node, property_name):
			continue
		var value = node.get(property_name)
		if value is Vector2:
			var vector: Vector2 = value
			if vector.length() > 0.01:
				return vector.normalized()
	var axis := node.global_transform.x.normalized()
	return axis if axis != Vector2.ZERO else Vector2.ZERO


func _spawn_reflection_spark(pos: Vector2) -> void:
	SpawnUtils.spawn(self, REFLECTION_SPARK_SCENE, pos)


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


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()
