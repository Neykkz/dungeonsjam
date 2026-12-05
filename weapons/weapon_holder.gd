class_name WeaponHolder
extends Node2D

## Универсальный слот экипировки. Игрок/враг/ловушка вызывает только attack().
## Вся логика конкретного оружия находится в сцене оружия и его снаряда.

@export var weapons: Array[WeaponData] = []

var aim_direction: Vector2 = Vector2.RIGHT

var _current_data: WeaponData
var _current_weapon: Weapon


func _ready() -> void:
	GameState.weapon_changed.connect(_on_weapon_changed)
	_equip_from_state()


func attack(direction: Vector2 = Vector2.ZERO) -> bool:
	set_aim(direction)
	if _current_weapon == null:
		return false
	var started := _current_weapon.attack()
	if started and not _current_weapon.is_charging():
		GameAudio.play_cue(&"swing")
	return started


func cancel_attack() -> void:
	if _current_weapon != null:
		_current_weapon.cancel_attack()


func retarget_attack(direction: Vector2) -> void:
	if _current_weapon != null:
		_current_weapon.retarget_attack(direction)


func release_attack() -> void:
	if _current_weapon != null:
		_current_weapon.set_attack_held(false)


func get_weapon_data(weapon_id: StringName) -> WeaponData:
	return _find_data(weapon_id)


func set_aim(direction: Vector2) -> void:
	if direction != Vector2.ZERO:
		aim_direction = direction.normalized()
	if _current_weapon != null:
		_current_weapon.set_aim(aim_direction)


func equip(weapon_id: StringName) -> void:
	GameState.equip_weapon(weapon_id)


func get_weapon_id() -> StringName:
	return _current_data.id if _current_data != null else &""


func get_weapon_name() -> String:
	return _current_data.display_name if _current_data != null else ""


func get_attack_charge() -> float:
	return _current_weapon.get_attack_charge() if _current_weapon != null else 0.0


func update_runup(direction: Vector2, delta: float) -> void:
	if _current_weapon != null:
		_current_weapon.update_runup(direction, delta)


func get_pose_direction(facing: Vector2) -> Vector2:
	return _current_weapon.get_pose_direction(facing) if _current_weapon != null else facing


func draw_held(canvas: CanvasItem, grip: Vector2, direction: Vector2) -> void:
	if _current_weapon != null:
		_current_weapon.draw_held(canvas, grip, direction)


func has_weapon() -> bool:
	return _current_data != null


func _equip_from_state() -> void:
	_clear_weapon()
	_current_data = _find_data(GameState.equipped_weapon_id)
	if _current_data == null or _current_data.weapon_scene == null:
		return
	var instance := _current_data.weapon_scene.instantiate()
	if not instance is Weapon:
		instance.queue_free()
		return
	_current_weapon = instance as Weapon
	add_child(_current_weapon)
	_current_weapon.setup(_current_data)
	_current_weapon.set_aim(aim_direction)


func _find_data(weapon_id: StringName) -> WeaponData:
	for weapon in weapons:
		if weapon != null and weapon.id == weapon_id:
			return weapon
	return null


func _clear_weapon() -> void:
	if is_instance_valid(_current_weapon):
		_current_weapon.queue_free()
	_current_weapon = null
	_current_data = null


func _on_weapon_changed(_weapon_id: StringName) -> void:
	_equip_from_state()
