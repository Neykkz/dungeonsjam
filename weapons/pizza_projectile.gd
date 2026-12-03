class_name PizzaProjectile
extends Area2D

signal finished

## Скорость в локальных единицах текущей сцены.
@export var speed: float = 300.0
@export var lifetime: float = 2.5
@export var search_radius: float = 140.0
@export var damage: float = 35.0
@export var spin_speed: float = 9.0

@onready var sprite: Sprite2D = $Sprite2D

var _direction := Vector2.RIGHT
var _bounces_left: int = 2
var _hit_enemies: Array[Node2D] = []
var _life_left := 0.0
var _is_finished := false


func _ready() -> void:
	add_to_group("player_attack")
	_bounces_left = randi_range(2, 3)
	_life_left = lifetime
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func launch(_origin: Vector2, direction: Vector2, base_damage: float) -> void:
	damage = base_damage
	if direction != Vector2.ZERO:
		_direction = direction.normalized()


func _physics_process(delta: float) -> void:
	if _is_finished:
		return
	_life_left -= delta
	if _life_left <= 0.0:
		_finish()
		return

	position += _direction * speed * delta
	sprite.rotation += spin_speed * delta
	_check_surface_bounce()


func _on_area_entered(area: Node2D) -> void:
	_hit_enemy(area)


func _on_body_entered(body: Node2D) -> void:
	_hit_enemy(body)


func _hit_enemy(enemy: Node2D) -> void:
	if _is_finished or enemy == null or not enemy.is_in_group("enemies"):
		return
	if enemy in _hit_enemies:
		return
	_hit_enemies.append(enemy)
	if enemy.has_method("take_damage"):
		enemy.take_damage(damage, _direction * 4.0, self)
	_bounce_after_enemy(enemy)


func _bounce_after_enemy(enemy: Node2D) -> void:
	_bounces_left -= 1
	if _bounces_left <= 0:
		_finish()
		return

	var target := _find_nearest_other_enemy()
	if target != null:
		_direction = (target.global_position - global_position).normalized()
		return

	# Других врагов нет — отскакиваем от поверхности врага.
	var normal := (global_position - enemy.global_position).normalized()
	if normal == Vector2.ZERO:
		normal = -_direction
	_direction = _direction.bounce(normal).normalized()


func _find_nearest_other_enemy() -> Node2D:
	var best: Node2D = null
	var scale_factor := get_global_transform().get_scale().x
	var max_distance := search_radius * scale_factor
	var best_distance := max_distance * max_distance
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node2D
		if enemy == null or enemy in _hit_enemies or not enemy.visible:
			continue
		var distance := global_position.distance_squared_to(enemy.global_position)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best


func _check_surface_bounce() -> void:
	var radius := 8.0 * get_global_transform().get_scale().x
	var bounds := _get_play_bounds().grow(-radius)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return
	var bounced := false
	if global_position.x <= bounds.position.x and _direction.x < 0.0:
		_direction.x = absf(_direction.x)
		global_position.x = bounds.position.x
		bounced = true
	elif global_position.x >= bounds.end.x and _direction.x > 0.0:
		_direction.x = -absf(_direction.x)
		global_position.x = bounds.end.x
		bounced = true
	if global_position.y <= bounds.position.y and _direction.y < 0.0:
		_direction.y = absf(_direction.y)
		global_position.y = bounds.position.y
		bounced = true
	elif global_position.y >= bounds.end.y and _direction.y > 0.0:
		_direction.y = -absf(_direction.y)
		global_position.y = bounds.end.y
		bounced = true

	if bounced:
		_bounces_left -= 1
		if _bounces_left <= 0:
			_finish()


func _get_play_bounds() -> Rect2:
	for node in get_tree().get_nodes_in_group("play_bounds"):
		if node.has_method("get_play_bounds"):
			return node.get_play_bounds()
	var viewport := get_viewport()
	var visible_rect := viewport.get_visible_rect()
	var inverse := viewport.get_canvas_transform().affine_inverse()
	var top_left := inverse * visible_rect.position
	var bottom_right := inverse * visible_rect.end
	return Rect2(top_left, bottom_right - top_left)


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()
