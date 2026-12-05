@tool
extends CharacterBody2D

signal health_changed(current_hp: int)

const Motion := preload("res://entities/actor_motion.gd")
const STUN_STARS := preload("res://components/stun_stars.gd")
const GetUpPose := preload("res://entities/hero/shop_getup_pose.gd")
const Skills := preload("res://entities/hero/hero_skills.gd")
const SHOP_LANDING_ANGLE := -PI * 0.5
const SHOP_STUN_DURATION := 1.15
const GETUP_PRONE_DURATION := 0.224
const GETUP_RISE_DURATION := 1.316
const GETUP_LIMB_SCALE := 0.4165
const SPEED := 80.0
const DASH_SPEED := 270.0
const DASH_DURATION := 0.08
const GUARD_DURATION := 1.5
const RAGE_DURATION := 3.0
const RAGE_RECOVERY_RATE := 1.5
const MOVEMENT_KEY_DIRECTIONS := {
	&"move_left": Vector2.LEFT,
	&"move_right": Vector2.RIGHT,
	&"move_up": Vector2.UP,
	&"move_down": Vector2.DOWN,
}
const PLAYER_MAX_HP := preload("res://autoload/game_state.gd").MAX_HEALTH
const PLAYER_HURT_TIME := 0.65
const FROST_DURATION := 5.0
const FREEZE_DURATION := 2.0
const FROST_SPEED_FACTOR := 0.65
const WEB_SPEED_FACTOR := 0.49
const ICE_TINT := Color("#549cff")
const SHIELD_ID: StringName = &"shield"
const HERO_FRONT := preload("res://assets/hero/Hero0.png")
const HERO_BACK := preload("res://assets/hero/Hero0back.png")
const HERO_SIDE := preload("res://assets/hero/Hero0side.png")
const HERO_REGION := Rect2(80, 62, 96, 144)
const HERO_HEIGHT := 16.5

@export var movement_bounds := Rect2()

@onready var weapon_holder: WeaponHolder = $WeaponHolder

var hp := PLAYER_MAX_HP
var player_hurt_timer := 0.0
var facing := Vector2.RIGHT
var movement_intent := Vector2.ZERO
var hero_step_phase := 0.0
var hero_walk_amount := 0.0
var _frost_hits := 0
var _frost_left := 0.0
var _freeze_left := 0.0
var _web_slow_left := 0.0
var _getup_progress := -1.0
var _skill_cooldowns: Array[float] = [0.0, 0.0, 0.0]
var _dash_left := 0.0
var _dash_direction := Vector2.ZERO
var _guard_left := 0.0
var _rage_left := 0.0


func _ready() -> void:
	if not Engine.is_editor_hint():
		hp = GameState.player_health
		GameState.weapon_changed.connect(_on_weapon_changed)
		_on_weapon_changed(GameState.equipped_weapon_id)


func _on_weapon_changed(_weapon_id: StringName) -> void:
	weapon_holder.visible = hp > 0 and weapon_holder.has_weapon()
	queue_redraw()


func get_attack_charge() -> float:
	if Engine.is_editor_hint() or hp == 0:
		return 0.0
	return weapon_holder.get_attack_charge()


func get_skill_cooldown(index: int) -> float:
	return _skill_cooldowns[index]


func get_weapon_cooldown_rate() -> float:
	return RAGE_RECOVERY_RATE if _rage_left > 0.0 else 1.0


func get_weapon_damage_bonus() -> float:
	return 1.0 if _rage_left > 0.0 else 0.0


func _activate_skill(index: int) -> void:
	if not GameState.has_skill(index) or _skill_cooldowns[index] > 0.0:
		return
	match index:
		Skills.Skill.DASH:
			var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
			_dash_direction = direction.normalized() if direction != Vector2.ZERO else facing
			_dash_left = DASH_DURATION
		Skills.Skill.GUARD:
			_guard_left = GUARD_DURATION
		Skills.Skill.RAGE:
			_rage_left = RAGE_DURATION
	_skill_cooldowns[index] = Skills.COOLDOWNS[index]
	queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or hp == 0:
		return
	GameState.tick_potion_effects(delta)
	var rage_time := minf(delta, _rage_left)
	for index in _skill_cooldowns.size():
		var recovery := delta
		if index != Skills.Skill.RAGE:
			recovery += rage_time * (RAGE_RECOVERY_RATE - 1.0)
		_skill_cooldowns[index] = maxf(0.0, _skill_cooldowns[index] - recovery)
	_rage_left = maxf(0.0, _rage_left - delta)
	_guard_left = maxf(0.0, _guard_left - delta)
	player_hurt_timer = maxf(0.0, player_hurt_timer - delta)
	_web_slow_left = maxf(0.0, _web_slow_left - delta)
	if _freeze_left > 0.0:
		movement_intent = Vector2.ZERO
		velocity = Vector2.ZERO
		weapon_holder.update_runup(Vector2.ZERO, delta)
		_freeze_left = maxf(0.0, _freeze_left - delta)
		if is_zero_approx(_freeze_left):
			_freeze_left = 0.0
			_frost_hits = 0
		queue_redraw()
		return

	_frost_left = maxf(0.0, _frost_left - delta)
	if _frost_left <= 0.0:
		_frost_hits = 0
	var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if direction != Vector2.ZERO:
		facing = direction.normalized()
		weapon_holder.set_aim(facing)
	var speed_factor := FROST_SPEED_FACTOR if _frost_hits > 0 else 1.0
	if _web_slow_left > 0.0:
		speed_factor = minf(speed_factor, WEB_SPEED_FACTOR)
	var motion := direction * SPEED * speed_factor * GameState.speed_multiplier * delta
	if _dash_left > 0.0:
		direction = _dash_direction
		facing = direction
		weapon_holder.set_aim(facing)
		motion = _dash_direction * DASH_SPEED * minf(delta, _dash_left)
		_dash_left = maxf(0.0, _dash_left - delta)
	movement_intent = direction
	var previous_position := global_position
	var distance := Motion.move(self, motion, movement_bounds)
	weapon_holder.update_runup(direction if distance > 0.01 else Vector2.ZERO, delta)
	velocity = (global_position - previous_position) / delta
	hero_step_phase = fposmod(hero_step_phase + distance * TAU / 27.0, TAU)
	hero_walk_amount = move_toward(hero_walk_amount, 1.0 if distance > 0.01 else 0.0, delta * 12.0)
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not (event is InputEventKey) or event.echo:
		return
	if hp == 0:
		return
	for index in Skills.ACTIONS.size():
		if event.is_action_pressed(Skills.ACTIONS[index]):
			if _freeze_left <= 0.0:
				_activate_skill(index)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("use_potion"):
		if GameState.consume_potion():
			hp = GameState.player_health
			health_changed.emit(hp)
			get_viewport().set_input_as_handled()
		return
	if _freeze_left > 0.0:
		return
	for action: StringName in MOVEMENT_KEY_DIRECTIONS:
		if event.is_action_pressed(action):
			weapon_holder.retarget_attack(MOVEMENT_KEY_DIRECTIONS[action])
			return
	if not event.is_action(&"attack"):
		return
	if not event.pressed:
		weapon_holder.release_attack()
		return
	weapon_holder.attack(facing)


func apply_web_slow(duration: float) -> void:
	if hp > 0:
		_web_slow_left = maxf(_web_slow_left, duration)


func receive_frost_hit(damage: int) -> void:
	if hp <= 0 or _block_hit():
		return
	var has_shield := weapon_holder.get_weapon_id() == SHIELD_ID
	if not has_shield or _freeze_left > 0.0:
		take_damage(damage)
	if hp <= 0 or _freeze_left > 0.0:
		return

	_frost_hits += 1
	_frost_left = FROST_DURATION
	var freeze_threshold := 3 if has_shield else 2
	if _frost_hits >= freeze_threshold:
		_freeze_left = FREEZE_DURATION
		_dash_left = 0.0
		_frost_left = 0.0
		hero_walk_amount = 0.0
		weapon_holder.cancel_attack()
	queue_redraw()


func _frost_tint_strength() -> float:
	if _freeze_left > 0.0:
		return 1.0
	return 0.34 * _frost_hits


func take_damage(amount: int) -> void:
	if amount <= 0 or hp == 0:
		return
	if _block_hit():
		return
	hp = maxi(0, hp - amount)
	GameAudio.play_cue(&"hero_hurt")
	GameState.player_health = hp
	player_hurt_timer = PLAYER_HURT_TIME
	if hp == 0:
		weapon_holder.cancel_attack()
		weapon_holder.hide()
		weapon_holder.process_mode = Node.PROCESS_MODE_DISABLED
		if not Engine.is_editor_hint():
			GameState.respawn_after_death.call_deferred()
	health_changed.emit(hp)
	queue_redraw()


func _block_hit() -> bool:
	if _guard_left <= 0.0:
		return false
	GameAudio.play_cue(&"hit")
	return true


func heal(amount: int) -> bool:
	if amount <= 0 or hp <= 0 or hp >= PLAYER_MAX_HP:
		return false
	hp = mini(hp + amount, PLAYER_MAX_HP)
	GameState.player_health = hp
	health_changed.emit(hp)
	queue_redraw()
	return true


func place_at(spawn: Vector2, preserve_violin_charge := false) -> void:
	position = spawn
	movement_intent = Vector2.ZERO
	velocity = Vector2.ZERO
	_dash_left = 0.0
	_guard_left = 0.0
	_web_slow_left = 0.0
	if not preserve_violin_charge or weapon_holder.get_weapon_id() != &"violin":
		weapon_holder.cancel_attack()
	hero_step_phase = 0.0
	hero_walk_amount = 0.0
	queue_redraw()


func play_spawn_getup() -> void:
	var resume_movement := is_physics_processing()
	var resume_keyboard := is_processing_unhandled_key_input()
	set_physics_process(false)
	set_process_unhandled_key_input(false)
	facing = Vector2.LEFT
	await _play_getup()
	set_physics_process(resume_movement)
	set_process_unhandled_key_input(resume_keyboard)


func _play_getup() -> void:
	_apply_getup_pose(0.0)
	var rise := create_tween()
	rise.tween_interval(GETUP_PRONE_DURATION)
	rise.tween_method(_apply_getup_pose, 0.0, 1.0, GETUP_RISE_DURATION)
	await rise.finished
	_getup_progress = -1.0
	queue_redraw()


func play_shop_landing(start: Vector2, landing: Vector2) -> void:
	set_physics_process(false)
	set_process_unhandled_key_input(false)
	place_at(start)
	facing = Vector2.LEFT
	var original_z := z_index
	z_index = 4

	var tumble := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tumble.tween_method(_shop_tumble.bind(start, landing), 0.0, 1.0, 0.65)
	await tumble.finished
	rotation = SHOP_LANDING_ANGLE
	GameAudio.play_cue(&"hit")

	var stars := STUN_STARS.new()
	stars.name = "LandingStun"
	add_child(stars)
	var recovery_duration := SHOP_STUN_DURATION + GETUP_PRONE_DURATION + GETUP_RISE_DURATION
	var daze := create_tween()
	daze.tween_method(_update_landing_stars.bind(stars, recovery_duration), 0.0, recovery_duration, recovery_duration)
	var slide := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	slide.tween_property(self, "position:x", landing.x - 7.0, 0.22)
	await get_tree().create_timer(SHOP_STUN_DURATION, false).timeout
	await _play_getup()

	daze.kill()
	stars.queue_free()
	z_index = original_z
	set_physics_process(true)
	set_process_unhandled_key_input(true)
	queue_redraw()


func _shop_tumble(progress: float, start: Vector2, landing: Vector2) -> void:
	position = start.lerp(landing, progress) + Vector2.UP * sin(PI * progress) * 20.0
	rotation = (-TAU * 2.0 + SHOP_LANDING_ANGLE) * progress


func _update_landing_stars(elapsed: float, stars: STUN_STARS, duration: float) -> void:
	if _getup_progress < 0.0:
		stars.position = Vector2(0, -13) + Vector2.UP.rotated(-rotation) * 8.0
	else:
		stars.position = GetUpPose.head_position(_getup_progress, _getup_limb_scale()) + Vector2(0, -4)
	stars.rotation = -rotation
	stars.update_orbit(elapsed, duration - elapsed)


func _apply_getup_pose(progress: float) -> void:
	rotation = 0.0
	_getup_progress = progress
	queue_redraw()


func _getup_limb_scale() -> float:
	var bracing := smoothstep(0.0, 0.30, _getup_progress)
	var standing := smoothstep(0.62, 0.98, _getup_progress)
	return lerpf(1.0, GETUP_LIMB_SCALE, bracing * (1.0 - standing))


func _draw() -> void:
	if _getup_progress < 0.0:
		_draw_normal_pose()
		return
	var ground := Vector2(0, 4) + position.round() - position
	var settled := smoothstep(0.83, 1.0, _getup_progress)
	var limb_scale := _getup_limb_scale()
	if is_instance_valid(weapon_holder) and settled < 0.98:
		var pose_grip := ground + GetUpPose.free_hand_position(_getup_progress, limb_scale)
		var grip := pose_grip.lerp(ground + Vector2(-2.7, -4.6), settled)
		weapon_holder.draw_held(self, grip, facing)
	GetUpPose.draw_pose(self, ground, _getup_progress, 1.0 - settled, limb_scale)
	if settled > 0.0:
		_draw_normal_pose(settled)


func _draw_normal_pose(opacity: float = 1.0) -> void:
	var draw_weapon := not Engine.is_editor_hint() and hp > 0 and is_instance_valid(weapon_holder)
	var direction := weapon_holder.get_pose_direction(facing) if draw_weapon else facing
	var side_view := absf(direction.x) > absf(direction.y)
	var back_view := not side_view and direction.y < 0.0
	var texture := HERO_SIDE if side_view else (HERO_BACK if back_view else HERO_FRONT)
	var mirror := -1.0 if side_view and direction.x < 0.0 else 1.0
	var ground := Vector2(0, 4) + position.round() - position
	var step := sin(hero_step_phase) * hero_walk_amount
	var bob := -absf(step) * 0.5 if hp > 0 else 0.0
	if hp == 0:
		step = 0.0

	draw_set_transform(ground, 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2(0, -1), 6.2, Color(0.09, 0.07, 0.13, 0.53 * opacity))
	draw_set_transform(Vector2.ZERO)
	if _guard_left > 0.0 and hp > 0:
		draw_arc(ground + Vector2(0, -7), 12.0, 0.0, TAU, 24, Color("#8ed7ef"), 1.0, true)

	var grip_x := 2.7 * mirror if side_view else (4.9 if back_view else -4.9)
	var grip := ground + Vector2(grip_x, -4.6 + bob)
	if back_view and draw_weapon and opacity >= 0.98:
		weapon_holder.draw_held(self, grip, direction)

	var tint := Color.WHITE
	if player_hurt_timer > 0.0:
		tint = tint.lerp(Color("#f06a70"), player_hurt_timer / PLAYER_HURT_TIME)
	tint = tint.lerp(ICE_TINT, _frost_tint_strength())
	if _rage_left > 0.0:
		tint = tint.lerp(Color("#ff985c"), 0.24)
	if hp == 0:
		tint = Color("#756776")
	tint.a *= opacity

	draw_set_transform(ground + Vector2(0, bob), 0.0, Vector2(mirror, 1.0))
	# Keep the knight's original art, with a larger helmet and shorter body.
	var width := 18.0 if side_view else 14.5
	var head_width := width * (1.12 if side_view else 1.24)
	var head_source_height := 57.0
	var head_height := 8.3
	var torso_source_height := 61.0
	var torso_height := 5.6
	var boots_top := head_height + torso_height - HERO_HEIGHT
	draw_texture_rect_region(texture,
		Rect2(-head_width * 0.5, -HERO_HEIGHT, head_width, head_height),
		Rect2(HERO_REGION.position, Vector2(HERO_REGION.size.x, head_source_height)), tint)
	draw_texture_rect_region(texture,
		Rect2(-width * 0.5, head_height - HERO_HEIGHT, width, torso_height),
		Rect2(HERO_REGION.position + Vector2(0, head_source_height), Vector2(HERO_REGION.size.x, torso_source_height)), tint)
	for foot in range(2):
		var foot_lift := maxf(0.0, step if foot == 0 else -step) * 0.8
		var frame_width := HERO_REGION.size.x * 0.5
		var source_top := head_source_height + torso_source_height
		var source := Rect2(HERO_REGION.position + Vector2(foot * frame_width, source_top),
			Vector2(frame_width, HERO_REGION.size.y - source_top))
		var target := Rect2(-width * 0.5 + foot * width * 0.5, boots_top, width * 0.5, -boots_top - foot_lift)
		draw_texture_rect_region(texture, target, source, tint)
	draw_set_transform(Vector2.ZERO)
	if not back_view and draw_weapon and opacity >= 0.98:
		weapon_holder.draw_held(self, grip, direction)
