class_name Merchant
extends Area2D

const GREETING := "Закупись оружием, восстанови силы."
const BOSS_GREETING := "Выбирай снаряжение перед боссом!"

@export var before_boss := false

@onready var dialogue: CanvasLayer = $Dialogue
@onready var prompt: Label = $Prompt
@onready var dialogue_panel: PanelContainer = $Dialogue/Overlay/Panel
@onready var speech: Label = $Dialogue/Overlay/Panel/Margin/Content/Text
@onready var sprite: Sprite2D = $Sprite2D
@onready var speech_timer: Timer = $SpeechTimer
@onready var arm: Node2D = $Arm
@onready var fist: Sprite2D = $Arm/Fist
@onready var palm: Sprite2D = $Arm/Palm
@onready var impact_text: Label = $ImpactText

var _nearby_hero: Node2D
var _swinging := false
var _idle: Tween


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	EventBus.shop_purchase_denied.connect(_on_purchase_denied)
	speech_timer.timeout.connect(_restore_greeting)
	visibility_changed.connect(_on_visibility_changed)
	$Dialogue/Overlay/Panel/Margin/Content/Speaker.text = "Торговец"
	_restore_greeting()

	_start_idle()


func _start_idle() -> void:
	_idle = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle.tween_property(sprite, "position:y", -11.0, 0.8)
	_idle.tween_property(sprite, "position:y", -10.0, 0.8)


func warn_customer(message := "Монет не хватает даже на самый дешёвый товар.") -> void:
	_swinging = true
	speech_timer.stop()
	speech.text = message
	dialogue.show()
	_update_prompt()


func hide_warning() -> void:
	var fade := create_tween()
	fade.tween_property(dialogue_panel, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE)
	await fade.finished
	dialogue.hide()
	dialogue_panel.modulate.a = 1.0


func swing_at_customer(impact_message := "ФУ НИЩЕТА", show_during_windup := false) -> void:
	_idle.kill()
	arm.position = Vector2(3, -7)
	arm.rotation_degrees = 8.0
	fist.position.x = 8.0
	palm.position.x = -2.0
	fist.modulate.a = 0.0
	palm.modulate.a = 0.0
	arm.show()
	if show_during_windup and not impact_message.is_empty():
		_show_impact_text(impact_message)
		var text_pop := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		text_pop.tween_property(impact_text, "scale", Vector2.ONE * 0.5, 0.15)

	var windup := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	windup.tween_property(arm, "position", Vector2(12, -15), 0.76)
	windup.tween_property(arm, "rotation_degrees", -34.0, 0.76)
	windup.tween_property(fist, "modulate:a", 1.0, 0.32)
	windup.tween_property(sprite, "rotation_degrees", 7.0, 0.76)
	await windup.finished

	GameAudio.play_cue(&"swing")
	var strike := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	strike.tween_property(arm, "position", Vector2(-15, -5), 0.26)
	strike.tween_property(arm, "rotation_degrees", 6.0, 0.26)
	strike.tween_property(fist, "position:x", -5.0, 0.26)
	strike.tween_property(fist, "modulate:a", 0.0, 0.22)
	strike.tween_property(palm, "position:x", -13.0, 0.26)
	strike.tween_property(palm, "modulate:a", 1.0, 0.22)
	strike.tween_property(sprite, "rotation_degrees", -9.0, 0.26)
	await strike.finished

	GameAudio.play_cue(&"hero_hurt")
	var recover := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if not show_during_windup and not impact_message.is_empty():
		_show_impact_text(impact_message)
		recover.tween_property(impact_text, "scale", Vector2.ONE * 0.5, 0.15)
		recover.tween_property(impact_text, "position:y", -55.0, 1.09)
		recover.tween_property(impact_text, "modulate:a", 0.0, 0.24).set_delay(0.85)
	recover.tween_property(arm, "rotation_degrees", 24.0, 0.33)
	recover.tween_property(palm, "modulate:a", 0.0, 0.22).set_delay(0.10)
	recover.tween_property(sprite, "rotation_degrees", 0.0, 0.35)
	recover.finished.connect(_finish_swing)


func _show_impact_text(message: String) -> void:
	impact_text.position = Vector2(-128, -47)
	impact_text.modulate.a = 1.0
	impact_text.scale = Vector2.ONE * 0.42
	impact_text.text = message
	impact_text.show()


func _finish_swing() -> void:
	arm.hide()
	impact_text.hide()
	_swinging = false
	_start_idle()
	_restore_greeting()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_nearby_hero = body
		_update_prompt()


func _on_body_exited(body: Node2D) -> void:
	if body == _nearby_hero:
		_nearby_hero = null
		if speech_timer.is_stopped() and not _swinging:
			dialogue.hide()
		_update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and _can_talk():
		dialogue.visible = not dialogue.visible
		_update_prompt()
		get_viewport().set_input_as_handled()


func _can_talk() -> bool:
	return is_visible_in_tree() and not _swinging and speech_timer.is_stopped() \
		and is_instance_valid(_nearby_hero) and _nearby_hero.get("hp") > 0


func _update_prompt() -> void:
	prompt.visible = _can_talk() and not dialogue.visible


func _on_purchase_denied() -> void:
	if _swinging or not is_visible_in_tree():
		return
	speech.text = "Не хватает монет!"
	dialogue.show()
	speech_timer.start()
	_update_prompt()


func _restore_greeting() -> void:
	speech.text = BOSS_GREETING if before_boss else GREETING
	dialogue.hide()
	_update_prompt()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		speech_timer.stop()
		dialogue.hide()
		_update_prompt()
	elif not _swinging:
		_restore_greeting()
