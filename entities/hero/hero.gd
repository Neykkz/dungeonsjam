@tool
extends CharacterBody2D

signal health_changed(current_hp: int)

const Motion := preload("res://entities/actor_motion.gd")
const SPEED := 100.0
const PLAYER_MAX_HP := preload("res://autoload/game_state.gd").MAX_HEALTH
const PLAYER_HURT_TIME := 0.65
const FROST_DURATION := 5.0
const FREEZE_DURATION := 2.0
const FROST_SPEED_FACTOR := 0.65
const WEB_SPEED_FACTOR := 0.15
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
var hero_step_phase := 0.0
var hero_walk_amount := 0.0
var _frost_hits := 0
var _frost_left := 0.0
var _freeze_left := 0.0
var _web_slow_left := 0.0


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


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or hp == 0:
		return
	GameState.tick_potion_effects(delta)
	player_hurt_timer = maxf(0.0, player_hurt_timer - delta)
	_web_slow_left = maxf(0.0, _web_slow_left - delta)
	if _freeze_left > 0.0:
		velocity = Vector2.ZERO
		_freeze_left = maxf(0.0, _freeze_left - delta)
		if is_zero_approx(_freeze_left):
			_freeze_left = 0.0
			_frost_hits = 0
		queue_redraw()
		return

	_frost_left = maxf(0.0, _frost_left - delta)
	if _frost_left <= 0.0:
		_frost_hits = 0
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction != Vector2.ZERO:
		facing = direction.normalized()
		weapon_holder.set_aim(facing)
	var speed_factor := FROST_SPEED_FACTOR if _frost_hits > 0 else 1.0
	if _web_slow_left > 0.0:
		speed_factor = minf(speed_factor, WEB_SPEED_FACTOR)
	var previous_position := global_position
	var distance := Motion.move(self, direction * SPEED * speed_factor * GameState.speed_multiplier * delta, movement_bounds)
	velocity = (global_position - previous_position) / delta
	hero_step_phase = fposmod(hero_step_phase + distance * TAU / 27.0, TAU)
	hero_walk_amount = move_toward(hero_walk_amount, 1.0 if distance > 0.01 else 0.0, delta * 12.0)
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not (event is InputEventKey) or event.echo:
		return
	if hp == 0:
		return
	if event.is_action_pressed("use_potion"):
		if GameState.consume_potion():
			hp = GameState.player_health
			health_changed.emit(hp)
			get_viewport().set_input_as_handled()
		return
	if _freeze_left > 0.0 or event.physical_keycode != KEY_SPACE:
		return
	if not event.pressed:
		weapon_holder.release_attack()
		return
	weapon_holder.attack(facing)


func apply_web_slow(duration: float) -> void:
	if hp > 0:
		_web_slow_left = maxf(_web_slow_left, duration)


func receive_frost_hit(damage: int) -> void:
	if hp <= 0:
		return
	var has_shield := weapon_holder.get_weapon_id() == SHIELD_ID
	if not has_shield:
		take_damage(damage)
	if hp <= 0 or _freeze_left > 0.0:
		return

	_frost_hits += 1
	_frost_left = FROST_DURATION
	var freeze_threshold := 3 if has_shield else 2
	if _frost_hits >= freeze_threshold:
		_freeze_left = FREEZE_DURATION
		_frost_left = 0.0
		hero_walk_amount = 0.0
		weapon_holder.cancel_attack()
	queue_redraw()


func _frost_tint_strength() -> float:
	if _freeze_left > 0.0:
		return 1.0
	return 0.34 * _frost_hits


func take_damage(amount: int) -> void:
	if amount <= 0 or player_hurt_timer > 0.0 or hp == 0:
		return
	hp = maxi(0, hp - amount)
	GameAudio.play_cue(&"hero_hurt")
	GameState.player_health = hp
	player_hurt_timer = PLAYER_HURT_TIME
	if hp == 0:
		weapon_holder.cancel_attack()
		weapon_holder.hide()
		weapon_holder.process_mode = Node.PROCESS_MODE_DISABLED
	health_changed.emit(hp)
	queue_redraw()


func heal(amount: int) -> bool:
	if amount <= 0 or hp <= 0 or hp >= PLAYER_MAX_HP:
		return false
	hp = mini(hp + amount, PLAYER_MAX_HP)
	GameState.player_health = hp
	health_changed.emit(hp)
	queue_redraw()
	return true


func place_at(spawn: Vector2) -> void:
	position = spawn
	velocity = Vector2.ZERO
	_web_slow_left = 0.0
	weapon_holder.cancel_attack()
	hero_step_phase = 0.0
	hero_walk_amount = 0.0
	queue_redraw()


func _draw() -> void:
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
	draw_circle(Vector2(0, -1), 6.2, Color("#17122188"))
	draw_set_transform(Vector2.ZERO)

	var grip_x := 2.7 * mirror if side_view else (4.9 if back_view else -4.9)
	var grip := ground + Vector2(grip_x, -4.6 + bob)
	if back_view and draw_weapon:
		weapon_holder.draw_held(self, grip, direction)

	var tint := Color.WHITE
	if player_hurt_timer > 0.0:
		tint = tint.lerp(Color("#f06a70"), player_hurt_timer / PLAYER_HURT_TIME)
	tint = tint.lerp(ICE_TINT, _frost_tint_strength())
	if hp == 0:
		tint = Color("#756776")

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
	if not back_view and draw_weapon:
		weapon_holder.draw_held(self, grip, direction)
