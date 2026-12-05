class_name ThreadSpider
extends Spider

const WINDUP_TIME := 0.65
const BASE_HERO_ATTACK_CHANCE := 30
const HERO_ATTACK_CHANCE_STEP := 10
const WEB_LIFETIME := 1.9
const BARRIER_DISTANCE := 23.0

const THREAD_SCENE := preload("res://entities/thread_spider/web_thread.tscn")

@export var shoot_interval := 3.2
@export var dash_speed := 620.0
@export var thread_range := 740.0
@export var slow_duration := 1.55
@export var prediction_time := 0.22

var _web_thread: WebThread
var _queued_strike := false
var _has_telegraph := false
var _strike_endpoint := Vector2.ZERO
var _strike_origin := Vector2.ZERO
var _hero_attack_chance := BASE_HERO_ATTACK_CHANCE
var _landed_once := false
var _shoot_left := 0.0
var _dashing := false
var _dash_target := Vector2.ZERO


func _land(_player: Node2D) -> void:
	state = State.GROUNDED
	_landed_once = true
	_shoot_left = WINDUP_TIME
	_set_grounded(true)


func _physics_process(delta: float) -> void:
	if not _landed_once:
		super._physics_process(delta)
		return
	if health.is_dead:
		return
	if _dashing and not _paused:
		_move_along_thread(delta)
		return
	if not knockback.velocity.is_zero_approx():
		_knockback_blocked = move_and_collide(knockback.velocity * _world_scale() * delta) != null
		knockback.velocity = knockback.velocity.move_toward(Vector2.ZERO, knockback.damping * delta)
		_clamp_to_floor()
	if _paused:
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if player == null:
		return
	_shoot_left -= delta
	if _shoot_left <= WINDUP_TIME and not _has_telegraph:
		_start_telegraph(player)

	var windup := 1.0 - smoothstep(0.0, WINDUP_TIME, _shoot_left)
	var aim := global_position.direction_to(_strike_endpoint) if _queued_strike else Vector2.DOWN
	sprite.position = sprite.position.lerp(-aim * 2.5 * windup, 1.0 - exp(-18.0 * delta))
	var angle := aim.angle() - PI * 0.5 if windup > 0.0 else 0.0
	sprite.rotation = lerp_angle(sprite.rotation, angle, 1.0 - exp(-18.0 * delta))
	if _shoot_left <= 0.0:
		_fire_web(player)


func _roll_hero_attack() -> bool:
	var target_hero := randi_range(1, 100) <= _hero_attack_chance
	if target_hero:
		_hero_attack_chance = BASE_HERO_ATTACK_CHANCE
	else:
		_hero_attack_chance = mini(_hero_attack_chance + HERO_ATTACK_CHANCE_STEP, 100)
	return target_hero


func _start_telegraph(player: CharacterBody2D) -> void:
	_clear_thread()
	_has_telegraph = true
	var bounds := _get_play_bounds()
	_queued_strike = _roll_hero_attack() or not bounds.has_area()
	var origin := global_position
	_web_thread = SpawnUtils.spawn(self, THREAD_SCENE, origin) as WebThread
	if _web_thread == null:
		return

	if _queued_strike:
		_strike_origin = origin
		var endpoint := _get_thread_endpoint(origin, _predict_aim(player))
		var query := PhysicsRayQueryParameters2D.create(origin, endpoint, wall_mask | SOLID_DECOR_LAYER, [get_rid()])
		var hit := get_world_2d().direct_space_state.intersect_ray(query)
		_strike_endpoint = hit.get("position", endpoint)
		_web_thread.preview_strike(_strike_endpoint)
	else:
		_web_thread.preview_barrier(bounds, player.global_position, origin, BARRIER_DISTANCE * _world_scale())


func _fire_web(player: CharacterBody2D) -> void:
	_has_telegraph = false
	_shoot_left = shoot_interval
	if not is_instance_valid(_web_thread):
		return
	if not _queued_strike:
		_web_thread.activate_barrier(slow_duration, WEB_LIFETIME)
		return

	_web_thread.flash_strike()
	var ray := PhysicsRayQueryParameters2D.create(_strike_origin, _strike_endpoint, wall_mask | SOLID_DECOR_LAYER | player.collision_layer, [get_rid()])
	ray.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	var endpoint: Vector2 = hit.get("position", _strike_endpoint)
	if hit.get("collider") == player and player.has_method("take_damage"):
		player.take_damage(web_damage)
	_dash_to(endpoint)


func _predict_aim(player: CharacterBody2D) -> Vector2:
	var projected := player.global_position + player.velocity * prediction_time
	var bounds := _get_play_bounds()
	if bounds.has_area():
		projected = projected.clamp(bounds.position, bounds.end)
	var aim := global_position.direction_to(projected)
	return aim if not aim.is_zero_approx() else Vector2.DOWN


func _get_thread_endpoint(origin: Vector2, aim: Vector2) -> Vector2:
	var reach := thread_range
	var bounds := _get_play_bounds()
	if bounds.has_area():
		for axis in range(2):
			if not is_zero_approx(aim[axis]):
				var boundary := bounds.end[axis] if aim[axis] > 0.0 else bounds.position[axis]
				reach = minf(reach, (boundary - origin[axis]) / aim[axis])
	return origin + aim * maxf(reach, 0.0)


func _dash_to(endpoint: Vector2) -> void:
	if global_position.distance_to(endpoint) < 12.0:
		return
	var bounds := _get_play_bounds().grow(-9.0 * _world_scale())
	_dash_target = endpoint.clamp(bounds.position, bounds.end) if bounds.has_area() else endpoint
	_dashing = true
	knockback.reset()


func _move_along_thread(delta: float) -> void:
	var motion := (_dash_target - global_position).limit_length(dash_speed * delta)
	if not motion.is_zero_approx():
		sprite.rotation = lerp_angle(sprite.rotation, motion.angle() - PI * 0.5, 1.0 - exp(-26.0 * delta))
	sprite.position = sprite.position.lerp(Vector2.ZERO, 1.0 - exp(-22.0 * delta))
	if move_and_collide(motion) != null or global_position.distance_to(_dash_target) <= 1.0:
		_dashing = false


func _clamp_to_floor() -> void:
	var bounds := _get_play_bounds().grow(-9.0 * _world_scale())
	if bounds.has_area():
		global_position = global_position.clamp(bounds.position, bounds.end)


func _clear_thread() -> void:
	if is_instance_valid(_web_thread):
		_web_thread.queue_free()
	_web_thread = null


func _exit_tree() -> void:
	_clear_thread()
