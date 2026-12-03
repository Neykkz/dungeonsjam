class_name PlayerInventory
extends Node

const WEAPON_CONTROLLER_SCENE := preload("res://weapons/weapon_controller.tscn")

signal item_collected(item_id: String, item_name: String, is_weapon: bool)

## Количество предметов по их id.
var items: Dictionary = {}
## id экипированного оружия (пустая строка — оружия нет).
var equipped_weapon: String = ""


func _ready() -> void:
	equipped_weapon = String(GameState.equipped_weapon_id)
	GameState.weapon_changed.connect(_on_weapon_changed)
	_ensure_weapon_controller()


## Любой игрок с инвентарём автоматически получает контроллер оружия.
func _ensure_weapon_controller() -> void:
	var owner_node := get_parent()
	if owner_node == null or owner_node.get_node_or_null("WeaponController") != null:
		return
	# add_child из _ready заблокирован, пока родитель собирает детей.
	owner_node.add_child.call_deferred(WEAPON_CONTROLLER_SCENE.instantiate())


func collect_item(item_id: String, item_name: String, is_weapon: bool = false) -> void:
	if item_id.is_empty():
		item_id = item_name.to_lower()
	items[item_id] = int(items.get(item_id, 0)) + 1
	if is_weapon:
		var weapon_id := StringName(item_id)
		if GameState.is_weapon_unlocked(weapon_id):
			GameState.equip_weapon(weapon_id)
	equipped_weapon = String(GameState.equipped_weapon_id)
	item_collected.emit(item_id, item_name, is_weapon)


func collect_weapon(weapon: WeaponData) -> void:
	if weapon == null:
		return
	collect_item(String(weapon.id), weapon.display_name, true)
	GameState.unlock_weapon(weapon.id)
	GameState.equip_weapon(weapon.id)
	equipped_weapon = String(GameState.equipped_weapon_id)


func get_item_count(item_id: String) -> int:
	return int(items.get(item_id, 0))


func _on_weapon_changed(weapon_id: StringName) -> void:
	equipped_weapon = String(weapon_id)
