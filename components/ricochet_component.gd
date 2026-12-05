class_name RicochetComponent
extends Node

## Универсальный рикошет: после попадания ищет ближайшего врага,
## при отсутствии — отражается от цели/стены. После серии отскоков
## отправляет ricochet_finished.

signal bounced(target: Node2D, bounces_left: int)
signal wall_bounced(position: Vector2, bounces_left: int)
signal direction_changed(new_direction: Vector2)
signal ricochet_finished

@export var min_bounces: int = 2
@export var max_bounces: int = 3
@export var search_radius: float = 160.0
@export var enemy_group: StringName = &"enemies"
@export var play_bounds_group: StringName = &"play_bounds"

var direction: Vector2 = Vector2.RIGHT
var bounces_left: int = 0
var active: bool = false

var _visited: Array[Node2D] = []
var _finished: bool = false


func reset(initial_direction: Vector2, forced_bounces: int = -1) -> void:
	if initial_direction != Vector2.ZERO:
		direction = initial_direction.normalized()
	bounces_left = forced_bounces if forced_bounces > 0 else randi_range(min_bounces, max_bounces)
	_visited.clear()
	_finished = false
	active = true


func register_hit(target: Node2D) -> void:
	if not active or target == null:
		return
	if target not in _visited:
		_visited.append(target)
	bounces_left -= 1
	if bounces_left <= 0:
		_finish()
		return
	var next := _find_nearest_enemy(target)
	if next != null:
		_set_direction((next.global_position - _host_position()).normalized())
	else:
		var normal := (_host_position() - target.global_position).normalized()
		if normal == Vector2.ZERO:
			normal = -direction
		_set_direction(direction.bounce(normal))
	bounced.emit(next, bounces_left)


func check_walls(host_position: Vector2, radius: float = 8.0) -> Vector2:
	if not active:
		return host_position
	var bounds := _get_play_bounds()
	if bounds.size.x <= radius * 2.0 or bounds.size.y <= radius * 2.0:
		return host_position
	var corrected := host_position
	var did_bounce := false

	if corrected.x <= bounds.position.x + radius and direction.x < 0.0:
		direction.x = absf(direction.x)
		corrected.x = bounds.position.x + radius
		did_bounce = true
	elif corrected.x >= bounds.end.x - radius and direction.x > 0.0:
		direction.x = -absf(direction.x)
		corrected.x = bounds.end.x - radius
		did_bounce = true

	if corrected.y <= bounds.position.y + radius and direction.y < 0.0:
		direction.y = absf(direction.y)
		corrected.y = bounds.position.y + radius
		did_bounce = true
	elif corrected.y >= bounds.end.y - radius and direction.y > 0.0:
		direction.y = -absf(direction.y)
		corrected.y = bounds.end.y - radius
		did_bounce = true

	if did_bounce:
		direction_changed.emit(direction)
		bounces_left -= 1
		wall_bounced.emit(corrected, bounces_left)
		if bounces_left <= 0:
			_finish()
	return corrected


func is_finished() -> bool:
	return _finished


func _find_nearest_enemy(exclude: Node2D) -> Node2D:
	var host_position := _host_position()
	var best: Node2D = null
	var best_distance := search_radius * search_radius
	for node in get_tree().get_nodes_in_group(enemy_group):
		var enemy := node as Node2D
		if enemy == null or enemy == exclude or enemy in _visited:
			continue
		if enemy.is_queued_for_deletion() or not enemy.is_visible_in_tree():
			continue
		var health := enemy.get_node_or_null("HealthComponent") as HealthComponent
		if health != null and (health.is_dead or health.invulnerable):
			continue
		var distance := host_position.distance_squared_to(enemy.global_position)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best


func _set_direction(new_direction: Vector2) -> void:
	if new_direction != Vector2.ZERO:
		direction = new_direction.normalized()
		direction_changed.emit(direction)


func _host_position() -> Vector2:
	var host := get_parent() as Node2D
	return host.global_position if host != null else Vector2.ZERO


func _get_play_bounds() -> Rect2:
	for node in get_tree().get_nodes_in_group(play_bounds_group):
		if node.has_method("get_play_bounds"):
			return node.get_play_bounds()
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("get_play_bounds"):
		return scene.get_play_bounds()
	var viewport := get_viewport()
	if viewport == null:
		return Rect2()
	var visible_rect := viewport.get_visible_rect()
	var inverse := viewport.get_canvas_transform().affine_inverse()
	var top_left := inverse * visible_rect.position
	var bottom_right := inverse * visible_rect.end
	return Rect2(top_left, bottom_right - top_left)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	active = false
	ricochet_finished.emit()
