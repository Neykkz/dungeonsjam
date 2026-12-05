extends Node2D

const Hero := preload("res://entities/hero/hero.gd")
const TALK_DISTANCE := 25.0
const IDLE_PERIOD := 4.0

@export var hero: Hero
@export var idle_sway := 4.0
@export var portrait: Texture2D
@export var dialogue_lines: PackedStringArray

@onready var prompt: Label = $Prompt
@onready var dialogue: PanelContainer = $Dialogue
@onready var dialogue_text: Label = $Dialogue/Text
@onready var home_x := position.x

var idle_phase := 0.0
var _line := 0


func _ready() -> void:
	if portrait != null:
		var sprite: Sprite2D = $Sprite
		sprite.texture = portrait
		sprite.region_enabled = false
		sprite.scale = Vector2(0.14, 0.14)
		sprite.position.y = -portrait.get_height() * sprite.scale.y * 0.5


func can_talk() -> bool:
	if not is_visible_in_tree():
		return false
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
	if not event.is_action_pressed(&"interact") or not can_talk() or not hero.is_physics_processing():
		return
	if not dialogue.visible:
		_line = 0
		_show_guide_line()
	elif _line + 1 < dialogue_lines.size():
		_line += 1
		_show_guide_line()
	else:
		dialogue.hide()
	prompt.visible = not dialogue.visible
	get_viewport().set_input_as_handled()


func _show_guide_line() -> void:
	if not dialogue_lines.is_empty():
		dialogue_text.text = dialogue_lines[_line]
	dialogue.show()
