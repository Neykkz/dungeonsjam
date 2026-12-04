class_name WeaponData
extends Resource

## Автономное описание оружия. Все параметры задаются в .tres.

@export var id: StringName = &""
@export var display_name: String = ""
@export var is_legendary: bool = false
@export_multiline var description: String = ""
@export var damage: float = 50.0
@export var cooldown: float = 0.5
## Текстура для руки и для универсального WeaponPickup.
@export var texture: Texture2D
@export var texture_scale: Vector2 = Vector2.ONE
@export var hand_offset: Vector2 = Vector2.ZERO
## Сцена оружия в руках. Именно её инстанцирует WeaponHolder.
@export var weapon_scene: PackedScene
## Сцена снаряда/эффекта, которую создаёт оружие при attack().
@export var projectile_scene: PackedScene
## Скрывать оружие в руках, пока снаряд активно летит (пицца).
@export var hide_hand_while_active: bool = false
