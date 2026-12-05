class_name SkillBar
extends Control

const Hero := preload("res://entities/hero/hero.gd")
const FONT := preload("res://ui/readable_font.tres")
const ICONS: Array[Texture2D] = [
	preload("res://assets/ui/skills/arrows.png"),
	preload("res://assets/ui/skills/shield.png"),
	preload("res://assets/ui/skills/rage.png"),
]
const ACTIONS: Array[StringName] = [&"skill_first", &"skill_second"]
const COOLDOWNS: Array[float] = [5.0, 8.0]
const ICON_SIZE := Vector2(19, 18)
const CELL_WIDTH := 26.0

var hero: Hero
var _cooldown_left: Array[float] = [0.0, 0.0]
var _key_labels: Array[String] = []


func _ready() -> void:
	for action in ACTIONS:
		var keys := InputMap.action_get_events(action)
		var key := keys[0] as InputEventKey if not keys.is_empty() else null
		var code := KEY_NONE if key == null else key.physical_keycode
		_key_labels.append(OS.get_keycode_string(code) if code != KEY_NONE else "—")
	set_process(false)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_instance_valid(hero) or hero.hp <= 0 or not hero.is_processing_unhandled_key_input():
		return
	for index in ACTIONS.size():
		if event.is_action_pressed(ACTIONS[index]):
			if _cooldown_left[index] <= 0.0:
				_cooldown_left[index] = COOLDOWNS[index]
				set_process(true)
				queue_redraw()
			get_viewport().set_input_as_handled()
			return


func _process(delta: float) -> void:
	for index in _cooldown_left.size():
		_cooldown_left[index] = maxf(0.0, _cooldown_left[index] - delta)
	set_process(_cooldown_left[0] > 0.0 or _cooldown_left[1] > 0.0)
	queue_redraw()


func _draw() -> void:
	for index in ICONS.size():
		var cell := Vector2(index * CELL_WIDTH, 0.0)
		var bounds := Rect2(cell + Vector2((CELL_WIDTH - ICON_SIZE.x) * 0.5, 0.0), ICON_SIZE)
		draw_texture_rect(ICONS[index], bounds, false)
		if index < ACTIONS.size():
			if _cooldown_left[index] > 0.0:
				var cover := bounds.grow(-1.0)
				cover.size.y *= _cooldown_left[index] / COOLDOWNS[index]
				draw_rect(cover, Color("#14101dc9"))
				_draw_label(cell + Vector2(0, 12), str(ceili(_cooldown_left[index])), 8, Color.WHITE)
			_draw_label(cell + Vector2(0, 25), _key_labels[index], 7, Color("#ffe3a8"))
		else:
			_draw_label(cell + Vector2(0, 25), "Пассив", 6, Color("#ccbce9"))


func _draw_label(origin: Vector2, label: String, font_size: int, color: Color) -> void:
	draw_string_outline(FONT, origin, label, HORIZONTAL_ALIGNMENT_CENTER, CELL_WIDTH, font_size, 2, Color("#17111d"))
	draw_string(FONT, origin, label, HORIZONTAL_ALIGNMENT_CENTER, CELL_WIDTH, font_size, color)
