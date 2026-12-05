class_name Weapon
extends Node2D

## Базовая сцена оружия в руках: визуал, прицеливание и спавн своей атаки.
## Не знает о конкретном игроке или уровне — получает данные и направление.

signal attack_fired(attack: Node)
signal attack_finished

@export var hand_distance: float = 8.0
## Насколько далеко от игрока появляется снаряд/эффект. 0 — по центру игрока.
@export var attack_spawn_offset: float = 8.0
@export var cooldown_after_attack_finishes := false

var data: WeaponData
var aim_direction: Vector2 = Vector2.RIGHT

var _cooldown_left: float = 0.0
var _active_attack: Node
var _sprite: Sprite2D
var _recoil_left := 0.0
var _recoil_direction := Vector2.ZERO
var _charge_pose := 0.0

const RECOIL_DURATION := 0.18


func _ready() -> void:
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	_update_visual()


func setup(weapon_data: WeaponData) -> void:
	data = weapon_data
	if _sprite != null:
		if data != null and data.texture != null:
			_sprite.texture = data.texture
		if data != null:
			_sprite.scale = data.texture_scale
	_update_visual()


func set_aim(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	aim_direction = direction.normalized()
	_update_visual()


func attack() -> bool:
	if not _can_attack():
		return false
	return _complete_attack(_perform_attack())


func _can_attack() -> bool:
	return data != null and _cooldown_left <= 0.0 and not is_instance_valid(_active_attack)


func _perform_attack() -> Node:
	if data.projectile_scene == null:
		return null
	var direction := get_launch_direction()
	var origin := global_position + direction * attack_spawn_offset * _world_scale()
	return _spawn_attack(origin, direction)


func _spawn_attack(origin: Vector2, direction: Vector2) -> Node:
	var spawned := SpawnUtils.spawn(self, data.projectile_scene, origin)
	if spawned != null and spawned.has_method("launch"):
		spawned.call("launch", global_position, direction, get_attack_damage(data.damage))
	return spawned


func _complete_attack(spawned: Node) -> bool:
	if spawned == null:
		return false
	_recoil_left = RECOIL_DURATION
	_recoil_direction = get_launch_direction()
	_track_active_attack(spawned)
	attack_fired.emit(spawned)
	return true


func get_attack_damage(base_damage: float) -> float:
	var holder := get_parent()
	var actor := holder.get_parent() if holder != null else null
	if actor == null or not actor.is_in_group("player"):
		return base_damage
	var bonus := float(actor.call("get_weapon_damage_bonus")) if actor.has_method("get_weapon_damage_bonus") else 0.0
	return base_damage * GameState.damage_multiplier + bonus


func _get_attack_cooldown() -> float:
	return data.cooldown


func get_launch_direction() -> Vector2:
	return aim_direction


## Вызывается WeaponHolder при отпускании кнопки атаки. Нужно оружию с зарядом.
func cancel_attack() -> void:
	pass


func retarget_attack(_direction: Vector2) -> void:
	pass


func set_attack_held(_held: bool) -> void:
	pass


func _track_active_attack(attack_node: Node) -> void:
	if not cooldown_after_attack_finishes or not data.hide_hand_while_active:
		_cooldown_left = maxf(0.01, _get_attack_cooldown())
	if not data.hide_hand_while_active:
		_update_visual()
		return
	_active_attack = attack_node
	if _sprite != null:
		_sprite.visible = false
	var on_ended := _on_attack_ended.bind(attack_node.get_instance_id())
	if attack_node.has_signal("finished"):
		attack_node.connect("finished", on_ended, CONNECT_ONE_SHOT)
	attack_node.tree_exited.connect(on_ended, CONNECT_ONE_SHOT)
	_update_visual()


func is_charging() -> bool:
	return false


func get_charge_ratio() -> float:
	return 0.0


func get_attack_charge() -> float:
	if is_attacking():
		return 0.0
	if is_charging():
		return get_charge_ratio()
	return 1.0 - clampf(_cooldown_left / maxf(_get_attack_cooldown(), 0.01), 0.0, 1.0)


func update_runup(_direction: Vector2, _delta: float) -> void:
	pass


func is_attacking() -> bool:
	return is_instance_valid(_active_attack)


func get_pose_direction(facing: Vector2) -> Vector2:
	return facing


func draw_held(_canvas: CanvasItem, _grip: Vector2, _direction: Vector2) -> void:
	pass


func get_cooldown_left() -> float:
	return _cooldown_left


func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		var holder := get_parent()
		var actor := holder.get_parent() if holder != null else null
		var rate := 1.0
		if actor != null and actor.has_method("get_weapon_cooldown_rate"):
			rate = float(actor.call("get_weapon_cooldown_rate"))
		_cooldown_left = maxf(0.0, _cooldown_left - delta * rate)

	var charge := get_charge_ratio() if is_charging() else 0.0
	var was_recoiling := _recoil_left > 0.0
	var previous_charge := _charge_pose
	_recoil_left = maxf(0.0, _recoil_left - delta)
	_charge_pose = move_toward(_charge_pose, charge, delta * 6.0)
	if was_recoiling or previous_charge != _charge_pose:
		_update_visual()


func _update_visual() -> void:
	if _sprite == null:
		return
	var offset := data.hand_offset if data != null else Vector2.ZERO
	var recovery := _recoil_left / RECOIL_DURATION
	var recoil := recovery * recovery
	_sprite.position = aim_direction * (hand_distance - _charge_pose * 2.0) + offset - _recoil_direction * recoil * 2.2
	_sprite.rotation = aim_direction.angle() - (_charge_pose * 0.12 + recoil * 0.17) * aim_direction.x
	if _active_attack != null:
		_sprite.visible = false


func _on_attack_ended(attack_id: int) -> void:
	if not is_instance_valid(_active_attack) or _active_attack.get_instance_id() != attack_id:
		return
	_active_attack = null
	if cooldown_after_attack_finishes:
		_cooldown_left = maxf(0.01, _get_attack_cooldown())
	if _sprite != null:
		_sprite.visible = true
	_update_visual()
	attack_finished.emit()


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
