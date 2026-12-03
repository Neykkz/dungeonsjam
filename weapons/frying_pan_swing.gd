class_name FryingPanSwing
extends Area2D

signal finished

@export var radius: float = 26.0
@export var damage: float = 50.0
@export var knockback_force: float = 9.0
@export var duration: float = 0.32

var _elapsed := 0.0
var _angle := 0.0
var _hit_enemies: Array[Node2D] = []
var _is_finished := false


func _ready() -> void:
	add_to_group("player_attack")
	$CollisionShape2D.shape.radius = radius


func launch(origin: Vector2, direction: Vector2, base_damage: float) -> void:
	global_position = origin
	damage = base_damage
	_angle = direction.angle()
	call_deferred("_perform_hit")


func _perform_hit() -> void:
	await get_tree().physics_frame
	for area in get_overlapping_areas():
		_hit_target(area)
	for body in get_overlapping_bodies():
		_hit_target(body)


func _hit_target(target: Node2D) -> void:
	if target == null or not target.is_in_group("enemies") or target in _hit_enemies:
		return
	_hit_enemies.append(target)
	var knockback := (target.global_position - global_position).normalized() * knockback_force
	if target.has_method("take_damage"):
		target.take_damage(damage, knockback, self)


func _process(delta: float) -> void:
	if _is_finished:
		return
	_elapsed += delta
	queue_redraw()
	if _elapsed >= duration:
		_finish()


func _draw() -> void:
	var progress := clampf(_elapsed / duration, 0.0, 1.0)
	var start_angle := _angle - 1.3 + progress * 2.6
	var end_angle := start_angle + 1.7
	var color := Color(1.0, 0.84, 0.42, 1.0 - progress * 0.7)
	draw_arc(Vector2.ZERO, radius * (0.85 + progress * 0.15), start_angle, end_angle, 24, color, 4.0)
	draw_arc(Vector2.ZERO, radius * 0.65, start_angle, end_angle, 20, Color(1.0, 1.0, 1.0, 0.8 - progress * 0.8), 2.0)


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()
