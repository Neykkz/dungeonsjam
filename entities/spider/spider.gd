class_name Spider
extends CharacterBody2D

enum State { DESCENDING, GROUNDED, BITE, SHOOT, ASCENDING }

const WEB_SCENE := preload("res://entities/spider/spider_web_projectile.tscn")
const ENEMY_LAYER := 8
const SOLID_DECOR_LAYER := 16
const BITE_WINDUP := 0.12
const BITE_SNAP := 0.08
const BITE_DURATION := 0.32
const LANDING_GRID_STEP := 12.0
const HEALTH_BAR_OFFSET := 17.0

@export var bite_damage: int = 1
@export var web_damage: int = 1
@export var ground_stay_duration: float = 3.0
@export var descent_speed: float = 150.0
@export var min_spawn_distance: float = 150.0
@export var bite_range: float = 48.0
@export_flags_2d_physics var wall_mask: int = 2

@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var knockback: KnockbackComponent = $KnockbackComponent
@onready var pain: PainStunComponent = $PainStunComponent
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var thread: Line2D = $Thread
@onready var _health_bar: Node2D = $HealthBar

var state := State.DESCENDING
var _bounds_source: Node
var _height := 0.0
var _drop_height := 1.0
var _ground_left := 0.0
var _action_elapsed := 0.0
var _retry_left := 0.0
var _bite_ready := true
var _shot_direction := Vector2.ZERO
var _bite_direction := Vector2.DOWN
var _paused := false
var _knockback_blocked := false
var _hurt_tween: Tween


func _ready() -> void:
	health.damaged.connect(_on_damaged)
	visible = false
	knockback.set_physics_process(false)
	_set_grounded(false)


func _on_damaged(_amount: float, _health_left: float) -> void:
	_reset_hurt_pose()
	sprite.self_modulate = Color("#ff7474")
	sprite.skew = -0.18
	_hurt_tween = sprite.create_tween().set_parallel()
	_hurt_tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.22)
	_hurt_tween.tween_property(sprite, "skew", 0.0, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _reset_hurt_pose() -> void:
	if _hurt_tween != null:
		_hurt_tween.kill()
		_hurt_tween = null
	sprite.self_modulate = Color.WHITE
	sprite.skew = 0.0


func is_airborne() -> bool:
	return state == State.DESCENDING or state == State.ASCENDING


func set_ai_paused(value: bool) -> void:
	_paused = value


func get_knockback_speed() -> float:
	return knockback.velocity.length()


func is_knockback_blocked() -> bool:
	return _knockback_blocked


func take_damage(amount: float, impulse: Vector2 = Vector2.ZERO, source: Node = null) -> void:
	hurtbox.receive_hit(amount, source, impulse.normalized(), impulse.length() * 20.0)


func _physics_process(delta: float) -> void:
	if health.is_dead:
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not visible:
		_retry_left -= delta
		if player != null and _retry_left <= 0.0:
			_retry_left = 0.25
			_choose_landing(player)
		return

	if is_airborne():
		_update_air(delta, player)
		return

	if not knockback.velocity.is_zero_approx():
		_knockback_blocked = move_and_collide(knockback.get_motion_velocity() * _world_scale() * delta) != null
		var bounds := _get_play_bounds().grow(-9.0 * _world_scale())
		if bounds.has_area():
			global_position = global_position.clamp(bounds.position, bounds.end)
		knockback.velocity = knockback.velocity.move_toward(Vector2.ZERO, knockback.damping * delta)
	_ground_left -= delta
	if _ground_left <= 0.0:
		state = State.ASCENDING
		_drop_height = _height_above_screen(global_position.y)
		pain.clear_pain()
		_set_grounded(false)
		_update_air_visual()
		return

	if _paused:
		return
	var in_bite_range := _can_bite(player)
	if not in_bite_range:
		_bite_ready = true
	if state != State.BITE and in_bite_range and _bite_ready:
		_begin_bite(player)

	match state:
		State.BITE:
			_update_bite(delta, player)
		State.SHOOT:
			_action_elapsed += delta
			var recoil := 1.0 - smoothstep(0.0, 0.20, _action_elapsed)
			sprite.position = -_shot_direction * 2.5 * recoil
			if _action_elapsed >= 0.2:
				state = State.GROUNDED
		State.GROUNDED:
			sprite.position = sprite.position.lerp(Vector2.ZERO, 1.0 - exp(-16.0 * delta))
			sprite.rotation = lerp_angle(sprite.rotation, 0.0, 1.0 - exp(-14.0 * delta))


func _choose_landing(player: Node2D) -> void:
	var bounds := _get_play_bounds().grow(-9.0 * _world_scale())
	if not bounds.has_area():
		return

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = $CollisionShape2D.shape
	query.collision_mask = wall_mask | ENEMY_LAYER | SOLID_DECOR_LAYER
	var player_position := player.global_position
	var occupied_landings: Array[Vector2] = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Spider and enemy != self and enemy.visible and enemy.is_airborne():
			occupied_landings.append(enemy.global_position)
	var clearance := 18.0 * _world_scale()
	var columns := ceili(bounds.size.x / LANDING_GRID_STEP)
	var rows := ceili(bounds.size.y / LANDING_GRID_STEP)
	var candidates: Array[Vector2] = []
	var min_distance_sq := min_spawn_distance * min_spawn_distance
	for row in range(rows + 1):
		for column in range(columns + 1):
			var point := bounds.position + bounds.size * Vector2(float(column) / columns, float(row) / rows)
			if point.distance_squared_to(player_position) >= min_distance_sq:
				candidates.append(point)
	candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(player_position) > b.distance_squared_to(player_position)
	)
	for point in candidates:
		if occupied_landings.any(func(other: Vector2) -> bool: return point.distance_to(other) < clearance):
			continue
		query.transform = Transform2D(0.0, global_scale, 0.0, point)
		if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
			continue
		if _bounds_source.has_method("is_landing_clear") and not _bounds_source.is_landing_clear(point, 9.0 * _world_scale()):
			continue
		global_position = point
		_drop_height = _height_above_screen(point.y)
		_height = _drop_height
		state = State.DESCENDING
		visible = true
		_update_air_visual()
		return


func _update_air(delta: float, player: Node2D) -> void:
	# Скорость задана в мировых пикселях, даже если комната масштабирована.
	var speed := maxf(descent_speed, 1.0) / _world_scale()
	if state == State.DESCENDING:
		_height = move_toward(_height, 0.0, speed * delta)
		_update_air_visual()
		if is_zero_approx(_height):
			_land(player)
	else:
		_height = move_toward(_height, _drop_height, speed * delta)
		_update_air_visual()
		if is_equal_approx(_height, _drop_height):
			visible = false


func _land(player: Node2D) -> void:
	state = State.GROUNDED
	_ground_left = ground_stay_duration
	_bite_ready = true
	_set_grounded(true)
	if _can_bite(player):
		_begin_bite(player)
	elif player != null:
		state = State.SHOOT
		_action_elapsed = 0.0
		_shot_direction = global_position.direction_to(player.global_position)
		sprite.position = -_shot_direction * 2.5
		var web := SpawnUtils.spawn(self, WEB_SCENE, global_position) as SpiderWebProjectile
		if web != null:
			web.launch(global_position, global_position.direction_to(player.global_position), web_damage, wall_mask)


func _can_bite(player: Node2D) -> bool:
	if player == null or global_position.distance_to(player.global_position) > bite_range:
		return false
	var ray := PhysicsRayQueryParameters2D.create(global_position, player.global_position, wall_mask, [get_rid()])
	ray.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.get("collider") == player


func _begin_bite(player: Node2D) -> void:
	state = State.BITE
	_bite_ready = false
	_action_elapsed = 0.0
	_bite_direction = global_position.direction_to(player.global_position)
	if _bite_direction.is_zero_approx():
		_bite_direction = Vector2.DOWN
	sprite.rotation = _bite_direction.angle() - PI * 0.5
	sprite.stop()
	sprite.animation = &"bite"
	sprite.frame = 0


func _update_bite(delta: float, player: Node2D) -> void:
	var was_winding_up := _action_elapsed < BITE_WINDUP
	_action_elapsed += delta
	if was_winding_up and _action_elapsed >= BITE_WINDUP and _can_bite(player):
		if player.has_method("take_damage"):
			player.take_damage(bite_damage)
	if _action_elapsed < BITE_WINDUP:
		var windup := _action_elapsed / BITE_WINDUP
		var coil := -3.0 * smoothstep(0.0, 0.72, windup)
		var strike := smoothstep(0.70, 1.0, windup)
		sprite.position = _bite_direction * lerpf(coil, 7.0, strike)
	elif _action_elapsed < BITE_WINDUP + BITE_SNAP:
		sprite.frame = 1
		var snap := (_action_elapsed - BITE_WINDUP) / BITE_SNAP
		sprite.position = _bite_direction * lerpf(7.0, 5.0, smoothstep(0.0, 1.0, snap))
	elif _action_elapsed < BITE_DURATION:
		sprite.frame = 2
		var recover := inverse_lerp(BITE_WINDUP + BITE_SNAP, BITE_DURATION, _action_elapsed)
		sprite.position = _bite_direction * lerpf(5.0, 0.0, smoothstep(0.0, 1.0, recover))
	else:
		sprite.position = Vector2.ZERO
		sprite.play(&"idle")
		state = State.GROUNDED


func _set_grounded(grounded: bool) -> void:
	if not grounded:
		_reset_hurt_pose()
	health.invulnerable = not grounded
	hurtbox.set_active(grounded)
	collision_layer = ENEMY_LAYER if grounded else 0
	collision_mask = (wall_mask | SOLID_DECOR_LAYER) if grounded else 0
	$CollisionShape2D.set_deferred("disabled", not grounded)
	knockback.reset()
	_knockback_blocked = false
	knockback.enabled = grounded
	thread.visible = not grounded
	sprite.rotation = 0.0
	sprite.play(&"idle")


func _update_air_visual() -> void:
	sprite.position = Vector2(0.0, -_height)
	_health_bar.position.y = -_height - HEALTH_BAR_OFFSET
	thread.set_point_position(0, Vector2(0.0, -_drop_height))
	thread.set_point_position(1, sprite.position)
	queue_redraw()


func _draw() -> void:
	var progress := 1.0 - clampf(_height / _drop_height, 0.0, 1.0)
	var half_width := roundf(lerpf(4.0, 11.0, progress))
	var tint := Color(0.06, 0.04, 0.09, lerpf(0.28, 0.68, progress))
	draw_rect(Rect2(-half_width + 2.0, 2.0, (half_width - 2.0) * 2.0, 6.0), tint)
	draw_rect(Rect2(-half_width, 3.0, 2.0, 4.0), tint)
	draw_rect(Rect2(half_width - 2.0, 3.0, 2.0, 4.0), tint)


func _get_play_bounds() -> Rect2:
	if not is_instance_valid(_bounds_source):
		var ancestor := get_parent()
		while ancestor != null and not ancestor.has_method("get_play_bounds"):
			ancestor = ancestor.get_parent()
		_bounds_source = ancestor
		if _bounds_source == null:
			_bounds_source = get_tree().get_first_node_in_group("play_bounds")
	if _bounds_source != null and _bounds_source.has_method("get_play_bounds"):
		return _bounds_source.get_play_bounds()
	return Rect2()


func _height_above_screen(ground_y: float) -> float:
	var world_top := (get_canvas_transform().affine_inverse() * get_viewport_rect().position).y
	return maxf(48.0, (ground_y - world_top + 24.0) / _world_scale())


func _world_scale() -> float:
	return maxf(absf(global_scale.y), 0.001)
