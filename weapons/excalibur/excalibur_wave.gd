class_name ExcaliburWave
extends Area2D

const Combat := preload("res://weapons/excalibur/excalibur_combat.gd")

@export var speed := 640.0
@export var width := 76.0

var hit_targets: Dictionary[int, bool] = {}
var _direction: Vector2
var _damage: float
var _holy: bool
var _hostile := false
var _bounds: Rect2
var _sweep_shape := RectangleShape2D.new()


func launch(origin: Vector2, direction: Vector2, damage: float, holy: bool, hostile: bool = false) -> void:
	global_transform = Transform2D(direction.angle(), origin)
	_direction = direction
	_damage = damage
	_holy = holy
	_hostile = hostile
	if _hostile:
		remove_from_group("player_attack")
		add_to_group("hostile_projectile")
		add_child(ReflectableProjectileComponent.new())
	if holy:
		width *= 1.5
	var room := get_parent()
	if room.has_method("get_play_bounds"):
		_bounds = room.get_play_bounds()
	else:
		var provider := get_tree().get_first_node_in_group("play_bounds")
		if provider != null and provider.has_method("get_play_bounds"):
			_bounds = provider.get_play_bounds()
		else:
			_bounds = get_canvas_transform().affine_inverse() * get_viewport_rect()
	queue_redraw()


func on_reflected(aim: Vector2) -> void:
	_direction = aim
	_hostile = false
	remove_from_group("hostile_projectile")


func _physics_process(delta: float) -> void:
	if _direction.is_zero_approx():
		queue_free()
		return
	var start := global_position
	var finish := start + _direction * speed * delta
	var space := get_world_2d().direct_space_state
	var wall := Combat.wall_hit(space, start, finish)
	var reached_edge := _bounds.has_area() and not _bounds.has_point(finish)
	if not wall.is_empty():
		finish = wall["position"]
	elif reached_edge:
		var travel := 1.0
		for axis in range(2):
			var motion := finish[axis] - start[axis]
			if not is_zero_approx(motion):
				var edge := _bounds.end[axis] if motion > 0.0 else _bounds.position[axis]
				travel = minf(travel, (edge - start[axis]) / motion)
		finish = start.lerp(finish, clampf(travel, 0.0, 1.0))

	_sweep_shape.size = Vector2(maxf(start.distance_to(finish), 1.0), width)
	var pose := Transform2D(_direction.angle(), (start + finish) * 0.5)
	if _hostile:
		_hit_players(space, pose, start)
	else:
		for hurtbox in Combat.hurtboxes(space, _sweep_shape, pose):
			var actor := hurtbox.get_actor()
			var obstruction := Combat.wall_hit(space, start, actor.global_position)
			if obstruction.is_empty() or obstruction.get("collider") == actor:
				_hit_target(hurtbox, actor, start)
		var barrel := wall.get("collider") as BreakableBarrel
		if barrel != null:
			_hit_target(barrel.hurtbox, barrel, start)

	global_position = finish
	if not wall.is_empty() or reached_edge:
		queue_free()


func _hit_players(space: PhysicsDirectSpaceState2D, pose: Transform2D, origin: Vector2) -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _sweep_shape
	query.transform = pose
	query.collision_mask = 1
	for result in space.intersect_shape(query, 8):
		var player := result.get("collider") as Node2D
		if player == null or not player.is_in_group("player") or not player.has_method("take_damage"):
			continue
		var target_id := player.get_instance_id()
		if not hit_targets.has(target_id) and Combat.wall_hit(space, origin, player.global_position).is_empty():
			hit_targets[target_id] = true
			player.call("take_damage", roundi(_damage))


func _hit_target(hurtbox: HurtboxComponent, target: Node2D, origin: Vector2) -> void:
	var target_id := target.get_instance_id()
	if hit_targets.has(target_id):
		return
	if hurtbox.receive_hit(_damage, self, Vector2.ZERO, 0.0, origin, false):
		hit_targets[target_id] = true
		if _holy and target.is_in_group("enemies") and not target.is_queued_for_deletion():
			Combat.stun(target, self)


func _draw() -> void:
	var points := PackedVector2Array()
	for index in range(13):
		var across := float(index) / 6.0 - 1.0
		points.append(Vector2(11.0 * (1.0 - across * across), across * width * 0.5))
	draw_polyline(points, Color("#f5a62daa"), 10.0 if _holy else 7.0)
	draw_polyline(points, Color("#ffd75d"), 5.0)
	draw_polyline(points, Color("#fff9c4"), 2.0)
