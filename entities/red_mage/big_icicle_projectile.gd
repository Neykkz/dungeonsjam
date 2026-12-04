class_name BigIcicleProjectile
extends Node2D

@export var damage: int = 1
@export var speed: float = 230.0
@export var lifetime: float = 2.5

var _direction := Vector2.ZERO
var _wall_mask: int
var _time_left: float


func fire(origin: Vector2, aim: Vector2, wall_mask: int) -> void:
	global_position = origin
	_direction = aim.normalized()
	rotation = _direction.angle()
	_wall_mask = wall_mask
	_time_left = lifetime


func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		queue_free()
		return

	var next_position := global_position + _direction * speed * delta
	var ray := PhysicsRayQueryParameters2D.create(global_position, next_position, _wall_mask | 1)
	ray.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		global_position = next_position
		return

	var collider := hit.get("collider") as Node2D
	if collider is BreakableBarrel:
		collider.take_damage(damage)
	elif collider != null and collider.is_in_group("player") and collider.has_method("receive_frost_hit"):
		collider.receive_frost_hit(damage)
	queue_free()
