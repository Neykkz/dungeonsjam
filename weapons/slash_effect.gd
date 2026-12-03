class_name SlashEffect
extends Node2D

## Мгновенный круговой удар + короткая визуальная дуга.
## Используется сковородкой и базовым мечом, но может стоять у ловушек/врагов.

signal finished

@export var radius: float = 26.0
@export var duration: float = 0.32
@export var knockback_force: float = 220.0
@export var arc_color: Color = Color(1.0, 0.84, 0.42, 1.0)
@export var inner_arc_color: Color = Color(1.0, 1.0, 1.0, 0.8)

@onready var splash: AreaSplashComponent = $AreaSplashComponent

var _elapsed: float = 0.0
var _angle: float = 0.0
var _is_finished: bool = false


func _ready() -> void:
	add_to_group("player_attack")


func launch(origin: Vector2, direction: Vector2, base_damage: float) -> void:
	global_position = origin
	if direction != Vector2.ZERO:
		_angle = direction.angle()
	splash.set_source(self)
	splash.radius = radius
	splash.knockback_force = knockback_force
	splash.explode(global_position, base_damage)
	queue_redraw()


func _process(delta: float) -> void:
	if _is_finished:
		return
	_elapsed += delta
	queue_redraw()
	if _elapsed >= duration:
		_finish()


func _draw() -> void:
	var progress := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	var start_angle := _angle - 1.3 + progress * 2.6
	var end_angle := start_angle + 1.7
	var color := arc_color
	color.a *= 1.0 - progress * 0.7
	draw_arc(Vector2.ZERO, radius * (0.85 + progress * 0.15), start_angle, end_angle, 24, color, 4.0)
	var inner := inner_arc_color
	inner.a *= 1.0 - progress * 0.8
	draw_arc(Vector2.ZERO, radius * 0.65, start_angle, end_angle, 20, inner, 2.0)


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()
