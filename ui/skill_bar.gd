class_name SkillBar
extends Control

const Hero := preload("res://entities/hero/hero.gd")
const Skills := preload("res://entities/hero/hero_skills.gd")
const FONT := preload("res://ui/readable_font.tres")
const ICON_SIZE := Vector2(19, 18)
const CELL_WIDTH := 26.0

var hero: Hero
var _cooldown_left: Array[float] = [0.0, 0.0, 0.0]
var _key_labels: Array[String] = []


func _ready() -> void:
	_refresh_key_labels()
	KeyBindings.bindings_changed.connect(_refresh_key_labels)


func _refresh_key_labels() -> void:
	_key_labels.clear()
	for index in Skills.ACTIONS.size():
		_key_labels.append(Skills.key_label(index))
	queue_redraw()


func _process(_delta: float) -> void:
	if not is_instance_valid(hero):
		return
	for index in _cooldown_left.size():
		var cooldown := hero.get_skill_cooldown(index)
		if cooldown != _cooldown_left[index]:
			_cooldown_left[index] = cooldown
			queue_redraw()


func _draw() -> void:
	for index in Skills.ICONS.size():
		var cell := Vector2(index * CELL_WIDTH, 0.0)
		var bounds := Rect2(cell + Vector2((CELL_WIDTH - ICON_SIZE.x) * 0.5, 0.0), ICON_SIZE)
		var unlocked := GameState.has_skill(index)
		draw_texture_rect(Skills.ICONS[index], bounds, false, Color.WHITE if unlocked else Color(0.52, 0.48, 0.6, 0.58))
		if not unlocked:
			_draw_label(cell + Vector2(0, 25), "Закр.", 6, Color("#9e91aa"))
			continue
		if _cooldown_left[index] > 0.0:
			var cover := bounds.grow(-1.0)
			cover.size.y *= _cooldown_left[index] / Skills.COOLDOWNS[index]
			draw_rect(cover, Color("#14101dc9"))
			_draw_label(cell + Vector2(0, 12), str(ceili(_cooldown_left[index])), 8, Color.WHITE)
		_draw_label(cell + Vector2(0, 25), _key_labels[index], 7, Color("#ffe3a8"))


func _draw_label(origin: Vector2, label: String, font_size: int, color: Color) -> void:
	draw_string_outline(FONT, origin, label, HORIZONTAL_ALIGNMENT_CENTER, CELL_WIDTH, font_size, 2, Color("#17111d"))
	draw_string(FONT, origin, label, HORIZONTAL_ALIGNMENT_CENTER, CELL_WIDTH, font_size, color)
