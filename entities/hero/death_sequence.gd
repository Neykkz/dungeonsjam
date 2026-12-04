extends CanvasLayer

signal finished

const DURATION := 4.0
const SOUL_OPACITY := 0.45
const KnightPose := preload("res://entities/hero/shop_getup_pose.gd")
const SkeletalHand := preload("res://entities/hero/skeletal_hand.gd")
const SOUL_PEAK := Vector2(1, -24)
const GROUND_CRACK := Vector2(19, 4)
const GRIP_OFFSET := Vector2(9, 1)

var _elapsed := 0.0

@onready var _black: ColorRect = $Black
@onready var _stage: Node2D = $Stage
@onready var _knight: Node2D = $Stage/Knight
@onready var _soul: CanvasGroup = $Stage/Soul
@onready var _soul_figure: Node2D = $Stage/Soul/Figure
@onready var _hand: Node2D = $Stage/Hand


func _ready() -> void:
	_knight.draw.connect(_draw_knight)
	_soul_figure.draw.connect(_draw_soul)
	_hand.draw.connect(_draw_hand)
	get_viewport().size_changed.connect(_position_stage)
	_position_stage()


func _position_stage() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var stage_scale := minf(viewport_size.x / 960.0, viewport_size.y / 540.0) * 7.0
	_stage.position = viewport_size * Vector2(0.50, 0.62)
	_stage.scale = Vector2.ONE * stage_scale


func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_elapsed = minf(_elapsed + delta, DURATION)
	_black.color.a = smoothstep(0.0, 0.4, _elapsed)
	_update_soul()
	_knight.queue_redraw()
	_hand.queue_redraw()
	if _elapsed >= DURATION:
		set_process(false)
		finished.emit()


func _draw_knight() -> void:
	var opacity := smoothstep(0.05, 0.45, _elapsed) * (1.0 - smoothstep(3.86, DURATION, _elapsed))
	var red_eye := smoothstep(2.75, 2.97, _elapsed) * opacity
	KnightPose.draw_pose(_knight, Vector2.ZERO, 0.0, opacity, true, red_eye)


func _update_soul() -> void:
	var fade_in := smoothstep(0.60, 0.91, _elapsed)
	var fade_out := 1.0 - smoothstep(2.59, 2.77, _elapsed)
	_soul.self_modulate.a = SOUL_OPACITY * fade_in * fade_out
	var lift := smoothstep(0.64, 1.96, _elapsed)
	var place_back := smoothstep(2.17, 2.75, _elapsed)
	_soul.position = SOUL_PEAK * lift * (1.0 - place_back)


func _draw_soul() -> void:
	KnightPose.draw_pose(_soul_figure, Vector2.ZERO, 0.0, 1.0, false)


func _draw_hand() -> void:
	var reach := smoothstep(1.38, 1.99, _elapsed)
	var grip := smoothstep(1.96, 2.16, _elapsed) * (1.0 - smoothstep(2.67, 2.83, _elapsed))
	var place_back := smoothstep(2.17, 2.75, _elapsed)
	var retreat := smoothstep(2.80, 3.14, _elapsed)
	var opacity := smoothstep(0.0, 0.25, reach) * (1.0 - retreat)
	if opacity <= 0.0:
		return

	var palm := (GROUND_CRACK + Vector2(0, 7)).lerp(SOUL_PEAK + GRIP_OFFSET, reach)
	palm = palm.lerp(GRIP_OFFSET, place_back).lerp(GROUND_CRACK + Vector2(0, 7), retreat)
	_hand.draw_polyline(PackedVector2Array([
		GROUND_CRACK + Vector2(-8, 0), GROUND_CRACK + Vector2(-4, -1), GROUND_CRACK,
		GROUND_CRACK + Vector2(3, -1), GROUND_CRACK + Vector2(8, 1),
	]), Color(0.34, 0.29, 0.36, opacity), 0.65)
	SkeletalHand.draw_hand(_hand, GROUND_CRACK, palm, grip, opacity)
