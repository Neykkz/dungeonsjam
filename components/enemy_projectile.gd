class_name EnemyProjectile
extends Node2D

const PLAYER_LAYER := 1
const WALL_LAYER := 2

@export var speed := 230.0
@export var lifetime := 2.5
@export var damage := 1
@export var reflected_damage := -1.0
@export var reflected_knockback := 0.0
## Radius of the projectile's ground footprint. 0 keeps a thin ray.
@export var hit_radius := 3.0

@onready var reflection := get_node_or_null("ReflectableProjectileComponent") as ReflectableProjectileComponent

var direction := Vector2.RIGHT
var elapsed := 0.0
var _wall_mask := WALL_LAYER
var _remaining := 0.0
var _bounds_provider: Node
var _hit_shape: CircleShape2D


func _ready() -> void:
	add_to_group("encounter")
	add_to_group("hostile_projectile")
	_bounds_provider = get_tree().current_scene
	if _bounds_provider == null or not _bounds_provider.has_method("get_play_bounds"):
		_bounds_provider = get_tree().get_first_node_in_group("play_bounds")


func _start_flight(aim: Vector2, walls: int = WALL_LAYER) -> void:
	direction = aim.normalized() if not aim.is_zero_approx() else Vector2.RIGHT
	_wall_mask = walls
	_remaining = lifetime
	elapsed = 0.0


func on_reflected(_aim: Vector2) -> void:
	remove_from_group("hostile_projectile")


func _flight_speed() -> float:
	return speed


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	elapsed += delta
	_remaining -= delta
	if _remaining <= 0.0:
		queue_free()
		return

	var next_position := global_position + direction * _flight_speed() * delta
	var reflected := reflection != null and reflection.is_reflected
	var target_mask := reflection.reflected_collision_mask if reflected else PLAYER_LAYER
	var ray := PhysicsRayQueryParameters2D.create(
		global_position, next_position, _wall_mask | target_mask | BreakableFurniture.DAMAGE_LAYER
	)
	ray.collide_with_areas = true
	ray.hit_from_inside = true
	if reflected:
		var player := get_tree().get_first_node_in_group("player") as CollisionObject2D
		if player != null:
			ray.exclude = [player.get_rid()]

	var hit := _sweep(ray) if hit_radius > 0.0 else get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and _resolve_hit(hit.get("collider"), reflected):
		queue_free()
		return
	global_position = next_position
	if is_instance_valid(_bounds_provider) and _bounds_provider.has_method("get_play_bounds"):
		var bounds: Rect2 = _bounds_provider.get_play_bounds()
		if bounds.has_area() and not bounds.has_point(global_position):
			queue_free()
			return
	queue_redraw()


## Sweeps a circle of hit_radius along the ray so the projectile hits with its
## visible edge instead of a single centre point.
func _sweep(ray: PhysicsRayQueryParameters2D) -> Dictionary:
	if _hit_shape == null:
		_hit_shape = CircleShape2D.new()
	_hit_shape.radius = hit_radius * maxf(absf(global_scale.x), 0.001)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _hit_shape
	query.transform = Transform2D(0.0, ray.from)
	query.motion = ray.to - ray.from
	query.collision_mask = ray.collision_mask
	query.collide_with_areas = true
	query.exclude = ray.exclude
	var space := get_world_2d().direct_space_state
	var fractions := space.cast_motion(query)
	if fractions.is_empty() or fractions[1] >= 1.0:
		return {}
	query.transform = Transform2D(0.0, ray.from + query.motion * fractions[1])
	query.motion = Vector2.ZERO
	var best: Object = null
	for result in space.intersect_shape(query, 8):
		var collider: Object = result.get("collider")
		if collider == null:
			continue
		# Prefer the actual target over a wall touched at the same moment.
		if collider is HurtboxComponent or (collider is Node and (collider as Node).is_in_group("player")):
			return {"collider": collider}
		if best == null:
			best = collider
	return {} if best == null else {"collider": best}


func _resolve_hit(collider: Object, reflected: bool) -> bool:
	if collider is BreakableBarrel:
		var multiplier := ReflectableProjectileComponent.DAMAGE_MULTIPLIER if reflected else 1.0
		collider.take_damage(damage * multiplier)
	elif BreakableFurniture.is_decor_hurtbox(collider) and not reflected:
		return collider.receive_hit(damage, self)
	elif reflected and collider is HurtboxComponent:
		var amount := float(damage) if reflected_damage < 0.0 else reflected_damage
		return collider.receive_hit(amount * ReflectableProjectileComponent.DAMAGE_MULTIPLIER, self, direction, reflected_knockback, global_position)
	elif not reflected and collider is Node2D and collider.is_in_group("player"):
		_hit_player(collider)
	return true


func _hit_player(player: Node2D) -> void:
	if player.has_method("take_damage"):
		player.call("take_damage", damage)
