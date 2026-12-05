extends Area2D

const Hero := preload("res://entities/hero/hero.gd")

@export var empty_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite
@onready var prompt: Label = $Prompt

var _hero: Hero
var _used := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if _used or not is_visible_in_tree() or not is_instance_valid(_hero) or not event.is_action_pressed(&"interact"):
		return
	get_viewport().set_input_as_handled()
	if _hero.heal(Hero.PLAYER_MAX_HP):
		_used = true
		sprite.texture = empty_texture
		GameAudio.play_cue(&"pickup")
	_update_prompt()


func _on_body_entered(body: Node2D) -> void:
	if body is Hero and body != _hero:
		_hero = body
		_hero.health_changed.connect(_on_hero_health_changed)
		_update_prompt()


func _on_body_exited(body: Node2D) -> void:
	if body == _hero:
		_hero.health_changed.disconnect(_on_hero_health_changed)
		_hero = null
		prompt.hide()


func _on_hero_health_changed(_hp: int) -> void:
	_update_prompt()


func _update_prompt() -> void:
	prompt.visible = is_instance_valid(_hero) and _hero.hp > 0
	if _used:
		prompt.text = "Фонтан иссяк"
	elif is_instance_valid(_hero) and _hero.hp >= Hero.PLAYER_MAX_HP:
		prompt.text = "Здоровье полное"
	else:
		prompt.text = KeyBindings.format_hint("[E] Восстановить здоровье")
