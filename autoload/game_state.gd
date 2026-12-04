extends Node

## Глобальное состояние прогресса. Autoload, живёт между сценами и комнатами.

signal weapon_changed(weapon_id: StringName)
signal potions_changed
signal queen_offering_made

const MAX_HEALTH := 6
const ROOM_COUNT := 9
const SHOP_ROOM := ROOM_COUNT - 1
const WOODEN_SWORD: StringName = &"wooden_sword"
const POTIONS: Array[PotionData] = [
	preload("res://items/potions/healing.tres"),
	preload("res://items/potions/speed.tres"),
	preload("res://items/potions/strength.tres"),
]
const CHEATS_SCRIPT := "res://cheats/clear_enemies.gd"

## Разблокированные оружия: id -> true.
var unlocked_weapons: Dictionary = {}
## Текущее оружие в руках.
var equipped_weapon_id: StringName = &""
var coins: int = 0
var player_health: int = MAX_HEALTH
var potions: Array[PotionData] = []
var speed_multiplier := 1.0
var damage_multiplier := 1.0
var _queen_offerings: Dictionary[StringName, bool] = {}
var _speed_left := 0.0
var _strength_left := 0.0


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


func has_queen_offering(location_id: StringName) -> bool:
	return _queen_offerings.has(location_id)


func has_made_queen_offering() -> bool:
	return not _queen_offerings.is_empty()


func try_make_queen_offering(location_id: StringName, amount: int) -> bool:
	if has_queen_offering(location_id):
		return false
	_queen_offerings[location_id] = true
	if try_spend_coins(amount):
		queen_offering_made.emit()
		return true
	_queen_offerings.erase(location_id)
	return false


func add_potion(potion: PotionData) -> void:
	potions.append(potion)
	potions_changed.emit()


func get_usable_potion() -> PotionData:
	for potion in potions:
		if potion.kind != PotionData.Kind.HEALING or player_health < MAX_HEALTH:
			return potion
	return null


func consume_potion() -> bool:
	var potion := get_usable_potion()
	if potion == null:
		return false
	potions.erase(potion)
	match potion.kind:
		PotionData.Kind.HEALING:
			player_health = mini(MAX_HEALTH, player_health + roundi(potion.amount))
		PotionData.Kind.SPEED:
			speed_multiplier = potion.amount
			_speed_left = potion.duration
		PotionData.Kind.STRENGTH:
			damage_multiplier = potion.amount
			_strength_left = potion.duration
	potions_changed.emit()
	return true


func tick_potion_effects(delta: float) -> void:
	_speed_left = maxf(0.0, _speed_left - delta)
	_strength_left = maxf(0.0, _strength_left - delta)
	if _speed_left <= 0.0:
		speed_multiplier = 1.0
	if _strength_left <= 0.0:
		damage_multiplier = 1.0


func restart_run() -> Error:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var error := get_tree().change_scene_to_file(main_scene)
	if error == OK:
		reset_progress()
	return error


func reset_progress() -> void:
	coins = 0
	player_health = MAX_HEALTH
	potions.clear()
	_queen_offerings.clear()
	_speed_left = 0.0
	_strength_left = 0.0
	tick_potion_effects(0.0)
	potions_changed.emit()
	EventBus.coins_changed.emit(coins)
	unlocked_weapons.clear()
	equipped_weapon_id = &""
	weapon_changed.emit(equipped_weapon_id)
