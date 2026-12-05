class_name SpaghettiProjectile
extends Area2D

## Закрученный снаряд вилки-посоха: летит волной, вращается и наносит урон.

signal finished

@export var speed: float = 280.0
@export var lifetime: float = 1.0
@export var wave_amplitude: float = 5.0
@export var wave_frequency: float = 11.0
@export var spin_speed: float = 7.0
@export var knockback_force: float = 80.0

@onready var hitbox: HitboxComponent = $HitboxComponent
@onready var sprite: Sprite2D = $Sprite2D

var _direction: Vector2 = Vector2.RIGHT
var _perpendicular: Vector2 = Vector2.UP
var _start_position: Vector2 = Vector2.ZERO
var _distance: float = 0.0
var _elapsed: float = 0.0
var _life_left: float = 0.0
var _is_finished: bool = false


func _ready() -> void:
	add_to_group("player_attack")
	hitbox.set_source(self)
	hitbox.target_hit.connect(_on_target_hit)
	_life_left = lifetime


func launch(origin: Vector2, direction: Vector2, base_damage: float) -> void:
	global_position = origin
	_start_position = origin
	if direction != Vector2.ZERO:
		_direction = direction.normalized()
	_perpendicular = _direction.orthogonal()
	rotation = _direction.angle()
	_distance = 0.0
	_elapsed = 0.0
	_life_left = lifetime
	sprite.self_modulate.a = 1.0
	hitbox.damage = base_damage
	hitbox.knockback_force = knockback_force
	hitbox.reset_hits()


func _physics_process(delta: float) -> void:
	if _is_finished:
		return
	_life_left -= delta
	if _life_left <= 0.0:
		_finish()
		return
	_elapsed += delta
	_distance += speed * _world_scale() * delta
	var wave_offset := _perpendicular * sin(_elapsed * wave_frequency) * wave_amplitude * _world_scale()
	global_position = _start_position + _direction * _distance + wave_offset
	rotation += spin_speed * delta
	sprite.self_modulate.a = clampf(_life_left / maxf(lifetime, 0.001), 0.0, 1.0)


func _on_target_hit(_hurtbox: Node, _target: Node2D, _damage: float) -> void:
	if _is_finished:
		return
	_finish()


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
