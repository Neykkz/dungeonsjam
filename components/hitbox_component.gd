class_name HitboxComponent
extends Area2D

## Универсальная зона нанесения урона. Работает с HurtboxComponent,
## а также с любым узлом, у которого есть take_damage().

signal target_hit(hurtbox: Node, target: Node2D, damage: float)
signal limit_reached

@export var damage: float = 10.0
@export var knockback_force: float = 0.0
@export var auto_apply_damage: bool = true
@export var hit_once_per_target: bool = true
## 0 — без ограничения количества целей.
@export var max_targets: int = 0
## Слой, на котором лежат HurtboxComponent.
@export_flags_2d_physics var target_mask: int = 2

var source: Node
var _hit_targets: Array[Node] = []
var _limit_notified: bool = false


func _ready() -> void:
	monitoring = true
	monitorable = false
	# Hitboxes only look for targets; on layer 1 they would block enemy shots aimed at the hero.
	collision_layer = 0
	collision_mask = target_mask
	if source == null:
		source = get_parent()
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func set_source(node: Node) -> void:
	source = node


func reset_hits() -> void:
	_hit_targets.clear()
	_limit_notified = false


func apply_damage_to(hurtbox: Node, target: Node2D, amount: float, direction: Vector2 = Vector2.ZERO) -> bool:
	if hurtbox == null:
		return false
	if hurtbox.has_method("receive_hit"):
		return bool(hurtbox.call("receive_hit", amount, source, direction, knockback_force, global_position))
	if target != null and target.has_method("take_damage"):
		target.take_damage(amount, direction * knockback_force, source)
		return true
	return false


func _on_area_entered(area: Area2D) -> void:
	var hurtbox := area as HurtboxComponent
	if hurtbox != null:
		_hit_hurtbox(hurtbox)
		return
	var nested := _find_hurtbox(area)
	if nested != null:
		_hit_hurtbox(nested)
		return
	if area.has_method("receive_hit"):
		_hit_receiver(area)
	elif area.has_method("take_damage"):
		_hit_direct(area)


func _on_body_entered(body: Node2D) -> void:
	var nested := _find_hurtbox(body)
	if nested != null:
		_hit_hurtbox(nested)
		return
	if body.has_method("receive_hit"):
		_hit_receiver(body)
	elif body.has_method("take_damage"):
		_hit_direct(body)


func _hit_hurtbox(hurtbox: HurtboxComponent) -> void:
	var target := hurtbox.get_actor()
	if target == null:
		target = hurtbox
	if not hurtbox.can_receive_hit() or not _can_hit_target(target):
		return
	var direction := global_position.direction_to(target.global_position)
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	if auto_apply_damage and not apply_damage_to(hurtbox, target, damage, direction):
		return
	_hit_targets.append(target)
	target_hit.emit(hurtbox, target, damage)
	_check_limit()


func _hit_direct(target: Node2D) -> void:
	if not _can_hit_target(target):
		return
	_hit_targets.append(target)
	var direction := (target.global_position - global_position).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	if auto_apply_damage and target.has_method("take_damage"):
		target.take_damage(damage, direction * knockback_force, source)
	target_hit.emit(null, target, damage)
	_check_limit()


func _hit_receiver(target: Node2D) -> void:
	if not _can_hit_target(target):
		return
	_hit_targets.append(target)
	var direction := (target.global_position - global_position).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	if auto_apply_damage:
		target.call("receive_hit", damage, source, direction, knockback_force, global_position)
	target_hit.emit(target, target, damage)
	_check_limit()


func _can_hit_target(target: Node2D) -> bool:
	return not _limit_notified and not target.is_queued_for_deletion() \
		and not (is_instance_valid(source) and source.is_queued_for_deletion()) \
		and not (hit_once_per_target and target in _hit_targets)


func _check_limit() -> void:
	if max_targets <= 0 or _limit_notified:
		return
	if _hit_targets.size() >= max_targets:
		_limit_notified = true
		limit_reached.emit()


func _find_hurtbox(root: Node) -> HurtboxComponent:
	if root is HurtboxComponent:
		return root as HurtboxComponent
	var direct := root.get_node_or_null("HurtboxComponent")
	if direct is HurtboxComponent:
		return direct as HurtboxComponent
	for child in root.get_children():
		if child is HurtboxComponent:
			return child as HurtboxComponent
		var nested := _find_hurtbox(child)
		if nested != null:
			return nested
	return null
