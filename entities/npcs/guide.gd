extends Node2D

const Hero := preload("res://entities/hero/hero.gd")
const TALK_DISTANCE := 25.0
const IDLE_PERIOD := 4.0

@export var hero: Hero
@export var idle_sway := 4.0

@onready var prompt: Label = $Prompt
@onready var dialogue: PanelContainer = $Dialogue
@onready var home_x := position.x

var idle_phase := 0.0


func can_talk() -> bool:
	if not is_instance_valid(hero):
		hero = get_tree().get_first_node_in_group("player") as Hero
	return is_instance_valid(hero) and hero.hp > 0 and to_local(hero.global_position).length_squared() <= TALK_DISTANCE * TALK_DISTANCE


func _process(delta: float) -> void:
	idle_phase = fposmod(idle_phase + delta * TAU / IDLE_PERIOD, TAU)
	position.x = home_x + sin(idle_phase) * idle_sway
	var nearby := can_talk()
	if not nearby:
		dialogue.hide()
	prompt.visible = nearby and not dialogue.visible


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed(&"interact") and can_talk():
		dialogue.visible = not dialogue.visible
		prompt.visible = not dialogue.visible
		get_viewport().set_input_as_handled()
