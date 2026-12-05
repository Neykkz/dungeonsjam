extends Node

## Глобальное состояние прогресса. Autoload, живёт между сценами и комнатами.

signal weapon_changed(weapon_id: StringName)
signal potions_changed
signal player_deaths_changed(total_deaths: int)

const MAX_HEALTH := 6
const ROOM_COUNT := 9
const SHOP_ROOM := ROOM_COUNT - 1
const ARENA_SCENE := "res://locations/arena/arena.tscn"
const START_ROOM := "res://locations/room_prototype/ending_1_room.tscn"
const Skills := preload("res://entities/hero/hero_skills.gd")
const ScreenFade := preload("res://ui/screen_fade.gd")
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
const CHEATS_SETTINGS_PATH := "user://cheats.cfg"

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
var _unlocked_skills: Array[int] = []
var _choosing_skill := false
var _death_transition_active := false
var _chest_drop_retention: Dictionary[StringName, float] = {}
var _cheat_nodes: Array[Node] = []


func _ready() -> void:
	var settings := ConfigFile.new()
	settings.load(CHEATS_SETTINGS_PATH)
	if bool(settings.get_value("cheats", "enabled", false)):
		set_cheats_enabled.call_deferred(true)


func are_cheats_enabled() -> bool:
	return not _cheat_nodes.is_empty()


## Режим читов включается в настройках и запоминается между запусками.
func set_cheats_enabled(enabled: bool) -> void:
	if enabled == are_cheats_enabled():
		return
	if enabled:
		for path: String in CHEAT_SCRIPTS:
			if ResourceLoader.exists(path, "Script"):
				var script := load(path) as Script
				if script != null and script.can_instantiate():
					var cheat: Node = script.new()
					add_child(cheat)
					_cheat_nodes.append(cheat)
	else:
		for cheat in _cheat_nodes:
			if is_instance_valid(cheat):
				cheat.queue_free()
		_cheat_nodes.clear()
	var settings := ConfigFile.new()
	settings.set_value("cheats", "enabled", enabled)
	var error := settings.save(CHEATS_SETTINGS_PATH)
	if error != OK:
		push_error("Не удалось сохранить режим читов: %s" % error_string(error))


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


func _reset_weapons() -> void:
	unlocked_weapons.clear()
	equipped_weapon_id = &""
	weapon_changed.emit(equipped_weapon_id)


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
	if amount < 0 or amount > coins:
		return false
	_queen_offerings[location_id] = amount
	return try_spend_coins(amount)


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
	if player_health != 0 or _choosing_skill or _death_transition_active:
		return
	var tree := get_tree()
	var current_scene := tree.current_scene
	if current_scene == null:
		return
	_death_transition_active = true
	tree.paused = true
	GameAudio.silence_for_death()
	var death_count := player_deaths + 1
	var curtain := await ScreenFade.to_black(current_scene)
	var cutscene := (load("res://ui/death_skull.tscn") as PackedScene).instantiate()
	current_scene.add_child(cutscene)
	curtain.queue_free()
	await cutscene.play(death_count)
	cutscene.queue_free()
	_death_transition_active = false

	var remaining := get_available_skills()
	if death_count <= RESPAWN_SCENES.size() and not remaining.is_empty():
		var scene := load("res://ui/death_skill_choice.tscn") as PackedScene
		if scene != null:
			_choosing_skill = true
			var dialog := scene.instantiate()
			dialog.setup(remaining)
			current_scene.add_child(dialog)
			return
	_respawn()
	tree.paused = false


func has_skill(index: int) -> bool:
	return index in _unlocked_skills


func get_chest_drop_retention(weapon_id: StringName) -> float:
	return _chest_drop_retention.get(weapon_id, 1.0)


func record_chest_drop(weapon_id: StringName) -> void:
	_chest_drop_retention[weapon_id] = get_chest_drop_retention(weapon_id) * 0.8


func get_available_skills() -> Array[int]:
	var remaining: Array[int] = []
	for index in Skills.ACTIONS.size():
		if not has_skill(index):
			remaining.append(index)
	return remaining


func continue_after_death(index: int) -> Error:
	if not _choosing_skill or player_health != 0 or index not in get_available_skills():
		return ERR_INVALID_PARAMETER
	var error := _respawn()
	if error == OK:
		_unlocked_skills.append(index)
		_choosing_skill = false
		get_tree().paused = false
	return error


func _respawn() -> Error:
	var death_count := player_deaths + 1
	var scene_index := mini(death_count, RESPAWN_SCENES.size()) - 1
	var scene_path := RESPAWN_SCENES[scene_index]
	var error := get_tree().change_scene_to_file(scene_path)
	if error == OK:
		# The destination hero reads this value in _ready().
		player_health = MAX_HEALTH
		_reset_weapons()
		player_deaths = death_count
	else:
		push_error("Не удалось открыть %s после смерти: %s" % [scene_path, error_string(error)])
	return error


func return_to_start() -> Error:
	var error := get_tree().change_scene_to_file(START_ROOM)
	if error == OK:
		_coins_spent_on_route = 0
	return error


func return_from_shop() -> Error:
	var error := get_tree().change_scene_to_file(ARENA_SCENE)
	if error == OK:
		_coins_spent_on_route = 0
		shop_abandoned = true
		_shop_landing_pending = true
	return error


func consume_shop_landing() -> bool:
	var pending := _shop_landing_pending
	_shop_landing_pending = false
	return pending


func restart_run() -> Error:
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
	_unlocked_skills.clear()
	_choosing_skill = false
	_death_transition_active = false
	_chest_drop_retention.clear()
	tick_potion_effects(0.0)
	_reset_weapons()

	reset_coins()
	player_deaths = 0
	potions_changed.emit()
