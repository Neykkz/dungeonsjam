class_name ExcaliburKnight
extends CharacterBody2D

const Motion := preload("res://entities/actor_motion.gd")
const ARMOR := preload("res://assets/npc/GuideCalm.png")
const BLADE := preload("res://weapons/excalibur/clean_blade.tres")
const WAVE_SCENE := preload("res://weapons/excalibur/excalibur_wave.tscn")
const ARMOR_REGION := Rect2(53, 28, 148, 170)
const BLADE_REACH := 20.0
const SPEED := 42.0
const SLASH_REACH := 28.0
const SPLASH_RADIUS := 35.0
const DASH_SPEED := 177.0
const DASH_DURATION := 0.21
const DASH_HALF_WIDTH := 7.5
const THRUST_REACH := 15.0
const SWEEP_ANGLES: Array[float] = [0.0]
const FAN_ANGLES: Array[float] = [-0.34, 0.0, 0.34]

enum State { CHASE, WINDUP, DASH, RECOVERY }
enum Attack { SWEEP, THRUST, SPLASH, FAN }

const WINDUP: Array[float] = [0.48, 0.62, 0.74, 0.72]
const RECOVERY: Array[float] = [0.55, 0.62, 0.72, 0.65]
const START_RANGE: Array[float] = [27.0, 46.0, 27.0, 49.0]

@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent

var movement_bounds := Rect2()
var _state := State.CHASE
var _time_left := 0.0
var _aim := Vector2.DOWN
var _side := 1.0
var _walk_phase := 0.0
var _walk_amount := 0.0
var _flash := 0.0
var _paused := false
var _attack := Attack.SWEEP
var _hit_during_dash := false
var _impact_origin := Vector2.ZERO
var _impact_left := 0.0


func _ready() -> void:
	health.damaged.connect(func(_amount: float, _left: float): _flash = 0.15)
	health.died.connect(func(): hurtbox.set_active(false))


func set_ai_paused(paused: bool) -> void:
	_paused = paused
	if paused:
		_state = State.RECOVERY
		_time_left = 0.26
		_impact_left = 0.0


func get_stun_anchor() -> Vector2:
	return Vector2(0, -33)


func _physics_process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_impact_left = maxf(_impact_left - delta, 0.0)
	var hero := get_tree().get_first_node_in_group("dungeon_hero") as Node2D
	var travel := 0.0
	if not _paused and not health.is_dead and hero != null and hero.get("hp") > 0:
		match _state:
			State.CHASE:
				var target := to_local(hero.global_position)
				_aim = target.normalized() if not target.is_zero_approx() else Vector2.DOWN
				if absf(_aim.x) > 0.1:
					_side = signf(_aim.x)
				if target.length() <= START_RANGE[_attack]:
					_time_left = WINDUP[_attack]
					_state = State.WINDUP
				else:
					travel = Motion.move(self, _aim * SPEED * delta, movement_bounds)
			State.WINDUP:
				_time_left -= delta
				if _time_left <= 0.0:
					_strike(hero)
			State.DASH:
				_dash(hero, delta)
			State.RECOVERY:
				_time_left -= delta
				if _time_left <= 0.0:
					_attack = wrapi(_attack + 1, Attack.SWEEP, Attack.FAN + 1) as Attack
					_state = State.CHASE
	_walk_phase = fposmod(_walk_phase + travel * 0.53, TAU)
	_walk_amount = move_toward(_walk_amount, minf(travel / maxf(SPEED * delta, 0.01), 1.0), 9.0 * delta)
	queue_redraw()


func _strike(hero: Node2D) -> void:
	GameAudio.play_cue(&"swing")
	_impact_origin = global_position
	_impact_left = 0.28
	_state = State.RECOVERY
	_time_left = RECOVERY[_attack]
	match _attack:
		Attack.SWEEP:
			Motion.move(self, _aim * 3.0, movement_bounds)
			_impact_origin = global_position
			_launch_waves()
			var target := to_local(hero.global_position)
			if target.length() <= SLASH_REACH and target.dot(_aim) >= target.length() * 0.55:
				_hit_hero(hero, 1)
		Attack.THRUST:
			_state = State.DASH
			_time_left = DASH_DURATION
			_hit_during_dash = false
		Attack.SPLASH:
			$ScreenShakeComponent.shake(1.5, 0.14)
			if to_local(hero.global_position).length() <= SPLASH_RADIUS:
				_hit_hero(hero, 1)
		Attack.FAN:
			$ScreenShakeComponent.shake(1.7, 0.15)
			_launch_waves()


func _dash(hero: Node2D, delta: float) -> void:
	var start := position
	var target := to_local(hero.global_position)
	var travel := Motion.move(self, _aim * DASH_SPEED * minf(_time_left, delta), movement_bounds)
	var forward := target.dot(_aim)
	var lateral := absf(target.cross(_aim))
	if not _hit_during_dash and forward >= -3.0 and forward <= travel + THRUST_REACH and lateral <= DASH_HALF_WIDTH:
		_hit_during_dash = _hit_hero(hero, 1)
	_time_left -= delta
	if _time_left <= 0.0 or position.is_equal_approx(start):
		_state = State.RECOVERY
		_time_left = RECOVERY[_attack]


func _hit_hero(hero: Node2D, damage: int) -> bool:
	if global_position.is_equal_approx(hero.global_position):
		hero.call("take_damage", damage)
		return true
	var ray := PhysicsRayQueryParameters2D.create(global_position, hero.global_position, collision_mask & 18, [get_rid()])
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		return false
	hero.call("take_damage", damage)
	return true


func _launch_waves() -> void:
	var container := SpawnUtils.get_container(self) as Node2D
	if container == null:
		return
	var fan := _attack == Attack.FAN
	var direction := global_transform.basis_xform(_aim).normalized()
	var pose := Transform2D(direction.angle(), global_position)
	ExcaliburSlash.spawn(container, pose, SLASH_REACH * global_transform.x.length(), fan, true)
	var angles := FAN_ANGLES if fan else SWEEP_ANGLES
	for offset: float in angles:
		var wave := WAVE_SCENE.instantiate() as ExcaliburWave
		if fan:
			wave.width = 35.0
			wave.speed = 525.0
		container.add_child(wave)
		wave.launch(global_position, direction.rotated(offset), 2.0 if fan else 1.0, fan, true)


func _draw() -> void:
	var step := sin(_walk_phase) * _walk_amount
	var bob := -absf(step) * 1.2
	var grip := Vector2(_side * 6.0, -9.0 + bob)
	var tilt := _side * 0.18
	var lean := step * 0.06
	var squash := Vector2.ONE
	var swing_elapsed := -1.0
	if _state == State.WINDUP:
		var coil := smoothstep(0.0, 1.0, 1.0 - _time_left / WINDUP[_attack])
		_draw_warning(coil)
		swing_elapsed = Excalibur.IMPACT_TIME - _time_left
		var release := smoothstep(0.0, Excalibur.IMPACT_TIME, swing_elapsed)
		lean = _side * lerpf(-0.12, 0.16, release) * coil
		tilt = _side * lerpf(-0.64 * coil, deg_to_rad(89.0), release)
		grip -= _aim * 2.4 * coil * (1.0 - release)
		if _attack == Attack.SPLASH:
			bob -= 1.7 * coil * (1.0 - release)
			grip.y -= 6.0 * coil * (1.0 - release)
			tilt = _side * lerpf(-0.27 * coil, deg_to_rad(89.0), release)
		elif _attack == Attack.THRUST:
			squash = Vector2(1.0 + 0.08 * coil, 1.0 - 0.13 * coil)
			tilt = lerp_angle(tilt, _aim.angle() + PI * 0.5, coil)
			grip -= _aim * 3.0 * coil
		elif _attack == Attack.FAN:
			grip.y -= 3.4 * coil * (1.0 - release)
			tilt = _side * lerpf(-0.92 * coil, deg_to_rad(89.0), release)
	elif _state == State.DASH:
		var progress := 1.0 - _time_left / DASH_DURATION
		tilt = _aim.angle() + PI * 0.5
		lean = _side * 0.31
		squash = Vector2(1.08, 0.88)
		grip += _aim * 5.0
		var trail := -_aim * (6.0 + 10.0 * progress)
		draw_line(grip + trail, grip - _aim * 2.0, Color(1.0, 0.80, 0.43, 0.65), 1.0)
	elif _state == State.RECOVERY and not _paused:
		var elapsed := RECOVERY[_attack] - _time_left
		swing_elapsed = Excalibur.IMPACT_TIME + elapsed
		var swing := 1.0 - smoothstep(0.03, 0.29, elapsed)
		lean = _side * 0.16 * swing
		grip += _aim * 2.5 * swing
		tilt = _side * lerpf(0.18, deg_to_rad(89.0), swing)
		if _attack == Attack.THRUST:
			tilt = lerp_angle(_aim.angle() + PI * 0.5, _side * 0.18, 1.0 - swing)
			lean = _side * 0.31 * swing
			grip += _aim * 3.0 * swing
		elif _attack == Attack.SPLASH:
			squash = Vector2(1.0 + 0.10 * swing, 1.0 - 0.15 * swing)

	_draw_armor(step, bob, lean, squash)
	if _attack != Attack.THRUST and swing_elapsed > 0.0 and swing_elapsed < Excalibur.IMPACT_TIME + 0.045:
		Excalibur.draw_swing_trail(self, grip, tilt, _side, BLADE_REACH, swing_elapsed)
	draw_set_transform(grip, tilt)
	draw_texture_rect(BLADE, Rect2(-4.0, -BLADE_REACH, 8, 23), false)
	draw_set_transform(Vector2.ZERO)
	_draw_contact(grip)


func _draw_warning(coil: float) -> void:
	var warm := Color(0.98, 0.62, 0.32, 0.35 + 0.55 * coil)
	var heading := _aim.angle()
	match _attack:
		Attack.SWEEP:
			draw_arc(Vector2.ZERO, SLASH_REACH, heading - 0.98, heading + 0.98, 20, warm, 1.0)
		Attack.THRUST:
			var end := _aim * (DASH_SPEED * DASH_DURATION + THRUST_REACH)
			var edge := _aim.orthogonal() * DASH_HALF_WIDTH
			draw_colored_polygon(PackedVector2Array([-edge, end - edge, end + edge, edge]), Color(warm, warm.a * 0.19))
			draw_line(-edge, end - edge, warm, 1.0)
			draw_line(edge, end + edge, warm, 1.0)
		Attack.SPLASH:
			draw_circle(Vector2.ZERO, SPLASH_RADIUS, Color(warm, warm.a * 0.18))
			draw_arc(Vector2.ZERO, SPLASH_RADIUS, 0.0, TAU, 48, warm, 1.0)
			draw_arc(Vector2.ZERO, SPLASH_RADIUS - 2.0, -PI * 0.5, -PI * 0.5 + maxf(coil, 0.01) * TAU, 48, Color("#ffe9a3"), 1.0)
		Attack.FAN:
			for offset: float in FAN_ANGLES:
				var ray := _aim.rotated(offset)
				draw_line(ray * 9.0, ray * (35.0 + coil * 14.0), Color(1.0, 0.81, 0.38, warm.a), 1.15)


func _draw_armor(step: float, bob: float, lean: float, squash: Vector2) -> void:
	draw_set_transform(Vector2(0, 1), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 9, Color("#1311208c"))
	draw_set_transform(Vector2(0, bob), lean, Vector2(_side, 1) * squash)
	var tint := Color.WHITE.lerp(Color("#fff1c8") * 1.4, _flash / 0.15)
	tint.a = 1.0
	var legs_height := 37.0
	var torso_height := ARMOR_REGION.size.y - legs_height
	draw_texture_rect_region(ARMOR, Rect2(-10.5, -25.0, 21.0, 19.6), Rect2(ARMOR_REGION.position, Vector2(ARMOR_REGION.size.x, torso_height)), tint)
	for foot in range(2):
		var half_width := ARMOR_REGION.size.x * 0.5
		var lift := maxf(0.0, step if foot == 0 else -step) * 1.25
		var region := Rect2(ARMOR_REGION.position + Vector2(half_width * foot, torso_height), Vector2(half_width, legs_height))
		draw_texture_rect_region(ARMOR, Rect2(-10.5 + 10.5 * foot, -5.4, 10.5, 5.4 - lift), region, tint)
	draw_set_transform(Vector2.ZERO)


func _draw_contact(grip: Vector2) -> void:
	if _impact_left <= 0.0 or _attack == Attack.THRUST:
		return
	var age := 0.28 - _impact_left
	if _attack == Attack.SPLASH:
		var center := to_local(_impact_origin)
		var progress := smoothstep(0.0, 0.19, age)
		var alpha := 1.0 - smoothstep(0.04, 0.28, age)
		draw_arc(center, lerpf(7.0, SPLASH_RADIUS, progress), 0.0, TAU, 48, Color(1.0, 0.76, 0.39, alpha), 2.1)
		for index in range(12):
			var ray := Vector2.from_angle(TAU * index / 12.0)
			var spark := center + ray * (9.0 + 28.0 * progress)
			draw_line(spark, spark + ray * 3.0, Color(1.0, 0.90, 0.61, alpha), 1.25)
	if age < Excalibur.IMPACT_FADE:
		var contact := to_local(_impact_origin) + Vector2(grip.x + _side * (BLADE_REACH - 2.0), Excalibur.GROUND_LEVEL)
		Excalibur.draw_ground_hit(self, contact, _side, age / Excalibur.IMPACT_FADE)
