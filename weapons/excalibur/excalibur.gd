class_name Excalibur
extends Weapon

const Combat := preload("res://weapons/excalibur/excalibur_combat.gd")
const Slash := preload("res://weapons/excalibur/excalibur_slash.gd")
const SWING_DURATION := 0.38
const IMPACT_TIME := 0.12
const IMPACT_FADE := 0.20
const GROUND_LEVEL := 5.0
const HILT_OFFSET := Vector2(3.5, -76.5)

@export var attack_cooldown := 0.42
@export var melee_damage := 1.5
@export var wave_damage := 1.2
@export var holy_wave_damage := 2.5
@export var radius := 76.0
@export var knockback_force := 480.0

var combo_step := 0
var _swing_left := 0.0
var _swing_direction := Vector2.RIGHT
var _held_tint := Color.WHITE
var _impact_origin := Vector2.ZERO


func _ready() -> void:
	super._ready()
	var glow := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	glow.tween_property(self, "_held_tint", Color(1.5, 1.25, 0.72, 1), 0.55)
	glow.tween_property(self, "_held_tint", Color(1.0, 0.92, 0.67, 1), 0.55)


func _process(delta: float) -> void:
	super._process(delta)
	var time_before_impact := SWING_DURATION - IMPACT_TIME
	var descending := _swing_left > time_before_impact
	_swing_left = maxf(0.0, _swing_left - delta)
	if descending and _swing_left <= time_before_impact:
		var wielder := get_parent().get_parent() as Node2D
		_impact_origin = wielder.global_position if wielder != null else global_position


func cancel_attack() -> void:
	_swing_left = 0.0


func get_pose_direction(facing: Vector2) -> Vector2:
	return _swing_direction if _swing_left > 0.0 else facing


func draw_held(canvas: CanvasItem, grip: Vector2, direction: Vector2) -> void:
	if data == null or data.texture == null:
		return
	var side := signf(direction.x) if absf(direction.x) > absf(direction.y) else -signf(direction.y)
	var elapsed := SWING_DURATION - _swing_left
	var drop := smoothstep(0.0, IMPACT_TIME, elapsed) * (1.0 - smoothstep(0.16, SWING_DURATION, elapsed))
	var hand := grip + Vector2(side * (1.0 + drop), 0.65 * drop)
	var angle := side * deg_to_rad(89.0) * drop
	var size := data.texture.get_size()
	var reach := (size.y * 0.5 - HILT_OFFSET.y) * data.texture_scale.y
	if elapsed > 0.0 and elapsed < IMPACT_TIME + 0.045:
		_draw_swing_trail(canvas, hand, angle, side, reach, elapsed)
	canvas.draw_set_transform(hand, angle, Vector2(side, 1.0))
	canvas.draw_texture_rect(data.texture, Rect2((HILT_OFFSET - size * 0.5) * data.texture_scale, size * data.texture_scale), false, _held_tint)
	canvas.draw_set_transform(Vector2.ZERO)
	var impact_age := elapsed - IMPACT_TIME
	if impact_age >= 0.0 and impact_age < IMPACT_FADE and canvas is Node2D:
		var actor := canvas as Node2D
		var floor_offset := Vector2(grip.x + side * (reach - 2.0), GROUND_LEVEL)
		var contact := actor.to_local(_impact_origin) + floor_offset
		_draw_ground_hit(canvas, contact, side, impact_age / IMPACT_FADE)


func _draw_swing_trail(canvas: CanvasItem, hand: Vector2, angle: float, side: float, reach: float, elapsed: float) -> void:
	var head := angle - PI * 0.5
	var tail := head - side * minf(0.67, absf(angle)) * 0.9
	if is_equal_approx(head, tail):
		return
	var fade := 1.0 - smoothstep(IMPACT_TIME * 0.8, IMPACT_TIME + 0.045, elapsed)
	canvas.draw_arc(hand, reach - 0.8, minf(tail, head), maxf(tail, head), 12, Color(0.93, 0.78, 0.53, fade * 0.74), 1.3)
	canvas.draw_arc(hand, reach - 2.6, minf(tail, head), maxf(tail, head), 10, Color(1.0, 0.92, 0.72, fade * 0.37), 0.8)


func _draw_ground_hit(canvas: CanvasItem, contact: Vector2, side: float, progress: float) -> void:
	var fade := 1.0 - smoothstep(0.12, 1.0, progress)
	var spread := 1.0 - pow(1.0 - progress, 2.0)
	canvas.draw_set_transform(contact, 0.0, Vector2(1.0, 0.26))
	canvas.draw_circle(Vector2.ZERO, 4.0 + 7.0 * spread, Color(0.23, 0.19, 0.24, fade * 0.47))
	canvas.draw_set_transform(Vector2.ZERO)
	var flash := 1.0 - smoothstep(0.06, 0.48, progress)
	var floor_point := contact + Vector2(0.0, 1.5)
	canvas.draw_line(floor_point + Vector2(-8, 0), floor_point + Vector2(8, 0), Color(0.99, 0.88, 0.64, flash * 0.85), 1.2)
	canvas.draw_line(floor_point + Vector2(side * 5.0, -1.0), floor_point + Vector2(side * 10.0, -4.0), Color(1.0, 0.93, 0.73, flash), 1.1)
	for index in range(6):
		var t := index / 5.0
		var gap := lerpf(-7.0, 13.0, t) * side
		var lift := 2.0 + 5.0 * sin(PI * t)
		var point := (contact + Vector2(gap * (0.58 + spread), -lift * sin(progress * PI * 0.90))).round()
		var size := 2.4 if index % 2 == 0 else 1.6
		var color := Color(0.84, 0.75, 0.63, fade) if index % 2 == 0 else Color(0.97, 0.87, 0.64, fade)
		canvas.draw_rect(Rect2(point, Vector2.ONE * size), color)


func _get_attack_cooldown() -> float:
	return attack_cooldown


func _perform_attack() -> Node:
	var container := SpawnUtils.get_container(self) as Node2D
	if container == null or data.projectile_scene == null:
		return null

	combo_step = combo_step % 3 + 1
	var holy := combo_step == 3
	var direction := get_launch_direction()
	var origin := global_position
	if get_parent() is Node2D and get_parent().get_parent() is Node2D:
		origin = get_parent().get_parent().global_position

	var slash := Slash.new()
	slash.radius = radius
	slash.holy = holy
	container.add_child(slash)
	slash.global_transform = Transform2D(direction.angle(), origin)
	slash.clear_projectiles()
	_strike(slash, origin, direction)

	var wave := data.projectile_scene.instantiate() as ExcaliburWave
	container.add_child(wave)
	wave.launch(origin, direction, get_attack_damage(holy_wave_damage if holy else wave_damage), holy)
	if holy:
		$ScreenShakeComponent.shake(1.7, 0.15)
	_swing_direction = direction
	_swing_left = SWING_DURATION
	return wave


func _strike(slash: Node2D, origin: Vector2, direction: Vector2) -> void:
	var space := get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = radius
	var hit_targets: Array[Node2D] = []
	for hurtbox in Combat.hurtboxes(space, shape, Transform2D(0.0, origin)):
		var target := hurtbox.get_actor()
		if target in hit_targets or not _in_front(target.global_position - origin, direction):
			continue
		var wall := Combat.wall_hit(space, origin, target.global_position)
		if not wall.is_empty() and wall.get("collider") != target:
			continue
		hit_targets.append(target)
		hurtbox.receive_hit(get_attack_damage(melee_damage), slash, direction, knockback_force, origin, false)


func _in_front(offset: Vector2, direction: Vector2) -> bool:
	return offset.is_zero_approx() or offset.normalized().dot(direction) >= cos(deg_to_rad(72.0))
