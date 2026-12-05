class_name SummonedEye
extends EnemyProjectile

const Hero := preload("res://entities/hero/hero.gd")
const TEXTURE := preload("res://assets/enemies/eye_boss/summoned_eye.png")
const REGION := Rect2(89, 75, 73, 56)
const SIZE := Vector2(17, 13)
const ORBIT_RADIUS := 28.0
const ORBIT_SPEED := 53.0
const WINDUP := 0.35
const LUNGE_TIME := 0.28
const LUNGE_RANGE := 40.0
const LUNGE_SPEED := 148.0
const HIT_RADIUS := 8.0

enum MinionState { ORBIT, WINDUP, LUNGE }

@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var health_bar: Node2D = $HealthBar

var _target: Hero
var _windup_left := 0.0
var _flying := false
var _minion := false
var _bounds := Rect2()
var _orbit_angle := 0.0
var _orbit_turn := 1.0
var _minion_state := MinionState.ORBIT
var _phase_left := 0.0
var _lunge_target := Vector2.ZERO
var _hit_hero := false


func _ready() -> void:
	super._ready()
	hurtbox.set_active(false)
	health_bar.hide()


func prepare(target: Hero, delay: float) -> void:
	_target = target
	_windup_left = delay


func become_minion(target: Hero, bounds: Rect2, slot: int) -> void:
	if _minion:
		return
	_target = target
	_bounds = bounds
	_orbit_angle = TAU * float(slot) / 5.0
	_orbit_turn = 1.0 if slot % 2 == 0 else -1.0
	_phase_left = 0.9 + slot * 0.22
	_minion = true
	add_to_group(&"enemies")
	remove_from_group(&"hostile_projectile")
	hurtbox.set_active(true)
	health_bar.show()


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if _minion:
		_update_minion(delta)
		return
	if not _flying:
		if not is_instance_valid(_target) or _target.hp <= 0:
			queue_free()
			return
		var aim := global_position.direction_to(_target.global_position)
		direction = aim
		_windup_left -= delta
		if _windup_left <= 0.0:
			_start_flight(aim)
			_flying = true
		queue_redraw()
		return
	super._physics_process(delta)


func _update_minion(delta: float) -> void:
	if not is_instance_valid(_target) or _target.hp <= 0:
		return
	var parent := get_parent() as Node2D
	var target := parent.to_local(_target.global_position)
	_phase_left -= delta
	match _minion_state:
		MinionState.ORBIT:
			_orbit_angle += delta * 2.2 * _orbit_turn
			var orbit_point := target + Vector2.from_angle(_orbit_angle) * ORBIT_RADIUS
			var destination := orbit_point.clamp(_bounds.position, _bounds.end)
			position = position.move_toward(destination, ORBIT_SPEED * delta)
			if _phase_left <= 0.0 and position.distance_to(target) <= LUNGE_RANGE:
				_minion_state = MinionState.WINDUP
				_phase_left = WINDUP
				_lunge_target = target.clamp(_bounds.position, _bounds.end)
		MinionState.WINDUP:
			if _phase_left <= 0.0:
				_minion_state = MinionState.LUNGE
				_phase_left = LUNGE_TIME
				_hit_hero = false
				GameAudio.play_cue(&"swing", -9.0)
		MinionState.LUNGE:
			var previous := position
			position = position.move_toward(_lunge_target, LUNGE_SPEED * delta)
			var nearest := previous
			if previous != position:
				nearest = Geometry2D.get_closest_point_to_segment(target, previous, position)
			if not _hit_hero and nearest.distance_squared_to(target) <= HIT_RADIUS * HIT_RADIUS:
				_hit_hero = true
				_target.take_damage(damage)
			if _phase_left <= 0.0 or position.is_equal_approx(_lunge_target):
				_minion_state = MinionState.ORBIT
				_phase_left = 1.25
				_orbit_turn *= -1.0
	direction = position.direction_to(target)
	queue_redraw()


func _flight_speed() -> float:
	var acceleration := lerpf(0.38, 1.0, smoothstep(0.0, 0.24, elapsed))
	return speed * acceleration * global_transform.x.length()


func _draw() -> void:
	if _minion:
		_draw_minion()
		return
	var size := SIZE * (1.0 if _flying else 0.85 + 0.12 * sin(_windup_left * 22.0))
	if direction.x > 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect_region(TEXTURE, Rect2(-size * 0.5, size), REGION)


func _draw_minion() -> void:
	var bob := sin(_orbit_angle * 2.0) * 2.0
	var tint := Color.WHITE
	if _minion_state == MinionState.WINDUP:
		var charge := 1.0 - clampf(_phase_left / WINDUP, 0.0, 1.0)
		draw_line(Vector2.ZERO, _lunge_target - position, Color(1.0, 0.49, 0.31, 0.25 + charge * 0.45), 0.8)
		tint = tint.lerp(Color("#ff8266"), charge)
	elif _minion_state == MinionState.LUNGE:
		bob = 0.0
		tint = Color("#ffd1a5")
	var flip := -1.0 if direction.x > 0.0 else 1.0
	draw_set_transform(Vector2(0, bob), sin(_orbit_angle) * 0.20, Vector2(flip, 1.0))
	draw_texture_rect_region(TEXTURE, Rect2(-SIZE * 0.5, SIZE), REGION, tint)
	draw_set_transform(Vector2.ZERO)
