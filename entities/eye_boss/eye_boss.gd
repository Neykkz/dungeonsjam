class_name EyeBoss
extends CharacterBody2D

enum State { IDLE, WINDUP, ACTIVE, RECOVERY }
enum Attack { FIST, CHARGE, SUMMON, THROW_HAND }

const Hero := preload("res://entities/hero/hero.gd")
const DungeonRoom := preload("res://locations/dungeon_room.gd")
const SPRITE := preload("res://assets/enemies/eye_boss/boss_eye.png")
const EYE_SCENE := preload("res://entities/eye_boss/summoned_eye.tscn")
const BODY_TOP := Rect2(36, 20, 169, 140)
const BODY_BOTTOM := Rect2(73, 160, 95, 16)
const LEFT_HAND := Rect2(37, 162, 37, 30)
const RIGHT_HAND := Rect2(153, 175, 47, 31)
const ART_SCALE := 0.31
const PUNCH_RANGE := 35.0
const PUNCH_RADIUS := 14.0
const PUNCH_IMPACT := 0.16
const DASH_SPEED := 212.0
const DASH_DURATION := 0.49
const RETREAT_DURATION := 0.32
const DASH_HIT_RADIUS := 17.0
const SUMMON_COUNT := 5
const MINION_COUNT := 3
const THROW_DURATION := 0.92
const THROW_RADIUS := 10.0
const THROW_ARC := 21.0
const THROW_ORIGIN := Vector2(23, -5)
const WINDUPS: Array[float] = [0.47, 0.74, 0.83, 0.60]
const RECOVERY_TIME := 0.86

@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var shake: ScreenShakeComponent = $ScreenShakeComponent
@onready var eyes: Node2D = $Eyes

var movement_bounds := DungeonRoom.FLOOR.grow(-13.0)
var state := State.IDLE
var attack := Attack.SUMMON
var elapsed := 0.0
var _random := RandomNumberGenerator.new()
var _last_attack := -1
var _aim := Vector2.DOWN
var _retreating := false
var _punch_offset := Vector2.ZERO
var _body_facing := -1.0
var _paused := false
var _flash := 0.0
var _hover := 0.0
var _enraged := false
var _has_thrown := false
var _throw_offset := Vector2.ZERO
var _throw_hit := false


func _ready() -> void:
	_random.randomize()
	# Projectiles and minions keep their position when the boss moves.
	eyes.top_level = true
	eyes.global_transform = global_transform
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_defeated)


func take_damage(amount: float, _impulse := Vector2.ZERO, source: Node = null) -> void:
	hurtbox.receive_hit(amount, source)


func set_ai_paused(paused: bool) -> void:
	_paused = paused
	if paused:
		_enter(State.RECOVERY)


func get_stun_anchor() -> Vector2:
	return Vector2(0, -48)


func _physics_process(delta: float) -> void:
	if health.is_dead:
		return
	_flash = maxf(0.0, _flash - delta)
	_hover = fposmod(_hover + delta * 4.3, TAU)
	var hero := get_tree().get_first_node_in_group(&"dungeon_hero") as Hero
	if not _paused and is_instance_valid(hero) and hero.hp > 0:
		var previous := elapsed
		elapsed += delta
		match state:
			State.IDLE:
				if elapsed >= 0.48:
					_choose_attack(hero)
			State.WINDUP:
				if elapsed >= WINDUPS[attack]:
					_begin_attack(hero)
			State.ACTIVE:
				_update_attack(hero, previous, delta)
			State.RECOVERY:
				if elapsed >= RECOVERY_TIME:
					_enter(State.IDLE)
	queue_redraw()


func _choose_attack(hero: Hero) -> void:
	var offset := to_local(hero.global_position)
	attack = _pick_attack(offset)
	_last_attack = attack
	if attack == Attack.FIST:
		_aim = offset.normalized() if not offset.is_zero_approx() else Vector2.DOWN
		_punch_offset = _aim * clampf(offset.length(), 11.0, PUNCH_RANGE)
	elif attack == Attack.THROW_HAND:
		var reach := (offset - THROW_ORIGIN).limit_length(108.0)
		_throw_offset = reach if reach.length() > 10.0 else Vector2.LEFT * 32.0
		_throw_hit = false
		_has_thrown = true
	if absf(offset.x) > 3.0:
		_body_facing = signf(offset.x)
	_enter(State.WINDUP)


func _pick_attack(offset: Vector2) -> Attack:
	if not _enraged:
		if _last_attack < 0:
			return Attack.SUMMON
		if not _has_thrown:
			return Attack.THROW_HAND
	var distance := offset.length()
	var close := distance <= PUNCH_RANGE
	var in_charge_range := distance <= DASH_SPEED * (DASH_DURATION - 0.06) + DASH_HIT_RADIUS
	var towards := offset.normalized()
	var charge_end := (position + offset).clamp(movement_bounds.position, movement_bounds.end)
	var run_up := (charge_end - position).dot(towards)
	var weights := PackedFloat32Array([8.0 if close else 0.0, 6.0, 2.0, 0.0 if _enraged else 3.5])
	if close:
		weights[Attack.CHARGE] = 2.3
		weights[Attack.SUMMON] = 1.1
	elif not in_charge_range or run_up < 20.0:
		weights[Attack.CHARGE] = 0.8
		weights[Attack.SUMMON] = 6.0
	var active_eyes := _active_eye_count()
	if _enraged and active_eyes >= MINION_COUNT:
		weights[Attack.SUMMON] = 0.0
	elif active_eyes > 0:
		weights[Attack.SUMMON] *= 0.25
	if _last_attack >= 0:
		weights[_last_attack] *= 0.65
	return _random.rand_weighted(weights) as Attack


func _begin_attack(hero: Hero) -> void:
	_enter(State.ACTIVE)
	match attack:
		Attack.CHARGE:
			var offset := to_local(hero.global_position)
			_aim = offset.normalized() if not offset.is_zero_approx() else Vector2.DOWN
			if absf(_aim.x) > 0.1:
				_body_facing = signf(_aim.x)
			_retreating = false
			if offset.length() <= PUNCH_RANGE:
				var retreat := _retreat_direction(_aim)
				if not retreat.is_zero_approx():
					_aim = retreat
					_retreating = true
			GameAudio.play_cue(&"swing")
		Attack.SUMMON:
			_summon(hero)
			GameAudio.play_cue(&"swing")
		Attack.THROW_HAND:
			GameAudio.play_cue(&"swing")


func _retreat_direction(towards_hero: Vector2) -> Vector2:
	var away := -towards_hero
	var side := away.orthogonal()
	var best := Vector2.ZERO
	var best_space := 23.0
	for direction: Vector2 in [away, (away + side).normalized(), (away - side).normalized(), side, -side]:
		var end := (position + direction * 64.0).clamp(movement_bounds.position, movement_bounds.end)
		var space := (end - position).dot(direction)
		if space > best_space + 0.01:
			best_space = space
			best = direction
	return best


func _update_attack(hero: Hero, previous: float, delta: float) -> void:
	match attack:
		Attack.FIST:
			if previous < PUNCH_IMPACT and elapsed >= PUNCH_IMPACT:
				shake.shake(2.0, 0.14)
				if to_local(hero.global_position).distance_squared_to(_punch_offset) <= PUNCH_RADIUS * PUNCH_RADIUS:
					hero.take_damage(2)
				else:
					GameAudio.play_cue(&"hit")
			if elapsed >= 0.48:
				_enter(State.RECOVERY)
		Attack.CHARGE:
			_charge(hero, delta)
		Attack.SUMMON:
			if elapsed >= 0.40:
				_enter(State.RECOVERY)
		Attack.THROW_HAND:
			var start := _throw_position(previous / THROW_DURATION)
			var end := _throw_position(elapsed / THROW_DURATION)
			var hero_position := to_local(hero.global_position)
			var nearest := end if start.is_equal_approx(end) else Geometry2D.get_closest_point_to_segment(hero_position, start, end)
			if not _throw_hit and nearest.distance_squared_to(hero_position) <= THROW_RADIUS * THROW_RADIUS:
				_throw_hit = true
				hero.take_damage(1)
			if elapsed >= THROW_DURATION:
				_enter(State.RECOVERY)


func _charge(hero: Hero, delta: float) -> void:
	var before := global_position
	var speed := DASH_SPEED * lerpf(0.62, 1.0, smoothstep(0.0, 0.15, elapsed))
	var destination := position + _aim * speed * delta
	var motion := destination.clamp(movement_bounds.position, movement_bounds.end) - position
	var collision := move_and_collide(global_transform.basis_xform(motion))
	var dash_duration := RETREAT_DURATION if _retreating else DASH_DURATION
	if _retreating:
		if collision != null or motion.is_zero_approx() or elapsed >= dash_duration:
			_enter(State.RECOVERY)
		return
	var nearest := before
	if not before.is_equal_approx(global_position):
		nearest = Geometry2D.get_closest_point_to_segment(hero.global_position, before, global_position)
	var reach := DASH_HIT_RADIUS * global_transform.x.length()
	if nearest.distance_squared_to(hero.global_position) <= reach * reach:
		hero.take_damage(2)
		_enter(State.RECOVERY)
	elif collision != null or motion.is_zero_approx() or elapsed >= dash_duration:
		_enter(State.RECOVERY)


func _summon(hero: Hero) -> void:
	var first_slot := _active_eye_count() if _enraged else 0
	var count := maxi(0, MINION_COUNT - first_slot) if _enraged else SUMMON_COUNT
	var bounds := _eye_bounds()
	for index in count:
		var slot := first_slot + index
		var angle := TAU * slot / SUMMON_COUNT - PI / 2.0
		var eye := EYE_SCENE.instantiate() as SummonedEye
		eyes.add_child(eye)
		var point := eyes.to_local(global_position) + Vector2.from_angle(angle) * 27.0
		eye.position = point.clamp(bounds.position, bounds.end)
		if _enraged:
			eye.become_minion(hero, bounds, slot)
		else:
			eye.prepare(hero, 0.32 + index * 0.11)


func _active_eye_count() -> int:
	var count := 0
	for eye in eyes.get_children():
		if not eye.is_queued_for_deletion():
			count += 1
	return count


func _eye_bounds() -> Rect2:
	var encounter := get_parent() as Node2D
	var corner := eyes.to_local(encounter.to_global(movement_bounds.position))
	return Rect2(corner, eyes.to_local(encounter.to_global(movement_bounds.end)) - corner)


func _throw_position(progress: float) -> Vector2:
	progress = clampf(progress, 0.0, 1.0)
	var along := _throw_offset * sin(PI * progress)
	var arc := _throw_offset.normalized().orthogonal() * THROW_ARC * sin(TAU * progress)
	var destination := position + THROW_ORIGIN + along + arc
	var bounds := movement_bounds.grow(8.0).expand(position + THROW_ORIGIN)
	return destination.clamp(bounds.position, bounds.end) - position


func _enter(next: State) -> void:
	state = next
	elapsed = 0.0


func _on_damaged(_amount: float, remaining: float) -> void:
	_flash = 0.14
	if not _enraged and remaining > 0.0 and remaining <= health.max_health * 0.5:
		_enraged = true
		_raise_eye_minions.call_deferred()


func _raise_eye_minions() -> void:
	var hero := get_tree().get_first_node_in_group(&"dungeon_hero") as Hero
	if health.is_dead or not is_instance_valid(hero) or hero.hp <= 0:
		return
	var bounds := _eye_bounds()
	var slot := 0
	for eye: SummonedEye in eyes.get_children():
		if not eye.is_queued_for_deletion():
			eye.become_minion(hero, bounds, slot)
			slot += 1
	_summon(hero)


func _on_defeated() -> void:
	hurtbox.set_active(false)
	for eye in eyes.get_children():
		eye.queue_free()


func _draw() -> void:
	var bob := sin(_hover) * 1.7
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, 21.0, Color("#28132d80"))
	draw_set_transform(Vector2.ZERO)
	var tint := Color.WHITE.lerp(Color("#ffb7ad"), _flash / 0.14)
	var windup := smoothstep(0.0, WINDUPS[attack], elapsed) if state == State.WINDUP else 0.0
	var lift := 0.0
	if attack == Attack.SUMMON:
		lift = windup if state == State.WINDUP else (1.0 - smoothstep(0.14, 0.40, elapsed) if state == State.ACTIVE else 0.0)
	var tilt := -_aim.x * 0.17 if state == State.ACTIVE and attack == Attack.CHARGE else 0.0
	draw_set_transform(Vector2(0.0, bob), tilt, Vector2(-_body_facing, 1.0))
	draw_texture_rect_region(SPRITE, Rect2(Vector2(-26, -48), BODY_TOP.size * ART_SCALE), BODY_TOP, tint)
	draw_texture_rect_region(SPRITE, Rect2(Vector2(-26, -48) + Vector2(37, 140) * ART_SCALE, BODY_BOTTOM.size * ART_SCALE), BODY_BOTTOM, tint)
	draw_set_transform(Vector2.ZERO)
	if attack == Attack.THROW_HAND and state == State.WINDUP:
		var trajectory := PackedVector2Array()
		for index in range(17):
			trajectory.append(_throw_position(float(index) / 16.0))
		draw_polyline(trajectory, Color(1.0, 0.49, 0.31, 0.25 + windup * 0.35), 1.0, true)
	for side: int in [-1, 1]:
		var hand := Vector2(side * 23.0, -5.0 + bob - lift * 27.0)
		var clenched := 0.0
		var hand_rotation := 0.0
		if attack == Attack.FIST and side < 0:
			if state == State.WINDUP:
				clenched = windup
				hand += Vector2(side * 5.0, -13.0) * windup
				hand_rotation = -0.7 * windup
			elif state == State.ACTIVE:
				var progress := smoothstep(0.0, PUNCH_IMPACT, elapsed)
				var recoil := smoothstep(PUNCH_IMPACT + 0.05, 0.48, elapsed)
				hand = (hand + Vector2(side * 5.0, -13.0)).lerp(_punch_offset, progress).lerp(hand, recoil)
				clenched = 1.0 - recoil
				hand_rotation = lerpf(-0.7, 1.1, progress) * (1.0 - recoil)
		elif attack == Attack.THROW_HAND and side > 0:
			if state == State.WINDUP:
				hand = hand.lerp(THROW_ORIGIN, windup)
				clenched = windup
			elif state == State.ACTIVE:
				var flight := clampf(elapsed / THROW_DURATION, 0.0, 1.0)
				hand = _throw_position(flight)
				hand_rotation = TAU * 2.0 * flight
		var region := LEFT_HAND if side < 0 else RIGHT_HAND
		var size := region.size * 0.45 * Vector2(1.0 - clenched * 0.22, 1.0 + clenched * 0.16)
		draw_set_transform(hand, hand_rotation)
		draw_texture_rect_region(SPRITE, Rect2(-size * 0.5, size), region, tint)
		draw_set_transform(Vector2.ZERO)
