class_name ViolinProjectile
extends Area2D

## Смычок скрипки. Заряд передаёт урон, скорость, время жизни и пробитие.
## Пробивает несколько врагов, не останавливаясь на первом.

signal finished

@export var speed: float = 300.0
@export var lifetime: float = 0.8
@export var knockback_force: float = 110.0

@onready var hitbox: HitboxComponent = $HitboxComponent
@onready var pierce: LayerPierceComponent = $LayerPierceComponent

var _direction: Vector2 = Vector2.RIGHT
var _life_left: float = 0.0
var _is_finished: bool = false


func _ready() -> void:
	add_to_group("player_attack")
	hitbox.auto_apply_damage = false
	hitbox.set_source(self)
	hitbox.target_hit.connect(_on_target_hit)
	pierce.falloff = 1.0
	_life_left = lifetime


func launch(origin: Vector2, direction: Vector2, base_damage: float) -> void:
	launch_charged(origin, direction, base_damage, speed, lifetime, 1)


func launch_charged(
	origin: Vector2,
	direction: Vector2,
	base_damage: float,
	speed_value: float,
	lifetime_value: float,
	pierce_count: int
) -> void:
	global_position = origin
	if direction != Vector2.ZERO:
		_direction = direction.normalized()
	speed = maxf(speed_value, 1.0)
	lifetime = maxf(lifetime_value, 0.05)
	_life_left = lifetime
	rotation = _direction.angle()
	hitbox.damage = base_damage
	hitbox.reset_hits()
	pierce.max_targets = maxi(pierce_count, 1)
	pierce.reset(base_damage)


func _physics_process(delta: float) -> void:
	if _is_finished:
		return
	_life_left -= delta
	if _life_left <= 0.0:
		_finish()
		return
	global_position += _direction * speed * _world_scale() * delta
	queue_redraw()


func _on_target_hit(hurtbox: Node, target: Node2D, _damage: float) -> void:
	if _is_finished:
		return
	var current_damage := pierce.register_hit(target)
	if current_damage <= 0.0:
		return
	if hurtbox != null and hurtbox.has_method("receive_hit"):
		hurtbox.call("receive_hit", current_damage, self, _direction, knockback_force, global_position)
	elif target != null and target.has_method("take_damage"):
		target.take_damage(current_damage, _direction * knockback_force, self)
	if pierce.is_finished():
		_finish()


func _draw() -> void:
	var alpha := clampf(_life_left / maxf(lifetime, 0.001), 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin((lifetime - _life_left) * TAU * 12.0)
	var wave_color := Color(1.0, 0.88, 0.60, alpha * 0.75)
	for index in 3:
		var center := Vector2(4.0 - index * 6.0 - pulse * 3.0, 0.0)
		draw_arc(center, 4.0 + index * 1.4, -0.95, 0.95, 12, wave_color, 1.0, true)
		wave_color.a *= 0.66


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
