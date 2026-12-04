class_name Queen
extends "res://entities/npcs/guide.gd"

const WEAPON_PICKUP := preload("res://weapons/weapon_pickup.tscn")
const POTION_CHANCE := 0.08
const WEAPON_CHANCE := 0.02

@export_range(0, 100) var offering_cost := 5
## Можно задать отдельный ключ для разных комнат, созданных из одной сцены.
@export var offering_location_id: StringName

@onready var speech: Label = $Dialogue/Text

var _awaiting_offering := false


func _process(delta: float) -> void:
	super._process(delta)
	if not dialogue.visible:
		_awaiting_offering = false


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not can_talk():
		return
	get_viewport().set_input_as_handled()
	if not dialogue.visible:
		_show_offer()
	elif _awaiting_offering:
		_accept_offering()
	else:
		dialogue.hide()


func _show_offer() -> void:
	dialogue.show()
	prompt.hide()
	if GameState.has_queen_offering(_offering_location()):
		speech.text = "Я уже приняла твоё подношение."
		return
	_awaiting_offering = true
	speech.text = "[E] Сделать подношение\n%d монет" % offering_cost


func _accept_offering() -> void:
	var location_id := _offering_location()
	if GameState.has_queen_offering(location_id):
		_awaiting_offering = false
		speech.text = "Я уже приняла твоё подношение."
		return
	if not GameState.try_make_queen_offering(location_id, offering_cost):
		speech.text = "Не хватает монет для подношения."
		return

	_awaiting_offering = false
	speech.text = _reward_for_roll(randf())


func _offering_location() -> StringName:
	if not offering_location_id.is_empty():
		return offering_location_id
	var scene := get_tree().current_scene
	if scene != null:
		return StringName(scene.scene_file_path) if not scene.scene_file_path.is_empty() else scene.name
	return StringName(get_path())


func _reward_for_roll(roll: float) -> String:
	if roll < WEAPON_CHANCE:
		var weapons: Array[WeaponData] = []
		if is_instance_valid(hero):
			for weapon in hero.weapon_holder.weapons:
				if weapon != null and weapon.id not in [GameState.equipped_weapon_id, &"excalibur"]:
					weapons.append(weapon)
		if not weapons.is_empty():
			var gift: WeaponData = weapons.pick_random()
			var origin := to_global(Vector2(0, 15))
			if WeaponPickup.spawn_drop(self, WEAPON_PICKUP, gift, origin, Vector2.DOWN) != null:
				return "Прими мой дар: %s." % gift.display_name
	elif roll < WEAPON_CHANCE + POTION_CHANCE:
		var gift: PotionData = GameState.POTIONS.pick_random()
		GameState.add_potion(gift)
		return "Прими мой дар: %s." % gift.display_name
	return "Принято. Благодарю тебя, рыцарь."
