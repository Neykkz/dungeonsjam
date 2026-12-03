extends Node

## Глобальное состояние прогресса. Autoload, живёт между сценами и комнатами.

signal weapon_changed(weapon_id: StringName)

const DEFAULT_WEAPON: StringName = &"wooden_sword"

## Разблокированные оружия: id -> true.
var unlocked_weapons: Dictionary = {DEFAULT_WEAPON: true}
## Текущее оружие в руках.
var equipped_weapon_id: StringName = DEFAULT_WEAPON


func unlock_weapon(weapon_id: StringName) -> void:
	if weapon_id == &"":
		return
	unlocked_weapons[weapon_id] = true


func equip_weapon(weapon_id: StringName) -> void:
	if not unlocked_weapons.has(weapon_id):
		return
	if equipped_weapon_id == weapon_id:
		return
	equipped_weapon_id = weapon_id
	weapon_changed.emit(weapon_id)


func is_weapon_unlocked(weapon_id: StringName) -> bool:
	return unlocked_weapons.has(weapon_id)


func reset_progress() -> void:
	unlocked_weapons = {DEFAULT_WEAPON: true}
	equipped_weapon_id = DEFAULT_WEAPON
	weapon_changed.emit(equipped_weapon_id)
