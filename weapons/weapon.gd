class_name Weapon
extends Node2D

## Базовая сцена оружия в руках: визуал, прицеливание и спавн своей атаки.
## Не знает о конкретном игроке или уровне — получает данные и направление.

signal attack_fired(attack: Node)
signal attack_finished

@export var hand_distance: float = 8.0
## Насколько далеко от игрока появляется снаряд/эффект. 0 — по центру игрока.
@export var attack_spawn_offset: float = 8.0

var data: WeaponData
var aim_direction: Vector2 = Vector2.RIGHT

var _cooldown_left: float = 0.0
var _active_attack: Node
var _sprite: Sprite2D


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
	if data == null or data.projectile_scene == null:
		return false
	if _cooldown_left > 0.0 or _active_attack != null:
		return false

	var launch_direction := get_launch_direction()
	var origin := global_position + launch_direction * attack_spawn_offset * _world_scale()
	var attack := SpawnUtils.spawn(self, data.projectile_scene, origin)
	if attack == null:
		return false
	if attack.has_method("launch"):
		attack.call("launch", global_position, launch_direction, data.damage)

	_track_active_attack(attack)
	attack_fired.emit(attack)
	return true


## Переопределяется оружием, которому нужен курсор вместо направления движения.
func get_launch_direction() -> Vector2:
	return aim_direction


## Вызывается WeaponHolder при отпускании кнопки атаки. Нужно оружию с зарядом.
func cancel_attack() -> void:
	pass


func set_attack_held(_held: bool) -> void:
	pass


func _track_active_attack(attack: Node) -> void:
	_cooldown_left = maxf(0.01, data.cooldown)
	if data == null or not data.hide_hand_while_active:
		_update_visual()
		return
	_active_attack = attack
	if _sprite != null:
		_sprite.visible = false
	if attack.has_signal("finished"):
		attack.connect("finished", _on_attack_ended, CONNECT_ONE_SHOT)
	attack.tree_exited.connect(_on_attack_ended, CONNECT_ONE_SHOT)
	_update_visual()


func is_charging() -> bool:
	return false


func get_charge_ratio() -> float:
	return 0.0


func is_attacking() -> bool:
	return _active_attack != null


func get_cooldown_left() -> float:
	return _cooldown_left


func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - delta)


func _update_visual() -> void:
	if _sprite == null:
		return
	var offset := data.hand_offset if data != null else Vector2.ZERO
	_sprite.position = aim_direction * hand_distance + offset
	_sprite.rotation = aim_direction.angle()
	if _active_attack != null:
		_sprite.visible = false


func _on_attack_ended() -> void:
	if _active_attack == null:
		return
	_active_attack = null
	if _sprite != null:
		_sprite.visible = true
	_update_visual()
	attack_finished.emit()


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
