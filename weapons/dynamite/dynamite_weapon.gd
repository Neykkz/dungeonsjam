class_name DynamiteWeapon
extends ChargedWeapon

@export var min_throw_distance := 16.0
@export var max_throw_distance := 72.0
@export var blast_radius := DynamiteProjectile.DEFAULT_BLAST_RADIUS

func _perform_charged_attack(ratio: float) -> Node:
	var origin := global_position
	var landing := _get_landing_position(ratio)
	var projectile := SpawnUtils.spawn(self, data.projectile_scene, origin) as DynamiteProjectile
	if projectile == null:
		return null
	projectile.radius = blast_radius
	projectile.launch_at(origin, landing, get_attack_damage(data.damage))
	return projectile


func _get_landing_position(ratio: float = get_charge_ratio()) -> Vector2:
	var distance := lerpf(min_throw_distance, max_throw_distance, ratio)
	return DynamiteProjectile.get_landing_position(self, global_position, aim_direction, distance * _world_scale())


func _draw() -> void:
	if not is_charging():
		return
	var center := to_local(_get_landing_position())
	var accent := Color("#ffd365").lerp(Color("#ff874e"), get_charge_ratio())
	draw_dashed_line(Vector2.ZERO, center, Color(accent, 0.7), 0.8, 4.0)
	draw_circle(center, blast_radius, Color(accent, 0.12))
	draw_arc(center, blast_radius, 0.0, TAU, 48, Color(accent, 0.8), 1.0)
	draw_line(center - Vector2(3, 0), center + Vector2(3, 0), accent, 1.0)
	draw_line(center - Vector2(0, 3), center + Vector2(0, 3), accent, 1.0)
