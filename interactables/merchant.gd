class_name Merchant
extends Area2D

const GREETING := "Выбирай снаряжение перед боссом!"

@onready var dialogue: PanelContainer = $Dialogue
@onready var speech: Label = $Dialogue/Speech
@onready var sprite: Sprite2D = $Sprite2D
@onready var speech_timer: Timer = $SpeechTimer

var _player_near := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	EventBus.shop_purchase_denied.connect(_on_purchase_denied)
	speech_timer.timeout.connect(_restore_greeting)
	_restore_greeting()

	var idle := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle.tween_property(sprite, "position:y", sprite.position.y - 1.0, 0.8)
	idle.tween_property(sprite, "position:y", sprite.position.y, 0.8)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = true
		dialogue.show()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = false
		if speech_timer.is_stopped():
			dialogue.hide()


func _on_purchase_denied(shortfall: int) -> void:
	speech.text = "Не хватает одной монеты!" if shortfall == 1 else "Не хватает монет!"
	dialogue.show()
	speech_timer.start()


func _restore_greeting() -> void:
	speech.text = GREETING
	dialogue.visible = _player_near
