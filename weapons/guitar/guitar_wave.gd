class_name GuitarWave
extends Area2D

signal finished

const RANGE_FRACTION := 0.25

@export var speed: float = 250.0
@export var knockback_force: float = 90.0

@onready var hitbox: HitboxComponent = $HitboxComponent
@onready var pierce: LayerPierceComponent = $LayerPierceComponent

var _direction: Vector2 = Vector2.RIGHT
var _travel_left: float = 0.0
var _is_finished: bool = false
var _pending_hits: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("player_attack")
	hitbox.auto_apply_damage = false
	hitbox.set_source(self)
	hitbox.target_hit.connect(_on_target_hit)
	pierce.pierce_finished.connect(_finish)


func launch(origin: Vector2, direction: Vector2, base_damage: float) -> void:
	if direction != Vector2.ZERO:
		_direction = direction.normalized()
	rotation = _direction.angle()
	hitbox.rotation = 0.0
	pierce.reset(base_damage)
	var canvas := get_canvas_transform()
	var screen_reach := get_viewport_rect().size.x * RANGE_FRACTION
	var world_reach := screen_reach / canvas.basis_xform(_direction).length()
	var shape := $HitboxComponent/CollisionShape2D.shape as CircleShape2D
	var front_offset := (global_position - origin).dot(_direction) + shape.radius * _world_scale()
	_travel_left = maxf(world_reach - front_offset, 0.0)


func _physics_process(delta: float) -> void:
	_apply_pending_hits()
	if _is_finished:
		return
	if _travel_left <= 0.0:
		_finish()
		return
	var travel := minf(_travel_left, speed * _world_scale() * delta)
	global_position += _direction * travel
	_travel_left -= travel
	queue_redraw()


func _on_target_hit(hurtbox: Node, target: Node2D, _damage: float) -> void:
	if not _is_finished and is_instance_valid(target):
		_pending_hits.append({
			"distance_along_wave": target.global_position.dot(_direction),
			"hurtbox": hurtbox,
			"target": target,
		})


func _apply_pending_hits() -> void:
	_pending_hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.distance_along_wave < b.distance_along_wave
	)
	for hit in _pending_hits:
		if _is_finished:
			break
		if is_instance_valid(hit.target) and not hit.target.is_queued_for_deletion():
			_apply_hit(hit.hurtbox if is_instance_valid(hit.hurtbox) else null, hit.target)
	_pending_hits.clear()


func _apply_hit(hurtbox: Node, target: Node2D) -> void:
	var current_damage := pierce.register_hit(target)
	if current_damage <= 0.0:
		return
	if hurtbox != null and hurtbox.has_method("receive_hit"):
		hurtbox.call("receive_hit", current_damage, self, _direction, knockback_force, global_position)
	elif target != null and target.has_method("take_damage"):
		target.take_damage(current_damage, _direction * knockback_force, self)


func _draw() -> void:
	var fade := clampf(_travel_left / (speed * _world_scale() * 0.12), 0.0, 1.0)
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
