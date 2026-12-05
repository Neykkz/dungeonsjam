class_name Chest
extends Area2D

signal mimic_spawned(mimic: Node)
signal loot_revealed

## Тонкий контейнер: открывается, запускает DiceRoller и спавнит один
## WeaponPickup из пула выпавшей редкости. Никакого другого лута нет.

const WEAPON_PICKUP_SCENE := preload("res://weapons/weapon_pickup.tscn")
const MIMIC_SCENE := preload("res://entities/mimic/mimic.tscn")

@export var keep_loot_in_room := false

@export_group("Weapon Rarity Pools")
## Бросок 2–7. На 1 появляется мимик.
@export var common_weapons: Array[WeaponData] = []
## Бросок 8–14.
@export var rare_weapons: Array[WeaponData] = []
## Бросок 15–19.
@export var epic_weapons: Array[WeaponData] = []
## Бросок 20.
@export var legendary_weapons: Array[WeaponData] = []

@onready var chest_sprite: AnimatedSprite2D = $ChestSprite
@onready var dice_roller: DiceRoller = $DiceRoller
@onready var spawn_point: Marker2D = $LootSpawnPoint
@onready var prompt: Label = $Prompt

var player_in_range: bool = false
var is_opened: bool = false
var reward_pending := false
var animate_spawn := false


func _ready() -> void:
	chest_sprite.play("closed")
	if animate_spawn:
		var full_scale := chest_sprite.scale
		chest_sprite.scale = Vector2.ZERO
		var pop := chest_sprite.create_tween()
		pop.tween_property(chest_sprite, "scale", full_scale, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	dice_roller.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and player_in_range and not is_opened and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		open_chest()


func open_chest() -> void:
	if is_opened:
		return
	is_opened = true
	reward_pending = true
	prompt.hide()
	chest_sprite.play("open")

	var roll_result: int = await dice_roller.roll()
	if not is_inside_tree():
		return
	reward_pending = false
	if roll_result == 1:
		var mimic := SpawnUtils.spawn(self, MIMIC_SCENE, global_position)
		if mimic != null:
			mimic_spawned.emit(mimic)
			queue_free()
		return

	if roll_result == 20:
		_flash_gold()
	var weapon_data := _pick_weapon(roll_result)
	if weapon_data != null and _spawn_weapon(weapon_data) != null:
		GameState.record_chest_drop(weapon_data.id)
		loot_revealed.emit()


func _flash_gold() -> void:
	chest_sprite.self_modulate = Color(2.0, 1.65, 0.45, 1)
	var flash := chest_sprite.create_tween()
	flash.tween_property(chest_sprite, "self_modulate", Color.WHITE, 0.55)


func _pick_weapon(roll: int) -> WeaponData:
	var selected := common_weapons
	if roll >= 20:
		selected = legendary_weapons
	elif roll >= 15:
		selected = epic_weapons
	elif roll >= 8:
		selected = rare_weapons

	var available := selected.filter(_can_drop_weapon)
	var pools: Array[Array] = [legendary_weapons, epic_weapons, rare_weapons, common_weapons]
	if available.is_empty():
		for fallback in pools:
			available = fallback.filter(_can_drop_weapon)
			if not available.is_empty():
				break
	if available.is_empty():
		return null
	var rolled := available.pick_random() as WeaponData
	if randf() < GameState.get_chest_drop_retention(rolled.id):
		return rolled
	var alternatives: Dictionary[StringName, WeaponData] = {}
	for pool in pools:
		for weapon: WeaponData in pool:
			if _can_drop_weapon(weapon) and weapon.id != rolled.id:
				alternatives[weapon.id] = weapon
	return rolled if alternatives.is_empty() else alternatives.values().pick_random()


func _can_drop_weapon(weapon: WeaponData) -> bool:
	return weapon != null and not weapon.story_only


func _spawn_weapon(weapon_data: WeaponData) -> WeaponPickup:
	var hero := get_tree().get_first_node_in_group("dungeon_hero") as Node2D
	var horizontal := -1.0 if hero != null and hero.global_position.x >= global_position.x else 1.0
	var drop_direction := Vector2(horizontal, 0.65).normalized()
	var container := get_parent() if keep_loot_in_room else null
	return WeaponPickup.spawn_drop(self, WEAPON_PICKUP_SCENE, weapon_data, spawn_point.global_position, drop_direction, container)



func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		prompt.visible = not is_opened


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		prompt.hide()
