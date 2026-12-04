class_name ChargedWeapon
extends Weapon

@export var max_charge_time := 1.0
@export var auto_release_at_full := false

var _charging := false
var _charge_time := 0.0


func attack() -> bool:
	if _charging or not _can_attack() or data.projectile_scene == null:
		return false
	_charging = true
	_charge_time = 0.0
	_refresh_charge_visual()
	return true


func cancel_attack() -> void:
	_charging = false
	_charge_time = 0.0
	_refresh_charge_visual()


func set_attack_held(held: bool) -> void:
	if not held and _charging:
		_release_charge()


func get_charge_ratio() -> float:
	return clampf(_charge_time / maxf(max_charge_time, 0.001), 0.0, 1.0)


func is_charging() -> bool:
	return _charging


func _process(delta: float) -> void:
	super._process(delta)
	if not _charging:
		return
	_charge_time = minf(_charge_time + delta, maxf(max_charge_time, 0.001))
	_refresh_charge_visual()
	if auto_release_at_full and get_charge_ratio() >= 1.0:
		_release_charge()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _charging:
		cancel_attack()


func _release_charge() -> void:
	var ratio := get_charge_ratio()
	cancel_attack()
	_complete_attack(_perform_charged_attack(ratio))


func _perform_charged_attack(_ratio: float) -> Node:
	return null


func _refresh_charge_visual() -> void:
	_update_visual()
	queue_redraw()
