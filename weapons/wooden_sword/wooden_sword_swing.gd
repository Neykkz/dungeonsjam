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


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	var previous := elapsed
	elapsed += delta
	if is_instance_valid(wielder):
		global_position = wielder.global_position
	if previous < IMPACT_TIME and elapsed >= IMPACT_TIME:
		splash.explode(global_position, _damage, direction)
	if elapsed >= DURATION:
		finished.emit()
		queue_free()
