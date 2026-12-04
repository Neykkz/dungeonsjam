class_name DynamiteWeapon
extends Weapon

@export var max_charge_time := 1.25
@export var min_throw_distance := 16.0
@export var max_throw_distance := 72.0
@export var blast_radius := DynamiteProjectile.DEFAULT_BLAST_RADIUS

var _charging := false
var _charge_time := 0.0


func attack() -> bool:
	if data == null or data.projectile_scene == null or _cooldown_left > 0.0 or _charging:
		return false
	_charging = true
	_charge_time = 0.0
	queue_redraw()
	return true


func is_charging() -> bool:
	return _charging


func get_charge_ratio() -> float:
	return clampf(_charge_time / maxf(max_charge_time, 0.001), 0.0, 1.0)


func cancel_attack() -> void:
	_charging = false
	_charge_time = 0.0
	queue_redraw()


func set_attack_held(held: bool) -> void:
	if held or not _charging:
		return
	var origin := global_position
	var landing := _get_landing_position()
	cancel_attack()
	var projectile := SpawnUtils.spawn(self, data.projectile_scene, origin) as DynamiteProjectile
	if projectile == null:
		return
	projectile.radius = blast_radius
	projectile.launch_at(origin, landing, data.damage)
	_track_active_attack(projectile)
	attack_fired.emit(projectile)


func _process(delta: float) -> void:
	super._process(delta)
	if _charging:
		_charge_time = minf(_charge_time + delta, max_charge_time)
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _charging:
		cancel_attack()


func _get_landing_position() -> Vector2:
	var distance := lerpf(min_throw_distance, max_throw_distance, get_charge_ratio())
	return DynamiteProjectile.get_landing_position(self, global_position, aim_direction, distance * _world_scale())


func _draw() -> void:
	if not _charging:
		return
	var center := to_local(_get_landing_position())
	var accent := Color("#ffd365").lerp(Color("#ff874e"), get_charge_ratio())
	draw_dashed_line(Vector2.ZERO, center, Color(accent, 0.7), 0.8, 4.0)
	draw_circle(center, blast_radius, Color(accent, 0.12))
	draw_arc(center, blast_radius, 0.0, TAU, 48, Color(accent, 0.8), 1.0)
	draw_line(center - Vector2(3, 0), center + Vector2(3, 0), accent, 1.0)
	draw_line(center - Vector2(0, 3), center + Vector2(0, 3), accent, 1.0)
