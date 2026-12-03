class_name WeaponController
extends Node2D

## Универсальный контроллер оружия игрока. Добавляется ребёнком к узлу из группы "player".
## Сцены атак спавнятся в get_tree().current_scene, поэтому работают на любой карте.

@export var weapons: Array[WeaponData] = []
@export var spawn_offset: float = 8.0

@onready var hand_sprite: Sprite2D = $HandSprite

var _current_weapon: WeaponData
var _facing := Vector2.RIGHT
var _cooldown_left := 0.0
var _busy := false
var _active_attack: Node


func _ready() -> void:
	GameState.weapon_changed.connect(_on_weapon_changed)
	_refresh_weapon()
	_update_hand()


func _process(delta: float) -> void:
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction != Vector2.ZERO:
		_facing = direction.normalized()
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	_update_hand()


## Возвращает true, если атака обработана оружием из инвентаря.
## false означает, что нужно использовать базовый меч.
func try_attack() -> bool:
	if _current_weapon == null:
		return false
	if _busy or _cooldown_left > 0.0:
		return true
	if _current_weapon.attack_scene == null:
		return true

	var attack := _current_weapon.attack_scene.instantiate()
	var container := get_tree().current_scene
	if container == null:
		container = get_parent()
	container.add_child(attack)

	var scale_factor := get_global_transform().get_scale().x
	var origin := global_position
	attack.global_position = origin + _facing * spawn_offset * scale_factor
	if attack.has_method("launch"):
		attack.launch(origin, _facing, _current_weapon.damage)

	_cooldown_left = _current_weapon.cooldown

	if _current_weapon.hide_hand_while_active:
		_busy = true
		_active_attack = attack
		if attack.has_signal("finished"):
			attack.finished.connect(_on_attack_finished, CONNECT_ONE_SHOT)
		attack.tree_exited.connect(_on_attack_tree_exited.bind(attack), CONNECT_ONE_SHOT)
	_update_hand()
	return true


func has_custom_weapon() -> bool:
	return _current_weapon != null


func get_weapon_id() -> StringName:
	return _current_weapon.id if _current_weapon != null else GameState.DEFAULT_WEAPON


func get_weapon_name() -> String:
	return _current_weapon.display_name if _current_weapon != null else "Wooden Sword"


func _refresh_weapon() -> void:
	_current_weapon = null
	for weapon in weapons:
		if weapon != null and weapon.id == GameState.equipped_weapon_id:
			_current_weapon = weapon
			break
	if _current_weapon != null:
		hand_sprite.texture = _current_weapon.hand_texture
		hand_sprite.scale = _current_weapon.hand_scale
	else:
		hand_sprite.texture = null
	_update_hand()


func _update_hand() -> void:
	if _current_weapon == null or _busy:
		hand_sprite.visible = false
		return
	hand_sprite.visible = true
	hand_sprite.position = _facing * spawn_offset + _current_weapon.hand_offset
	hand_sprite.rotation = _facing.angle()
	hand_sprite.scale = _current_weapon.hand_scale


func _on_attack_finished() -> void:
	_busy = false
	_active_attack = null
	_update_hand()


func _on_attack_tree_exited(attack: Node) -> void:
	if _active_attack != attack:
		return
	_busy = false
	_active_attack = null
	_update_hand()


func _on_weapon_changed(_weapon_id: StringName) -> void:
	_cooldown_left = 0.0
	_refresh_weapon()
