extends "res://weapons/hand_melee_weapon.gd"

const RUNUP_DURATION := 0.75
const RUNUP_SPEED_MULTIPLIER := 1.1
const RUNUP_BONUS := 1.5
const SAME_DIRECTION := 0.99
const ChargeGauge := preload("res://weapons/effects/charge_gauge.gd")

var _runup_time := 0.0
var _runup_direction := Vector2.ZERO


func update_runup(direction: Vector2, delta: float) -> void:
	if direction.is_zero_approx():
		cancel_attack()
		return
	if direction.dot(_runup_direction) < SAME_DIRECTION:
		_runup_time = 0.0
	_runup_direction = direction
	_runup_time = minf(_runup_time + delta * RUNUP_SPEED_MULTIPLIER, RUNUP_DURATION)
	queue_redraw()


func get_attack_charge() -> float:
	return _runup_time / RUNUP_DURATION


func cancel_attack() -> void:
	if _runup_time > 0.0:
		queue_redraw()
	_runup_time = 0.0
	_runup_direction = Vector2.ZERO


func _spawn_attack(origin: Vector2, direction: Vector2) -> Node:
	var thrust := SpawnUtils.spawn(self, data.projectile_scene, origin) as BaguetteSpearEffect
	if thrust == null:
		return null
	var charged := _runup_time >= RUNUP_DURATION and direction.dot(_runup_direction) >= SAME_DIRECTION
	var multiplier := RUNUP_BONUS if charged else 1.0
	thrust.launch(global_position, direction, get_attack_damage(data.damage * multiplier), multiplier)
	if charged:
		cancel_attack()
	return thrust


func _draw() -> void:
	if _runup_time > 0.0:
		ChargeGauge.draw_fill(self, Vector2(-10, 9), get_attack_charge())
