class_name ViolinWeapon
extends Weapon

## Скрипка: удержание атаки натягивает смычок до 3 секунд.
## Чем дольше заряд, тем выше урон, скорость, дальность и пробитие.
## При отпускании или ровно на 3.0 с выстрел происходит автоматически.

@export var max_charge_time: float = 3.0
@export var min_damage: float = 0.35
@export var max_damage: float = 1.30
@export var min_speed: float = 260.0
@export var max_speed: float = 620.0
@export var min_lifetime: float = 0.55
@export var max_lifetime: float = 1.4
@export var min_pierce: int = 1
@export var max_pierce: int = 5

var _charging: bool = false
var _charge_time: float = 0.0


func attack() -> bool:
	if data == null or data.projectile_scene == null:
		return false
	if _cooldown_left > 0.0 or _charging or _active_attack != null:
		return false
	_charging = true
	_charge_time = 0.0
	_update_charge_visual()
	queue_redraw()
	return true


func set_attack_held(held: bool) -> void:
	if not held and _charging:
		_fire_charged()


func cancel_attack() -> void:
	_charging = false
	_charge_time = 0.0
	_update_visual()
	queue_redraw()


func get_charge_ratio() -> float:
	return clampf(_charge_time / maxf(max_charge_time, 0.001), 0.0, 1.0)


func is_charging() -> bool:
	return _charging


func _process(delta: float) -> void:
	super._process(delta)
	if not _charging:
		return
	_charge_time = clampf(_charge_time + delta, 0.0, max_charge_time)
	_update_charge_visual()
	queue_redraw()
	if _charge_time >= max_charge_time:
		_fire_charged()


func _fire_charged() -> void:
	if not _charging:
		return
	_charging = false
	var ratio := get_charge_ratio()
	_charge_time = 0.0
	queue_redraw()

	var damage := lerpf(min_damage, max_damage, ratio)
	var speed := lerpf(min_speed, max_speed, ratio)
	var lifetime := lerpf(min_lifetime, max_lifetime, ratio)
	var pierce_count := int(round(lerpf(float(min_pierce), float(max_pierce), ratio)))
	var origin := global_position + aim_direction * attack_spawn_offset * _world_scale()
	var attack := SpawnUtils.spawn(self, data.projectile_scene, origin)
	if attack == null:
		_update_visual()
		return
	if attack.has_method("launch_charged"):
		attack.call("launch_charged", global_position, aim_direction, damage, speed, lifetime, pierce_count)
	elif attack.has_method("launch"):
		attack.call("launch", global_position, aim_direction, damage)
	_track_active_attack(attack)
	attack_fired.emit(attack)


func _update_visual() -> void:
	if _charging:
		_update_charge_visual()
		return
	super._update_visual()


func _update_charge_visual() -> void:
	if _sprite == null:
		return
	var offset := data.hand_offset if data != null else Vector2.ZERO
	var pull := get_charge_ratio() * 5.0
	_sprite.position = aim_direction * (hand_distance - pull) + offset
	_sprite.rotation = aim_direction.angle()


func _draw() -> void:
	if not _charging:
		return
	var ratio := get_charge_ratio()
	var bar_position := aim_direction * 18.0 + Vector2(-10.0, -12.0)
	draw_rect(Rect2(bar_position, Vector2(20.0, 4.0)), Color(0.05, 0.04, 0.08, 0.85))
	draw_rect(
		Rect2(bar_position + Vector2(1.0, 1.0), Vector2(18.0 * ratio, 2.0)),
		Color(1.0, 0.55 + ratio * 0.35, 0.18, 1.0)
	)
	var arrow_start := aim_direction * 4.0
	var arrow_end := aim_direction * (12.0 + ratio * 8.0)
	draw_line(arrow_start, arrow_end, Color(0.95, 0.9, 0.72, 0.9), 1.0)
	draw_circle(arrow_end, 1.5, Color(1.0, 0.95, 0.55, 0.95))


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
