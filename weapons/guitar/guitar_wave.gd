class_name GuitarWave
extends Area2D

signal finished

@export var speed: float = 250.0
@export var lifetime: float = 1.1
@export var knockback_force: float = 90.0
@export var layer_falloff: float = 0.7

@onready var hitbox: HitboxComponent = $HitboxComponent
@onready var pierce: LayerPierceComponent = $LayerPierceComponent

var _direction: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0
var _is_finished: bool = false


func _ready() -> void:
	add_to_group("player_attack")
	hitbox.auto_apply_damage = false
	hitbox.set_source(self)
	hitbox.target_hit.connect(_on_target_hit)
	pierce.falloff = layer_falloff
	pierce.pierce_finished.connect(_finish)


func launch(_origin: Vector2, direction: Vector2, base_damage: float) -> void:
	if direction != Vector2.ZERO:
		_direction = direction.normalized()
	rotation = _direction.angle()
	hitbox.rotation = 0.0
	pierce.reset(base_damage)


func _physics_process(delta: float) -> void:
	if _is_finished:
		return
	_elapsed += delta
	global_position += _direction * speed * _world_scale() * delta
	if _elapsed >= lifetime:
		_finish()
		return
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


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
