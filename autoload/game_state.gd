extends Node

## Глобальное состояние прогресса. Autoload, живёт между сценами и комнатами.

signal weapon_changed(weapon_id: StringName)

const MAX_HEALTH := 6
const ROOM_COUNT := 9
const SHOP_ROOM := ROOM_COUNT - 1
const WOODEN_SWORD: StringName = &"wooden_sword"
const CHEATS_SCRIPT := "res://cheats/clear_enemies.gd"

## Разблокированные оружия: id -> true.
var unlocked_weapons: Dictionary = {}
## Текущее оружие в руках.
var equipped_weapon_id: StringName = &""
var coins: int = 0
var player_health: int = MAX_HEALTH


func _ready() -> void:
	if OS.is_debug_build() and FileAccess.file_exists(CHEATS_SCRIPT):
		_load_cheats.call_deferred()


func _load_cheats() -> void:
	var script := load(CHEATS_SCRIPT) as Script
	if script != null and script.can_instantiate():
		add_child(script.new())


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


func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	coins += amount
	EventBus.coins_changed.emit(coins)


func try_spend_coins(amount: int) -> bool:
	if amount < 0 or amount > coins:
		return false
	coins -= amount
	EventBus.coins_changed.emit(coins)
	return true


func restart_run() -> Error:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var error := get_tree().change_scene_to_file(main_scene)
	if error == OK:
		reset_progress()
	return error


func reset_progress() -> void:
	coins = 0
	player_health = MAX_HEALTH
	EventBus.coins_changed.emit(coins)
	unlocked_weapons.clear()
	equipped_weapon_id = &""
	weapon_changed.emit(equipped_weapon_id)
