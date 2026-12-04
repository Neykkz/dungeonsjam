class_name ExcaliburSlash
extends Node2D

const Combat := preload("res://weapons/excalibur/excalibur_combat.gd")
const DURATION := 0.2

var radius: float
var holy: bool
var hostile := false
var _elapsed := 0.0


static func spawn(container: Node2D, pose: Transform2D, reach: float, holy_hit: bool, enemy_attack: bool = false) -> ExcaliburSlash:
	var slash := ExcaliburSlash.new()
	slash.radius = reach
	slash.holy = holy_hit
	slash.hostile = enemy_attack
	container.add_child(slash)
	slash.global_transform = pose
	if not enemy_attack:
		slash.clear_projectiles()
	return slash


func _ready() -> void:
	z_index = 5
	add_to_group("encounter")
	set_physics_process(not hostile)
	if not hostile:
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
	var alpha := 1.0 - smoothstep(0.12, 0.95, progress)
	var sweep := smoothstep(0.0, 0.66, progress)
	var sweep_radius := radius * lerpf(0.70, 0.96, sweep)
	var edge := lerpf(-0.10, 1.24, sweep)
	var span := lerpf(0.9, 2.25, sweep)
	var trail := PackedVector2Array()
	var inside := PackedVector2Array()
	var thickness := 6.8 if holy else 4.2
	for index in range(19):
		var t := index / 18.0
		var ray := Vector2.from_angle(edge - span * (1.0 - t))
		trail.append(ray * sweep_radius)
		inside.append(ray * (sweep_radius - 0.2 - sin(PI * t) * thickness * alpha))
	inside.reverse()
	trail.append_array(inside)
	draw_colored_polygon(trail, Color(1.0, 0.75, 0.29, alpha))
	draw_arc(Vector2.ZERO, sweep_radius - 0.8, edge - span * 0.45, edge - 0.04, 12, Color(1.0, 0.97, 0.75, alpha), 1.4)
