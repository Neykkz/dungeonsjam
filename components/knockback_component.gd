class_name KnockbackComponent
extends Node

const TRAVEL_MULTIPLIER := 0.5

## Импульс отбрасывания для любой 2D-сущности. Плавно затухает.

@export var strength_multiplier: float = 1.0
@export var damping: float = 900.0
@export var max_speed: float = 700.0
@export var enabled: bool = true

var velocity: Vector2 = Vector2.ZERO


func apply_impulse(direction: Vector2, force: float) -> void:
	if not enabled or direction == Vector2.ZERO or force <= 0.0:
		return
	var actor := get_parent()
	if actor != null and actor.is_in_group(&"attack_control_immune"):
		return
	velocity += direction.normalized() * force * strength_multiplier
	if velocity.length() > max_speed:
		velocity = velocity.normalized() * max_speed


func reset() -> void:
	velocity = Vector2.ZERO


func get_motion_velocity() -> Vector2:
	return velocity * TRAVEL_MULTIPLIER


func _physics_process(delta: float) -> void:
	if velocity == Vector2.ZERO:
		return
	var actor := get_parent() as Node2D
	if actor == null:
		velocity = Vector2.ZERO
		return
	actor.position += get_motion_velocity() * delta
	velocity = velocity.move_toward(Vector2.ZERO, damping * delta)


## Универсальная точка входа: ищет KnockbackComponent у цели
## или вызывает apply_knockback(direction, force), если он есть.
static func push(target: Node, direction: Vector2, force: float) -> bool:
	if target == null or direction == Vector2.ZERO or force <= 0.0:
		return false
	if target.is_in_group(&"attack_control_immune"):
		return false
	var component := find_on(target)
	if component != null:
		component.apply_impulse(direction, force)
		return true
	if target.has_method("apply_knockback"):
		target.apply_knockback(direction, force)
		return true
	return false


static func find_on(target: Node) -> KnockbackComponent:
	if target == null:
		return null
	if target is KnockbackComponent:
		return target as KnockbackComponent
	var direct := target.get_node_or_null("KnockbackComponent")
	if direct is KnockbackComponent:
		return direct as KnockbackComponent
	for child in target.get_children():
		if child is KnockbackComponent:
			return child as KnockbackComponent
	return null
