class_name SoundWave
extends Area2D

signal finished

## Скорость и время жизни в локальных единицах текущей сцены.
@export var speed: float = 250.0
@export var lifetime: float = 1.1
@export var base_damage: float = 100.0
## 100 -> 70 -> 49 -> ... с каждым пробитым врагом.
@export var layer_falloff: float = 0.7

var _direction := Vector2.RIGHT
var _elapsed := 0.0
var _hit_enemies: Array[Node2D] = []
var _is_finished := false


func _ready() -> void:
	add_to_group("player_attack")
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func launch(_origin: Vector2, direction: Vector2, damage: float) -> void:
	base_damage = damage
	if direction != Vector2.ZERO:
		_direction = direction.normalized()
	rotation = _direction.angle()


func _physics_process(delta: float) -> void:
	if _is_finished:
		return
	_elapsed += delta
	position += _direction * speed * delta
	if _elapsed >= lifetime:
		_finish()
		return
	queue_redraw()


func _on_area_entered(area: Node2D) -> void:
	_hit_enemy(area)


func _on_body_entered(body: Node2D) -> void:
	_hit_enemy(body)


func _hit_enemy(enemy: Node2D) -> void:
	if _is_finished or enemy == null or not enemy.is_in_group("enemies"):
		return
	if enemy in _hit_enemies:
		return

	var layer := _hit_enemies.size()
	var current_damage := base_damage * pow(layer_falloff, layer)
	_hit_enemies.append(enemy)
	if enemy.has_method("take_damage"):
		enemy.take_damage(current_damage, _direction * 3.0, self)


func _draw() -> void:
	var fade := clampf((lifetime - _elapsed) / 0.25, 0.0, 1.0)
	for i in range(3):
		var ring_radius := 8.0 + i * 5.0
		var alpha := fade * (0.85 - i * 0.2)
		draw_arc(Vector2.ZERO, ring_radius, -0.95, 0.95, 20, Color(0.55, 0.9, 1.0, alpha), 2.0)


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()
