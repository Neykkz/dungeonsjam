class_name Coin
extends Node2D

## Автономная монета: сама подпрыгивает при появлении, затем притягивается
## к игроку через MagnetPickupComponent и увеличивает глобальный счётчик.

@onready var sprite: Sprite2D = $Sprite2D
@onready var magnet: MagnetPickupComponent = $MagnetPickupComponent

var _collected: bool = false


func _ready() -> void:
	add_to_group("loot")
	magnet.picked_up.connect(_on_picked_up)


func start_drop(direction: Vector2 = Vector2.ZERO) -> void:
	if _collected:
		return
	magnet.start_drop(direction)
	var hop_tween := sprite.create_tween().set_trans(Tween.TRANS_QUAD)
	hop_tween.tween_property(sprite, "position:y", -6.0, 0.12).set_ease(Tween.EASE_OUT)
	hop_tween.tween_property(sprite, "position:y", 0.0, 0.16).set_ease(Tween.EASE_IN)


func _on_picked_up(_collector: Node2D) -> void:
	if _collected:
		return
	_collected = true
	GameState.add_coins(1)
	queue_free()
