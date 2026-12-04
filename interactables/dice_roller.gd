class_name DiceRoller
extends Node2D

## Самостоятельный бросок кубика. Не знает о сундуках:
## принимает диапазон, проигрывает анимацию и отдаёт результат сигналом.

signal roll_finished(result: int)

@export var min_result: int = 1
@export var max_result: int = 20
@export var tick_count: int = 16
@export var tick_delay_start: float = 0.045
@export var tick_delay_end: float = 0.19
@export var result_pause: float = 0.7

@onready var dice_sprite: Sprite2D = $DiceSprite
@onready var roll_label: Label = $DiceSprite/RollLabel

var _rolling: bool = false
var _rest_position: Vector2 = Vector2.ZERO
var _rest_scale: Vector2 = Vector2.ONE


func _ready() -> void:
	roll_label.add_theme_font_override(&"font", ThemeDB.get_default_theme().get_font(&"font", &"Label"))
	_rest_position = position
	_rest_scale = scale
	visible = false


func roll(custom_min: int = -1, custom_max: int = -1) -> int:
	if _rolling:
		return 0
	var low := custom_min if custom_min >= 0 else min_result
	var high := custom_max if custom_max >= 0 else max_result
	if low > high:
		var swap := low
		low = high
		high = swap
	low = maxi(low, 0)
	high = maxi(high, low)

	_rolling = true
	visible = true
	_reset_visuals()

	# 1. Появление с отскоком и squash & stretch.
	scale = Vector2.ZERO
	position = _rest_position + Vector2(0, -2)
	var pop_tween := create_tween()
	pop_tween.tween_property(self, "scale", _rest_scale * 1.12, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_tween.tween_property(self, "scale", Vector2(_rest_scale.x * 0.94, _rest_scale.y * 1.06), 0.06)
	pop_tween.tween_property(self, "scale", _rest_scale, 0.08)
	var arc_tween := create_tween()
	arc_tween.tween_property(self, "position:y", _rest_position.y - 28.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	arc_tween.tween_property(self, "position:y", _rest_position.y - 22.0, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await pop_tween.finished

	# 2. Покачивание вместо линейного вращения: пиксели не мылятся.
	var sway_tween := create_tween().set_loops(4)
	sway_tween.tween_property(dice_sprite, "rotation", 0.16, 0.09).set_trans(Tween.TRANS_SINE)
	sway_tween.tween_property(dice_sprite, "rotation", -0.14, 0.11).set_trans(Tween.TRANS_SINE)
	sway_tween.tween_property(dice_sprite, "rotation", 0.0, 0.08).set_trans(Tween.TRANS_SINE)

	# 3. Перебор чисел с замедлением.
	for i in range(tick_count):
		var tick := randi_range(low, high)
		roll_label.text = str(tick)
		GameAudio.play_cue(&"dice_tick", -8.0)
		_tick_shake()
		var progress := float(i) / float(maxi(tick_count, 1))
		var delay := lerpf(tick_delay_start, tick_delay_end, pow(progress, 1.6))
		await get_tree().create_timer(delay).timeout

	sway_tween.kill()
	dice_sprite.rotation = 0.0
	dice_sprite.position = Vector2.ZERO
	dice_sprite.scale = Vector2.ONE
	position = _rest_position + Vector2(0, -16)

	# 4. Финальное число и акцент 1.4x -> 1.0x.
	var final_roll := randi_range(low, high)
	roll_label.text = str(final_roll)
	GameAudio.play_cue(&"dice_result")
	roll_label.modulate = _get_result_color(final_roll, low, high)

	var punch_tween := create_tween()
	punch_tween.tween_property(self, "scale", _rest_scale * 1.4, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	punch_tween.tween_property(self, "scale", Vector2(_rest_scale.x * 1.16, _rest_scale.y * 0.9), 0.07)
	punch_tween.tween_property(self, "scale", _rest_scale, 0.12).set_trans(Tween.TRANS_SINE)
	await punch_tween.finished

	# 5. Критический провал: короткая тряска.
	if final_roll == low:
		var shake := create_tween()
		for offset in [2.0, -2.0, 2.0, -1.0, 0.0]:
			shake.tween_property(self, "position:x", _rest_position.x + offset, 0.05)
		await shake.finished

	await get_tree().create_timer(result_pause).timeout

	# 6. Плавное исчезновение перед вылетом награды.
	var hide_tween := create_tween().set_parallel(true)
	hide_tween.tween_property(self, "scale", Vector2(0.2, 0.2), 0.22).set_trans(Tween.TRANS_SINE)
	hide_tween.tween_property(self, "modulate:a", 0.0, 0.22)
	await hide_tween.finished

	visible = false
	_reset_visuals()
	_rolling = false
	roll_finished.emit(final_roll)
	return final_roll


func is_rolling() -> bool:
	return _rolling


func _reset_visuals() -> void:
	position = _rest_position
	scale = _rest_scale
	modulate = Color.WHITE
	dice_sprite.position = Vector2.ZERO
	dice_sprite.scale = Vector2.ONE
	dice_sprite.rotation = 0.0
	roll_label.modulate = Color.WHITE


func _tick_shake() -> void:
	dice_sprite.position = Vector2(randi_range(-1, 1), randi_range(-1, 0))
	dice_sprite.scale = Vector2(1.1, 0.9)
	var shake_tween := create_tween().set_parallel(true)
	shake_tween.tween_property(dice_sprite, "position", Vector2.ZERO, 0.06)
	shake_tween.tween_property(dice_sprite, "scale", Vector2.ONE, 0.06)


func _get_result_color(result: int, low: int, high: int) -> Color:
	if result == high:
		return Color("#ffaa00")
	if result == low:
		return Color("#ff3333")
	var ratio := float(result - low) / float(maxi(high - low, 1))
	if ratio >= 0.7:
		return Color("#b347ff")
	if ratio >= 0.4:
		return Color("#3399ff")
	return Color.WHITE
