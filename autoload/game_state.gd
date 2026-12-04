extends Node

## Глобальное состояние прогресса. Autoload, живёт между сценами и комнатами.

signal weapon_changed(weapon_id: StringName)
signal potions_changed
signal player_deaths_changed(total_deaths: int)

const MAX_HEALTH := 6
const ROOM_COUNT := 9
const SHOP_ROOM := ROOM_COUNT - 1
const ANIMATED_DEATHS := 2
const DEATH_SEQUENCE := preload("res://entities/hero/death_sequence.tscn")
const RESPAWN_SCENES: Array[String] = [
	"res://locations/room_prototype/ending_2_room.tscn",
	"res://locations/room_prototype/ending_3_room.tscn",
	"res://locations/room_prototype/ending_4_room.tscn",
]
const WOODEN_SWORD: StringName = &"wooden_sword"
const POTIONS: Array[PotionData] = [
	preload("res://items/potions/healing.tres"),
	preload("res://items/potions/speed.tres"),
	preload("res://items/potions/strength.tres"),
]
const CHEAT_SCRIPTS := [
	"res://cheats/clear_enemies.gd",
	"res://cheats/player_death_debug.gd",
]

## Разблокированные оружия: id -> true.
var unlocked_weapons: Dictionary = {}
## Текущее оружие в руках.
var equipped_weapon_id: StringName = &""
var coins: int = 0
var player_health: int = MAX_HEALTH
var player_deaths := 0:
	set(total):
		if player_deaths == total:
			return
		player_deaths = total
		player_deaths_changed.emit(total)
var death_sequence_playing := false
var potions: Array[PotionData] = []
var shop_abandoned := false
var speed_multiplier := 1.0
var damage_multiplier := 1.0
var _queen_audiences: Dictionary[StringName, bool] = {}
var _queen_offerings: Dictionary[StringName, int] = {}
var _coins_spent_on_route := 0
var _shop_landing_pending := false
var _speed_left := 0.0
var _strength_left := 0.0


func _ready() -> void:
	if OS.is_debug_build():
		_load_cheats.call_deferred()


func _load_cheats() -> void:
	for path: String in CHEAT_SCRIPTS:
		if ResourceLoader.exists(path, "Script"):
			var script := load(path) as Script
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


func reset_coins() -> void:
	coins = 0
	_coins_spent_on_route = 0
	EventBus.coins_changed.emit(coins)


func try_spend_coins(amount: int) -> bool:
	if amount < 0 or amount > coins:
		return false
	coins -= amount
	_coins_spent_on_route += amount
	EventBus.coins_changed.emit(coins)
	return true


func get_shop_price_floor() -> int:
	return coins + _coins_spent_on_route


func get_queen_shop_price() -> int:
	return coins + 1 if _queen_offerings.values().has(5) else -1


func has_completed_queen_audience(location_id: StringName) -> bool:
	return _queen_audiences.has(location_id)


func complete_queen_audience(location_id: StringName) -> void:
	_queen_audiences[location_id] = true


func has_queen_offering(location_id: StringName) -> bool:
	return _queen_offerings.has(location_id)


func try_make_queen_offering(location_id: StringName, amount: int) -> bool:
	if has_queen_offering(location_id):
		return false
	_queen_offerings[location_id] = amount
	if try_spend_coins(amount):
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


func respawn_after_death() -> void:
	if player_health != 0 or death_sequence_playing:
		return

	var death_count := player_deaths + 1
	if death_count <= ANIMATED_DEATHS:
		await _play_death_sequence()
	var scene_index := mini(death_count, RESPAWN_SCENES.size()) - 1
	var scene_path := RESPAWN_SCENES[scene_index]
	var error := get_tree().change_scene_to_file(scene_path)
	if error == OK:
		# The destination hero reads this value in _ready().
		player_health = MAX_HEALTH
	else:
		push_error("Не удалось открыть %s после смерти: %s" % [scene_path, error_string(error)])
	player_deaths = death_count


func _play_death_sequence() -> void:
	var tree := get_tree()
	var was_paused := tree.paused
	var sequence := DEATH_SEQUENCE.instantiate()
	death_sequence_playing = true
	tree.paused = true
	add_child(sequence)
	await sequence.finished
	sequence.queue_free()
	death_sequence_playing = false
	tree.paused = was_paused


func return_to_start() -> Error:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var error := get_tree().change_scene_to_file(main_scene)
	if error == OK:
		_coins_spent_on_route = 0
	return error


func return_from_shop() -> Error:
	var error := return_to_start()
	if error == OK:
		shop_abandoned = true
		_shop_landing_pending = true
	return error


func consume_shop_landing() -> bool:
	var pending := _shop_landing_pending
	_shop_landing_pending = false
	return pending


func restart_run() -> Error:
	if death_sequence_playing:
		return ERR_BUSY
	var error := return_to_start()
	if error == OK:
		reset_progress()
	return error


func reset_progress() -> void:
	player_health = MAX_HEALTH
	potions.clear()
	shop_abandoned = false
	_shop_landing_pending = false
	_queen_audiences.clear()
	_queen_offerings.clear()
	_speed_left = 0.0
	_strength_left = 0.0
	tick_potion_effects(0.0)
	unlocked_weapons.clear()
	equipped_weapon_id = &""

	reset_coins()
	player_deaths = 0
	potions_changed.emit()
	weapon_changed.emit(equipped_weapon_id)
