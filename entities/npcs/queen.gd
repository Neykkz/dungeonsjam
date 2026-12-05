class_name Queen
extends "res://entities/npcs/guide.gd"

signal audience_finished

const WEAPON_PICKUP := preload("res://weapons/weapon_pickup.tscn")
const POTION_CHANCE := 0.08
const WEAPON_CHANCE := 0.02
const GREETING := "Храброе сердце! Я королева, и мою щедрость знают во всём королевстве."
const PROMISE := "За подношение я могу подарить зелье, оружие… или просто свою королевскую благодарность."

@export_range(0, 100) var offering_cost := 5
## Можно задать отдельный ключ для разных комнат, созданных из одной сцены.
@export var offering_location_id: StringName
@export var mandatory_audience := false
@export var keep_gift_in_room := false

@onready var audience: CanvasLayer = $Audience
@onready var audience_text: Label = $Audience/Overlay/Panel/Margin/Content/Text
@onready var choices: HBoxContainer = $Audience/Overlay/Panel/Margin/Content/Choices
@onready var accept_button: Button = choices.get_node("Yes")
@onready var decline_button: Button = choices.get_node("No")

var _audience_active := false
var _awaiting_choice := false
var _restore_movement := false
var _restore_keyboard := false


func _ready() -> void:
	accept_button.pressed.connect(_answer.bind(true))
	decline_button.pressed.connect(_answer.bind(false))
	if mandatory_audience:
		visibility_changed.connect(_start_when_visible)
		_start_when_visible()


func _start_when_visible() -> void:
	if is_visible_in_tree():
		_start_mandatory_audience.call_deferred()


func _start_mandatory_audience() -> void:
	if is_visible_in_tree():
		start_audience()


func _process(delta: float) -> void:
	if _audience_active or not has_pending_audience():
		prompt.hide()
		return
	super._process(delta)


func _input(event: InputEvent) -> void:
	if _audience_active and (event.is_action("interact") or event.is_action("ui_cancel")):
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not has_pending_audience() or not can_talk():
		return
	get_viewport().set_input_as_handled()
	start_audience()


func has_pending_audience() -> bool:
	return not GameState.has_completed_queen_audience(_offering_location())


func start_audience() -> void:
	if _audience_active or not has_pending_audience() or not is_instance_valid(hero) or hero.hp <= 0:
		return
	_audience_active = true
	_restore_movement = hero.is_physics_processing()
	_restore_keyboard = hero.is_processing_unhandled_key_input()
	hero.set_physics_process(false)
	hero.set_process_unhandled_key_input(false)
	hero.velocity = Vector2.ZERO
	hero.hero_walk_amount = 0.0
	hero.weapon_holder.cancel_attack()
	hero.queue_redraw()
	prompt.hide()
	dialogue.hide()
	audience_text.text = GREETING
	audience.show()

	var introduction := create_tween()
	introduction.tween_interval(3.2)
	introduction.tween_callback(func(): audience_text.text = PROMISE)
	introduction.tween_interval(3.7)
	await introduction.finished
	audience_text.text = "Сделаешь подношение за %d монет?" % offering_cost
	_awaiting_choice = true
	choices.show()
	accept_button.grab_focus()


func _answer(accepted: bool) -> void:
	if not _awaiting_choice:
		return
	_awaiting_choice = false
	choices.hide()
	var location_id := _offering_location()
	if not accepted:
		audience_text.text = "Как пожелаешь, рыцарь. Ступай с миром."
	elif GameState.try_make_queen_offering(location_id, offering_cost):
		audience_text.text = _reward_for_roll(randf())
	else:
		audience_text.text = "У тебя не хватает монет. Ступай с миром, рыцарь."

	var farewell := create_tween()
	farewell.tween_interval(1.8)
	await farewell.finished
	GameState.complete_queen_audience(location_id)
	audience.hide()
	_audience_active = false
	if is_instance_valid(hero):
		hero.set_physics_process(_restore_movement)
		hero.set_process_unhandled_key_input(_restore_keyboard)
	audience_finished.emit()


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
				if weapon != null and not weapon.story_only and weapon.id != GameState.equipped_weapon_id:
					weapons.append(weapon)
		if not weapons.is_empty():
			var gift: WeaponData = weapons.pick_random()
			var origin := to_global(Vector2(0, 15))
			var container := self if keep_gift_in_room else null
			if WeaponPickup.spawn_drop(self, WEAPON_PICKUP, gift, origin, Vector2.DOWN, container) != null:
				return "Прими мой дар: %s." % gift.display_name
	elif roll < WEAPON_CHANCE + POTION_CHANCE:
		var gift: PotionData = GameState.POTIONS.pick_random()
		GameState.add_potion(gift)
		return "Прими мой дар: %s." % gift.display_name
	return "Принято. Благодарю тебя, рыцарь."
