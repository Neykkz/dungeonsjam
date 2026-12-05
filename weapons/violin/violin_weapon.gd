class_name ViolinWeapon
extends ChargedWeapon

const ChargeGauge := preload("res://weapons/effects/charge_gauge.gd")

## Скрипка: удержание атаки натягивает смычок до 2 секунд.
## Чем дольше заряд, тем выше урон, скорость, дальность и пробитие.
## Полный заряд сохраняется до отпускания кнопки атаки.

@export var min_damage: float = 0.5
@export var max_damage: float = 2.0
@export var min_speed: float = 260.0
@export var max_speed: float = 620.0
@export var min_lifetime: float = 0.55
@export var max_lifetime: float = 1.4
@export var min_pierce: int = 1
@export var max_pierce: int = 5

const BOW_ART_ANGLE := 0.62

@onready var bow: Sprite2D = $Bow

var _bow_time := 0.0


func _process(delta: float) -> void:
	_bow_time = _bow_time + delta if is_charging() else 0.0
	super._process(delta)


func _perform_charged_attack(ratio: float) -> Node:
	var damage := get_attack_damage(lerpf(min_damage, max_damage, ratio))
	var speed := lerpf(min_speed, max_speed, ratio)
	var lifetime := lerpf(min_lifetime, max_lifetime, ratio)
	var pierce_count := int(round(lerpf(float(min_pierce), float(max_pierce), ratio)))
	var origin := global_position + aim_direction * attack_spawn_offset * _world_scale()
	var attack_node := SpawnUtils.spawn(self, data.projectile_scene, origin)
	if attack_node == null:
		return null
	if attack_node.has_method("launch_charged"):
		attack_node.call("launch_charged", global_position, aim_direction, damage, speed, lifetime, pierce_count)
	elif attack_node.has_method("launch"):
		attack_node.call("launch", global_position, aim_direction, damage)
	return attack_node


func _update_visual() -> void:
	super._update_visual()
	if _sprite == null or bow == null:
		return
	var releasing := is_attacking() and _recoil_left > 0.0
	bow.visible = is_charging() or releasing
	_sprite.visible = not is_attacking() or releasing
	var direction := _recoil_direction if releasing else aim_direction
	var side := direction.orthogonal()
	var angle := direction.angle()
	var facing_left := direction.x < 0.0
	_sprite.flip_v = facing_left
	_sprite.rotation = angle + BOW_ART_ANGLE * (-1.0 if facing_left else 1.0)
	if not bow.visible:
		return
	var stroke := sin(_bow_time * TAU * 2.0) * 4.0
	var bow_angle := PI * 0.5
	if releasing:
		var progress := 1.0 - _recoil_left / RECOIL_DURATION
		stroke = lerpf(-5.0, 7.0, smoothstep(0.0, 0.65, progress))
		bow_angle = lerpf(PI * 0.62, PI * 0.25, progress)
	bow.position = _sprite.position + direction * 1.5 + side * stroke
	bow.rotation = angle + bow_angle + BOW_ART_ANGLE


func _draw() -> void:
	if not is_charging():
		return
	var ratio := get_charge_ratio()
	var bar_position := aim_direction * 18.0 + Vector2(-10.0, -12.0)
	ChargeGauge.draw_fill(self, bar_position, ratio)
	var arrow_start := aim_direction * 4.0
	var arrow_end := aim_direction * (12.0 + ratio * 8.0)
	draw_line(arrow_start, arrow_end, Color(0.95, 0.9, 0.72, 0.9), 1.0)
	draw_circle(arrow_end, 1.5, Color(1.0, 0.95, 0.55, 0.95))
