class_name PizzaProjectile
extends Area2D

signal finished

@export var speed: float = 225.0
@export var lifetime: float = 2.5
@export var spin_speed: float = 9.0
@export var wall_radius: float = 8.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var hitbox: HitboxComponent = $HitboxComponent
@onready var ricochet: RicochetComponent = $RicochetComponent

var _direction: Vector2 = Vector2.RIGHT
var _life_left: float = 0.0
var _is_finished: bool = false


func _ready() -> void:
	add_to_group("player_attack")
	hitbox.set_source(self)
	hitbox.target_hit.connect(_on_target_hit)
	ricochet.ricochet_finished.connect(_finish)
	ricochet.search_radius = ricochet.search_radius * _world_scale()
	_life_left = lifetime


func launch(_origin: Vector2, direction: Vector2, base_damage: float) -> void:
	hitbox.damage = base_damage
	if direction != Vector2.ZERO:
		_direction = direction.normalized()
	ricochet.reset(_direction)


func _physics_process(delta: float) -> void:
	if _is_finished:
		return
	_life_left -= delta
	if _life_left <= 0.0:
		_finish()
		return

	_direction = ricochet.direction
	global_position += _direction * speed * _world_scale() * delta
	sprite.rotation += spin_speed * delta

	var corrected := ricochet.check_walls(global_position, wall_radius * _world_scale())
	if corrected != global_position:
		global_position = corrected
		_direction = ricochet.direction


func _on_target_hit(_hurtbox: Node, target: Node2D, _damage: float) -> void:
	if _is_finished:
		return
	ricochet.register_hit(target)
	if ricochet.is_finished():
		_finish()
		return
	_direction = ricochet.direction


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
