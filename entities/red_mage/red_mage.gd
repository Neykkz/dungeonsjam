class_name RedMage
extends CharacterBody2D

enum State { MANEUVERING, CHARGING, CASTING, COOLDOWN }

const ICICLE := preload("res://entities/red_mage/big_icicle_projectile.tscn")
const CHARGE_TIME := 1.1
const CAST_TIME := 0.35
const CAST_COOLDOWN := 1.4
const HIT_RECOVERY := 0.3
const BODY_RADIUS := 8.0
const SOLID_DECOR_LAYER := 16
const RETREAT_DISTANCE := 100.0

@export var preferred_distance: float = 190.0
@export var move_speed: float = 84.0
@export var acceleration: float = 390.0
@export var sight_distance: float = 430.0
@export_flags_2d_physics var wall_mask: int = 2

@onready var health: HealthComponent = $HealthComponent
@onready var hitbox: HitboxComponent = $HitboxComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var knockback: KnockbackComponent = $KnockbackComponent
@onready var separation: SeparationComponent = $SeparationComponent
@onready var pack: PackCoordinationComponent = $PackCoordinationComponent
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var preview: Node2D = $IcePreview

var state := State.MANEUVERING
var _time_left := 0.0
var _walk_velocity := Vector2.ZERO
var _walk_phase := 0.0
var _cast_step := 0.0
var _paused := false
var _knockback_blocked := false
var _bounds_source: Node
var _hurt_flash: Tween


func _ready() -> void:
	collision_mask = wall_mask | SOLID_DECOR_LAYER
	knockback.set_physics_process(false)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)


func take_damage(amount: float, impulse: Vector2 = Vector2.ZERO, source: Node = null) -> void:
	hurtbox.receive_hit(amount, source, impulse.normalized(), impulse.length())


func get_knockback_speed() -> float:
	return knockback.velocity.length()


func is_knockback_blocked() -> bool:
	return _knockback_blocked


func alert_to_player(target: Node2D) -> void:
	if not health.is_dead:
		pack.alert_pack(target)


func set_ai_paused(value: bool) -> void:
	_paused = value
	_walk_velocity = Vector2.ZERO
	if value:
		state = State.COOLDOWN
		_time_left = HIT_RECOVERY
		preview.hide()
	else:
		sprite.play(&"idle")


func _on_damaged(_damage: float, health_left: float) -> void:
	if health_left <= 0.0:
		return
	if _hurt_flash != null:
		_hurt_flash.kill()
	var material := sprite.material as ShaderMaterial
	material.set_shader_parameter(&"hit_flash", 1.0)
	_hurt_flash = create_tween()
	_hurt_flash.tween_property(material, "shader_parameter/hit_flash", 0.0, 0.26)


func _on_died() -> void:
	hurtbox.set_active(false)
	preview.hide()


func _physics_process(delta: float) -> void:
	if health.is_dead:
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	var desired := Vector2.ZERO
	if player != null and not _paused:
		desired = _update_combat(delta, player)
	_walk_velocity = _walk_velocity.move_toward(desired, acceleration * delta)
	var world_scale := absf(global_scale.x)
	var motion_velocity := _walk_velocity + knockback.get_motion_velocity() * world_scale
	var bounds := _get_play_bounds().grow(-BODY_RADIUS * world_scale)
	if bounds.has_area():
		var destination := global_position + motion_velocity * delta
		motion_velocity = (destination.clamp(bounds.position, bounds.end) - global_position) / delta
	_knockback_blocked = false
	velocity = motion_velocity
	move_and_slide()
	_update_pose(delta)
	for index in range(get_slide_collision_count()):
		var normal := get_slide_collision(index).get_normal()
		if knockback.velocity.dot(normal) < 0.0:
			_knockback_blocked = true
			knockback.velocity = knockback.velocity.slide(normal)
	knockback.velocity = knockback.velocity.move_toward(Vector2.ZERO, knockback.damping * delta)


func _update_pose(delta: float) -> void:
	var direction := -1.0 if sprite.flip_h else 1.0
	var pace := minf(_walk_velocity.length() / maxf(move_speed, 1.0), 1.0)
	_walk_phase = fposmod(_walk_phase + delta * 10.0 * pace, TAU)
	var offset := Vector2(0.0, -10.0 - absf(sin(_walk_phase)) * pace * 1.3)
	var lean := sin(_walk_phase) * pace * 0.06
	var step := 0.0
	if not _paused:
		match state:
			State.CHARGING:
				step = -smoothstep(0.0, CHARGE_TIME, CHARGE_TIME - _time_left)
			State.CASTING:
				step = 1.4 * (1.0 - smoothstep(0.06, CAST_TIME, CAST_TIME - _time_left))
	_cast_step = lerpf(_cast_step, step, 1.0 - exp(-20.0 * delta))
	offset.x = direction * 2.3 * _cast_step
	offset.y -= absf(_cast_step) * 0.7
	sprite.position = sprite.position.lerp(offset, 1.0 - exp(-15.0 * delta))
	sprite.rotation = lerp_angle(sprite.rotation, lean + direction * _cast_step * 0.09, 1.0 - exp(-15.0 * delta))


func _update_combat(delta: float, player: Node2D) -> Vector2:
	var offset := player.global_position - global_position
	var distance := offset.length()
	var aim := offset.normalized()
	var visible_target := distance <= sight_distance and _has_line_of_sight(player)
	if visible_target:
		alert_to_player(player)
	if absf(offset.x) > 1.0:
		sprite.flip_h = offset.x < 0.0

	_time_left -= delta
	match state:
		State.CHARGING:
			var progress := clampf(1.0 - _time_left / CHARGE_TIME, 0.0, 1.0)
			preview.scale = Vector2.ONE * (0.45 + progress * (0.1 + 0.05 * sin(progress * TAU * 3.0)))
			if _time_left <= 0.0:
				if visible_target:
					_fire(aim)
				else:
					_begin_cooldown()
			return Vector2.ZERO
		State.CASTING:
			if _time_left <= 0.0:
				_begin_cooldown()
			return Vector2.ZERO
		State.COOLDOWN:
			if _time_left <= 0.0:
				state = State.MANEUVERING

	var steering := separation.get_steering(self)
	if pack.is_alerted():
		if distance < RETREAT_DISTANCE:
			steering -= aim
		elif distance > preferred_distance or not visible_target:
			steering += aim
		elif state == State.MANEUVERING:
			state = State.CHARGING
			_walk_velocity = Vector2.ZERO
			_time_left = CHARGE_TIME
			sprite.play(&"charge")
			preview.position.x = -9.0 if sprite.flip_h else 9.0
			preview.scale = Vector2.ONE * 0.45
			preview.show()
			return Vector2.ZERO
	return steering.limit_length() * move_speed


func _fire(aim: Vector2) -> void:
	state = State.CASTING
	_time_left = CAST_TIME
	sprite.play(&"cast")
	preview.hide()
	var scene := get_tree().current_scene
	if scene == null:
		return
	var projectile := ICICLE.instantiate() as BigIcicleProjectile
	projectile.position = scene.to_local(global_position) if scene is Node2D else global_position
	scene.add_child(projectile)
	projectile.damage = roundi(hitbox.damage)
	projectile.fire(global_position, aim, wall_mask)


func _begin_cooldown() -> void:
	state = State.COOLDOWN
	_time_left = CAST_COOLDOWN
	preview.hide()
	sprite.play(&"idle")


func _has_line_of_sight(player: Node2D) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(global_position, player.global_position, wall_mask, [get_rid()])
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.get("collider") == player


func _get_play_bounds() -> Rect2:
	if not is_instance_valid(_bounds_source):
		var room := get_parent()
		while room != null and not room.has_method("get_play_bounds"):
			room = room.get_parent()
		_bounds_source = room if room != null else get_tree().get_first_node_in_group("play_bounds")
	if _bounds_source != null and _bounds_source.has_method("get_play_bounds"):
		return _bounds_source.get_play_bounds()
	return Rect2()
