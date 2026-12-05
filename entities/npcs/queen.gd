class_name Queen
extends "res://entities/npcs/guide.gd"

signal audience_finished

enum AudienceStep { CLOSED, STORY, CHOICE, REPLY, FAREWELL, KNIGHT }

const WEAPON_PICKUP := preload("res://weapons/weapon_pickup.tscn")
const POTION_CHANCE := 0.08
const WEAPON_CHANCE := 0.02
const STORY: Array[String] = [
	"Здравствуй, путник! Ты тоже пришёл отдать долг Тавернищику?",
	"Будь осторожен. Нельзя верить каждому в подземелье.",
	"Со мной всегда мой верный рыцарь. Он чувствует опасность издалека.",
	"Ты тоже хочешь выбраться отсюда? Я буду тебе очень благодарна, если ты расчистишь проход.",
	"Ты можешь также помочь королевству. Я немного балуюсь зельевареньем. За небольшое пожертвование королевству я могу попробовать приготовить его тебе.",
]
const FAREWELL := 'Удачи! 0"W"0'
const KNIGHT_LINE := "Бойся опасностей на пути…"

@export_range(0, 100) var offering_cost := 5
## Можно задать отдельный ключ для разных комнат, созданных из одной сцены.
@export var offering_location_id: StringName
@export var keep_gift_in_room := false

@onready var audience: CanvasLayer = $Audience
@onready var marker: Sprite2D = $AudienceMarker
@onready var speaker: Label = $Audience/Overlay/Panel/Margin/Content/Speaker
@onready var audience_text: Label = $Audience/Overlay/Panel/Margin/Content/Text
@onready var choices: HBoxContainer = $Audience/Overlay/Panel/Margin/Content/Choices
@onready var advance_hint: Label = $Audience/Overlay/Panel/Margin/Content/AdvanceHint
@onready var accept_button: Button = choices.get_node("Yes")
@onready var decline_button: Button = choices.get_node("No")

var _step := AudienceStep.CLOSED
var _story_index := 0
var _first_conversation := false
var _restore_movement := false
var _restore_keyboard := false


func _ready() -> void:
	accept_button.pressed.connect(_answer.bind(true))
	decline_button.pressed.connect(_answer.bind(false))
	marker.visible = has_pending_audience()
	if not marker.visible:
		KeyBindings.set_hint_text(prompt, "[E] Сделать подношение")


func _process(delta: float) -> void:
	if _step != AudienceStep.CLOSED:
		prompt.hide()
		return
	super._process(delta)


func _input(event: InputEvent) -> void:
	if _step == AudienceStep.CLOSED:
		return
	var interact := event.is_action("interact")
	var cancel := event.is_action("ui_cancel")
	var accept := event.is_action("ui_accept")
	if not (interact or cancel or accept):
		return
	if _step == AudienceStep.CHOICE and accept and not event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if _step != AudienceStep.CHOICE and not cancel and event.is_pressed() and not event.is_echo():
		_advance_dialogue()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo() or not can_talk():
		return
	if not hero.is_physics_processing() or not hero.is_processing_unhandled_key_input():
		return
	get_viewport().set_input_as_handled()
	start_audience()


func has_pending_audience() -> bool:
	return not GameState.has_completed_queen_audience(_offering_location())


func start_audience() -> void:
	if _step != AudienceStep.CLOSED or not is_instance_valid(hero) or hero.hp <= 0:
		return
	_first_conversation = has_pending_audience()
	_story_index = 0
	speaker.text = "Принцесса"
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
	audience.show()
	if _first_conversation:
		_step = AudienceStep.STORY
		audience_text.text = STORY[_story_index]
	else:
		_show_choice()


func _show_choice() -> void:
	_step = AudienceStep.CHOICE
	audience_text.text = "Сделаешь подношение за %d монет?" % offering_cost
	choices.show()
	advance_hint.hide()
	accept_button.grab_focus()


func _advance_dialogue() -> void:
	match _step:
		AudienceStep.STORY:
			_story_index += 1
			if _story_index < STORY.size():
				audience_text.text = STORY[_story_index]
			else:
				_show_choice()
		AudienceStep.REPLY:
			if _first_conversation:
				_step = AudienceStep.FAREWELL
				audience_text.text = FAREWELL
			else:
				_finish_audience()
		AudienceStep.FAREWELL:
			_step = AudienceStep.KNIGHT
			speaker.text = "Рыцарь"
			audience_text.text = KNIGHT_LINE
		AudienceStep.KNIGHT:
			_finish_audience()


func _answer(accepted: bool) -> void:
	if _step != AudienceStep.CHOICE:
		return
	_step = AudienceStep.REPLY
	choices.hide()
	advance_hint.show()
	if not accepted:
		audience_text.text = "Как пожелаешь, рыцарь."
	elif GameState.try_make_queen_offering(_offering_location(), offering_cost):
		audience_text.text = _reward_for_roll(randf())
	else:
		audience_text.text = "У тебя не хватает монет."


func _finish_audience() -> void:
	audience.hide()
	_step = AudienceStep.CLOSED
	if is_instance_valid(hero):
		hero.set_physics_process(_restore_movement)
		hero.set_process_unhandled_key_input(_restore_keyboard)
	if _first_conversation:
		GameState.complete_queen_audience(_offering_location())
		marker.hide()
		KeyBindings.set_hint_text(prompt, "[E] Сделать подношение")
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
