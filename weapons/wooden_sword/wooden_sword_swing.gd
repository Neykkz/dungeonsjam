class_name WoodenSwordSwing
extends Node2D

signal finished

const HALF_ANGLE := PI / 3.0
const WINDUP := 0.26
const SWING_END := WINDUP + 0.16
const IMPACT_TIME := (WINDUP + SWING_END) / 2.0
const DURATION := SWING_END + 0.16

@onready var splash: AreaSplashComponent = $AreaSplashComponent

var wielder: Node2D
var direction := Vector2.RIGHT
var elapsed := 0.0
var _damage := 0.0


func launch(origin: Vector2, aim: Vector2, damage: float) -> void:
	global_position = origin
	direction = aim
	_damage = damage


func retarget(aim: Vector2) -> void:
	if elapsed < IMPACT_TIME and not aim.is_zero_approx():
		direction = aim.normalized()
		queue_redraw()


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	var previous := elapsed
	elapsed += delta
	if is_instance_valid(wielder):
		global_position = wielder.global_position
	queue_redraw()
	if previous < IMPACT_TIME and elapsed >= IMPACT_TIME:
		splash.explode(global_position, _damage, direction)
	if elapsed >= DURATION:
		finished.emit()
		queue_free()


func _draw() -> void:
	var alpha := smoothstep(0.0, 0.10, elapsed) * (1.0 - smoothstep(SWING_END, DURATION, elapsed))
	var angle := direction.angle()
	var start := angle - HALF_ANGLE
	var finish := angle + HALF_ANGLE
	var radius := splash.radius
	var sector := PackedVector2Array([Vector2.ZERO])
	for index in range(21):
		var edge := lerpf(start, finish, float(index) / 20.0)
		sector.append(Vector2.from_angle(edge) * radius)
	draw_colored_polygon(sector, Color(1.0, 0.69, 0.34, alpha * 0.18))
	draw_arc(Vector2.ZERO, radius, start, finish, 20, Color(1.0, 0.76, 0.47, alpha * 0.6), 0.8)
	if elapsed >= WINDUP and elapsed <= SWING_END:
		var sweep := lerpf(start, finish, inverse_lerp(WINDUP, SWING_END, elapsed))
		draw_arc(Vector2.ZERO, radius, maxf(start, sweep - 0.48), sweep, 10, Color(1.0, 0.91, 0.66, alpha), 2.0)
