class_name LootItem
extends Node2D

## Данные предмета, которые попадут в инвентарь игрока.
@export var item_id: String = ""
@export var item_name: String = ""
@export var is_weapon: bool = false
## Если задано, предмет разблокирует и экипирует это оружие.
@export var weapon_data: WeaponData

@export_group("Pickup")
## Длительность короткого вылета из сундука.
@export_range(0.25, 0.3, 0.01) var drop_duration: float = 0.28
## Скорость притягивания к игроку в пикселях в секунду.
@export var homing_speed: float = 520.0
## Ускорение притягивания, чтобы предмет «всасывался» к игроку.
@export var homing_acceleration: float = 1400.0
## Расстояние, на котором предмет считается подобранным.
@export var pickup_distance: float = 10.0

var _dropping: bool = false
var _homing: bool = false
var _current_speed: float = 0.0


func _ready() -> void:
	add_to_group("loot")


func start_drop(direction: Vector2 = Vector2.ZERO) -> void:
	if _dropping or _homing:
		return
	_dropping = true
	if direction == Vector2.ZERO:
		direction = Vector2(randf_range(-1.0, 1.0), randf_range(0.4, 1.0)).normalized()
	var start := global_position
	var target := start + direction * randf_range(14.0, 26.0)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "global_position", target, drop_duration)
	tween.tween_callback(_begin_homing)


func _begin_homing() -> void:
	_dropping = false
	_homing = true
	_current_speed = homing_speed * 0.35


func _physics_process(delta: float) -> void:
	if not _homing:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var to_player := player.global_position - global_position
	if to_player.length() <= pickup_distance:
		_collect(player)
		return
	_current_speed = minf(_current_speed + homing_acceleration * delta, homing_speed)
	global_position += to_player.normalized() * _current_speed * delta


func _collect(player: Node) -> void:
	var inventory := player.get_node_or_null("PlayerInventory") as PlayerInventory
	if inventory != null:
		if weapon_data != null:
			inventory.collect_weapon(weapon_data)
		else:
			inventory.collect_item(item_id, item_name, is_weapon)
	elif weapon_data != null:
		GameState.unlock_weapon(weapon_data.id)
		GameState.equip_weapon(weapon_data.id)
	queue_free()
