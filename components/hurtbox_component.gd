class_name HurtboxComponent
extends Area2D

## Универсальная зона получения урона. Автоматически находит HealthComponent
## и KnockbackComponent у родительской сущности.

signal hurt(amount: float, source: Node)
signal died

@export var health_component: HealthComponent
@export var knockback_component: KnockbackComponent
@export var auto_find_components: bool = true
@export var damage_multiplier: float = 1.0
@export var invulnerability_time: float = 0.0
## Слой, который видят HitboxComponent.
@export_flags_2d_physics var hurtbox_layer: int = 2

var _active: bool = true
var _invulnerability_left: float = 0.0


func _ready() -> void:
	monitoring = false
	monitorable = true
	collision_layer = hurtbox_layer
	if auto_find_components:
		_resolve_components()
	_connect_health()


func _physics_process(delta: float) -> void:
	if _invulnerability_left > 0.0:
		_invulnerability_left = maxf(0.0, _invulnerability_left - delta)


func can_receive_hit() -> bool:
	if not _active or _invulnerability_left > 0.0:
		return false
	return health_component == null or not (health_component.is_dead or health_component.invulnerable)


func receive_hit(
	amount: float,
	source: Node = null,
	knockback_direction: Vector2 = Vector2.ZERO,
	knockback_force: float = 0.0,
	_hit_position: Vector2 = Vector2.ZERO,
	use_damage_multiplier: bool = true
) -> bool:
	if amount <= 0.0 or not can_receive_hit():
		return false

	if health_component != null:
		if use_damage_multiplier:
			amount *= damage_multiplier
		var before := health_component.health
		health_component.take_damage(amount, source)
		if is_equal_approx(before, health_component.health):
			return false
	var killed := health_component != null and health_component.is_dead
	if not killed and knockback_force > 0.0 and knockback_direction != Vector2.ZERO:
		KnockbackComponent.push(get_actor(), knockback_direction, knockback_force)

	if invulnerability_time > 0.0:
		_invulnerability_left = invulnerability_time
	hurt.emit(amount, source)
	return true


func set_active(value: bool) -> void:
	_active = value
	set_deferred("monitorable", value)
	var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision == null:
		for child in get_children():
			if child is CollisionShape2D:
				collision = child
				break
	if collision != null:
		collision.set_deferred("disabled", not value)


func get_actor() -> Node2D:
	var node: Node = get_parent()
	while node != null:
		if node is Node2D:
			return node as Node2D
		node = node.get_parent()
	return null


func _resolve_components() -> void:
	if health_component == null:
		health_component = _find_health_component()
	if knockback_component == null:
		knockback_component = _find_knockback_component()


func _find_health_component() -> HealthComponent:
	if health_component != null:
		return health_component
	var node: Node = get_parent()
	while node != null:
		if node is HealthComponent:
			return node as HealthComponent
		var direct := node.get_node_or_null("HealthComponent")
		if direct is HealthComponent:
			return direct as HealthComponent
		for child in node.get_children():
			if child is HealthComponent:
				return child as HealthComponent
		node = node.get_parent()
	return null


func _find_knockback_component() -> KnockbackComponent:
	if knockback_component != null:
		return knockback_component
	var node: Node = get_parent()
	while node != null:
		if node is KnockbackComponent:
			return node as KnockbackComponent
		var direct := node.get_node_or_null("KnockbackComponent")
		if direct is KnockbackComponent:
			return direct as KnockbackComponent
		for child in node.get_children():
			if child is KnockbackComponent:
				return child as KnockbackComponent
		node = node.get_parent()
	return null


func _connect_health() -> void:
	if health_component == null:
		return
	if not health_component.died.is_connected(_on_health_died):
		health_component.died.connect(_on_health_died)


func _on_health_died() -> void:
	died.emit()
