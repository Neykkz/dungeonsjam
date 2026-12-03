class_name Chest
extends Area2D

signal mimic_spawned(mimic: Node)

## Тонкий контейнер: открывается, запускает DiceRoller и спавнит один
## WeaponPickup из пула выпавшей редкости. Никакого другого лута нет.

const WEAPON_PICKUP_SCENE := preload("res://weapons/weapon_pickup.tscn")
const MIMIC_SCENE := preload("res://enemies/mimic.tscn")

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


func _ready() -> void:
	chest_sprite.play("closed")
	dice_roller.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if player_in_range and not is_opened and event.is_action_pressed("interact"):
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

	var weapon_data := _pick_weapon(roll_result)
	if weapon_data != null:
		_spawn_weapon(weapon_data)


func _pick_weapon(roll: int) -> WeaponData:
	var selected := common_weapons
	if roll >= 20:
		selected = legendary_weapons
	elif roll >= 15:
		selected = epic_weapons
	elif roll >= 8:
		selected = rare_weapons

	if not selected.is_empty():
		return selected.pick_random()
	for fallback in [legendary_weapons, epic_weapons, rare_weapons, common_weapons]:
		if not fallback.is_empty():
			return fallback.pick_random()
	return null


func _spawn_weapon(weapon_data: WeaponData) -> void:
	var pickup := SpawnUtils.spawn(
		self,
		WEAPON_PICKUP_SCENE,
		spawn_point.global_position
	) as WeaponPickup
	if pickup == null:
		return
	pickup.setup(weapon_data)
	var drop_direction := Vector2(randf_range(-1.0, 1.0), randf_range(0.2, 1.0)).normalized()
	pickup.start_drop(drop_direction)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		prompt.visible = not is_opened


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		prompt.hide()
