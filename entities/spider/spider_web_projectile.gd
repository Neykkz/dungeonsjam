class_name SpiderWebProjectile
extends Area2D

@export var speed := 260.0
@export var lifetime := 4.0

@onready var hitbox: HitboxComponent = $HitboxComponent
@onready var reflection: ReflectableProjectileComponent = $ReflectableProjectileComponent

var direction := Vector2.ZERO
var _damage: int
var _wall_mask: int
var _time_left: float


func launch(origin: Vector2, aim: Vector2, damage: int, walls: int) -> void:
	global_position = origin
	direction = aim
	rotation = aim.angle()
	_damage = damage
	_wall_mask = walls
	_time_left = lifetime


func on_reflected(_new_direction: Vector2) -> void:
	_time_left = lifetime


func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		queue_free()
		return

	var next_position := global_position + direction * speed * delta
	var mask := _wall_mask | (reflection.reflected_collision_mask if reflection.is_reflected else 1)
	var ray := PhysicsRayQueryParameters2D.create(global_position, next_position, mask)
	ray.collide_with_areas = reflection.is_reflected
	if reflection.is_reflected:
		var player := get_tree().get_first_node_in_group("player") as CollisionObject2D
		if player != null:
			ray.exclude = [player.get_rid()]
	ray.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		global_position = next_position
		return

	var collider := hit.get("collider") as Node2D
	if collider is BreakableBarrel:
		collider.take_damage(_damage)
	elif reflection.is_reflected and collider is HurtboxComponent:
		hitbox.apply_damage_to(collider, collider.get_actor(), _damage, direction)
	elif not reflection.is_reflected and collider != null and collider.is_in_group("player") and collider.has_method("take_damage"):
		collider.take_damage(_damage)
	queue_free()


func _draw() -> void:
	var pale := Color("#e1d8ef")
	draw_rect(Rect2(-5, -1, 10, 2), Color("#b6a8cc"))
	draw_rect(Rect2(-3, -2, 7, 4), pale)
	draw_rect(Rect2(-1, -3, 3, 6), pale)
	draw_rect(Rect2(0, -1, 2, 2), Color("#fff4ff"))
