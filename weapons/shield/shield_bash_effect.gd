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
	var alpha := 1.0 - smoothstep(0.15, 0.75, progress)
	var reach := radius * lerpf(0.54, 0.84, smoothstep(0.0, 0.65, progress))
	draw_arc(Vector2.ZERO, reach, -0.62, 0.62, 16, Color(0.72, 0.86, 1.0, alpha), 1.6)
	for side in [-1.0, 1.0]:
		var ray := Vector2.from_angle(side * 0.75)
		draw_line(ray * (reach - 3.0), ray * (reach + 1.0), Color(0.80, 0.90, 1.0, alpha), 1.0)


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
