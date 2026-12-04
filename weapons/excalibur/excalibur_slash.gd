extends Node2D

const Combat := preload("res://weapons/excalibur/excalibur_combat.gd")
const DURATION := 0.2

var radius: float
var holy: bool
var _elapsed := 0.0


func _ready() -> void:
	z_index = 5
	add_to_group("encounter")
	add_to_group("player_attack")


func _physics_process(_delta: float) -> void:
	clear_projectiles()


func clear_projectiles() -> void:
	var space := get_world_2d().direct_space_state
	var direction := global_transform.x.normalized()
	for group in [&"enemy_projectile", &"hostile_projectile"]:
		for node in get_tree().get_nodes_in_group(group):
			var projectile := node as Node2D
			if projectile == null or projectile.is_queued_for_deletion():
				continue
			var offset := projectile.global_position - global_position
			if offset.length_squared() > radius * radius:
				continue
			if not offset.is_zero_approx() and offset.normalized().dot(direction) < cos(deg_to_rad(72.0)):
				continue
			if Combat.wall_hit(space, global_position, projectile.global_position).is_empty():
				projectile.queue_free()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= DURATION:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	var progress := _elapsed / DURATION
	var alpha := 1.0 - progress
	var sweep_radius := radius * lerpf(0.65, 1.0, progress)
	draw_arc(Vector2.ZERO, sweep_radius, -1.26, 1.26, 18, Color(0.92, 0.52, 0.12, alpha * 0.6), 11.0 if holy else 8.0)
	draw_arc(Vector2.ZERO, sweep_radius - 3.0, -1.2, 1.2, 18, Color(1.0, 0.82, 0.32, alpha), 5.0)
	draw_arc(Vector2.ZERO, sweep_radius - 5.0, -1.0, 1.0, 16, Color(1.0, 0.98, 0.74, alpha), 2.0)
