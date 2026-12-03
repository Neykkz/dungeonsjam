class_name WeaponPickup
extends Node2D

## Универсальная обёртка над любым WeaponData: сама берёт текстуру из ресурса,
## притягивается к игроку через MagnetPickupComponent и экипирует оружие.

signal collected(weapon: WeaponData)

@export var weapon_data: WeaponData

@onready var sprite: Sprite2D = $Sprite2D
@onready var magnet: MagnetPickupComponent = $MagnetPickupComponent


func _ready() -> void:
	add_to_group("loot")
	magnet.picked_up.connect(_on_picked_up)
	_refresh_visual()


func setup(data: WeaponData) -> void:
	weapon_data = data
	_refresh_visual()


func start_drop(direction: Vector2 = Vector2.ZERO) -> void:
	magnet.start_drop(direction)


func _refresh_visual() -> void:
	if sprite == null:
		return
	if weapon_data == null:
		sprite.texture = null
		return
	sprite.texture = weapon_data.texture
	sprite.scale = weapon_data.texture_scale


func _on_picked_up(_collector: Node2D) -> void:
	if weapon_data == null:
		queue_free()
		return
	GameState.unlock_weapon(weapon_data.id)
	GameState.equip_weapon(weapon_data.id)
	collected.emit(weapon_data)
	queue_free()
