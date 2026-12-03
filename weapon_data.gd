class_name WeaponData
extends Resource

## Автономное описание оружия. Все параметры задаются в .tres.

@export var id: StringName = &""
@export var display_name: String = ""
@export var damage: float = 50.0
@export var cooldown: float = 0.5
## Сцена атаки: снаряд, волна или визуальный удар.
@export var attack_scene: PackedScene
@export var hand_texture: Texture2D
@export var hand_scale: Vector2 = Vector2.ONE
@export var hand_offset: Vector2 = Vector2.ZERO
## Скрывать оружие в руках, пока сцена атаки активна (пицца).
@export var hide_hand_while_active: bool = false
