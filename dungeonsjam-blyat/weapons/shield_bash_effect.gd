class_name ShieldBashEffect
extends Node2D

## Короткий удар щитом перед игроком. Наносит небольшой урон, мощно
## отталкивает всех задетых и запускает цепное расталкивание через
## ChainKnockbackComponent на каждом мобе.

signal finished

@export var radius: float = 20.0
@export var duration: float = 0.18
@export var knockback_force: float = 360.0
@export var chain_radius: float = 20.0

@onready var splash: AreaSplashComponent = $AreaSplashComponent

var _elapsed: float = 0.0
var _is_finished: bool = false
var _direction: Vector2 = Vector2.RIGHT
var _pending_targets: Array[Node2D] = []
var _visited: Array[Node2D] = []


func _ready() -> void:
	add_to_group("player_attack")
	splash.target_hit.connect(_on_target_hit)


func launch(origin: Vector2, direction: Vector2, base_damage: float) -> void:
	_direction = direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
	global_position = origin + _direction * 12.0 * _world_scale()
	rotation = _direction.angle()
	_pending_targets.clear()
	_visited.clear()

	_reflect_projectiles()
	splash.set_source(self)
	splash.radius = radius
	splash.knockback_force = knockback_force
	splash.explode(global_position, base_damage)

	for target in _pending_targets:
		if target != null and target not in _visited:
			_visited.append(target)
	for target in _pending_targets:
		if not is_instance_valid(target) or target.is_queued_for_deletion():
			continue
		var chain := _ensure_chain(target)
		if chain == null:
			continue
		chain.set_source(self)
		chain.chain_radius = chain_radius
		chain.start_chain(_direction, knockback_force, base_damage, _visited, 0)
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if not _is_finished:
		_reflect_projectiles()


func _reflect_projectiles() -> void:
	var scale_factor := _world_scale()
	var radius_squared := pow(radius * scale_factor, 2)
	var origin := global_position - _direction * 12.0 * scale_factor
	for node in get_tree().get_nodes_in_group("enemy_projectile"):
		var projectile := node as Node2D
		if projectile == null or projectile.is_queued_for_deletion():
			continue
		if projectile.global_position.distance_squared_to(global_position) > radius_squared:
			continue
		if (projectile.global_position - origin).dot(_direction) < 0.0:
			continue
		var reflection := ReflectableProjectileComponent.find_on(projectile)
		if reflection != null:
			reflection.reflect(_direction)


func _process(delta: float) -> void:
	if _is_finished:
		return
	_elapsed += delta
	queue_redraw()
	if _elapsed >= duration:
		_finish()


func _on_target_hit(target: Node2D, _damage: float) -> void:
	if target != null and target not in _pending_targets:
		_pending_targets.append(target)


func _ensure_chain(target: Node2D) -> ChainKnockbackComponent:
	var chain := target.get_node_or_null("ChainKnockbackComponent") as ChainKnockbackComponent
	if chain == null:
		chain = ChainKnockbackComponent.new()
		chain.name = "ChainKnockbackComponent"
		target.add_child(chain)
	return chain


func _draw() -> void:
	var progress := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	var alpha := 1.0 - progress * 0.75
	var arc_radius := radius * (0.7 + progress * 0.3)
	draw_arc(Vector2.ZERO, arc_radius, -1.15, 1.15, 18, Color(0.72, 0.86, 1.0, alpha), 4.0)
	draw_arc(Vector2.ZERO, arc_radius * 0.72, -0.95, 0.95, 14, Color(1.0, 1.0, 1.0, alpha * 0.8), 2.0)
	var shield_center := Vector2(radius * 0.15, 0)
	draw_rect(Rect2(shield_center - Vector2(4, 6), Vector2(8, 12)), Color(0.35, 0.45, 0.62, alpha))
	draw_rect(Rect2(shield_center - Vector2(2, 4), Vector2(4, 8)), Color(0.72, 0.82, 1.0, alpha))


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
