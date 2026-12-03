@tool
extends CharacterBody2D

signal health_changed(current_hp: int)

const Motion := preload("res://entities/actor_motion.gd")
const SPEED := 100.0
const ATTACK_RANGE := 18.0
const ATTACK_HALF_ANGLE := PI * 50.0 / 180.0
const ATTACK_COOLDOWN := 0.42
const ATTACK_DURATION := 0.24
const ATTACK_IMPACT_TIME := 0.09
const PLAYER_MAX_HP := 6
const PLAYER_HURT_TIME := 0.65
const HERO_FRONT := preload("res://assets/hero/Hero0.png")
const HERO_BACK := preload("res://assets/hero/Hero0back.png")
const HERO_SIDE := preload("res://assets/hero/Hero0side.png")
const HERO_REGION := Rect2(80, 62, 96, 144)
const HERO_HEIGHT := 16.5
const SWORD := preload("res://assets/Weapons/wooden sword.png")

@export var movement_bounds := Rect2()

var hp := PLAYER_MAX_HP
var player_hurt_timer := 0.0
var attack_cooldown := 0.0
var attack_timer := 0.0
var attack_direction := Vector2.RIGHT
var attack_hit_pending := false
var facing := Vector2.RIGHT
var hero_step_phase := 0.0
var hero_walk_amount := 0.0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or hp == 0:
		return
	player_hurt_timer = maxf(0.0, player_hurt_timer - delta)
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction != Vector2.ZERO:
		facing = direction.normalized()
	var distance := Motion.move(self, direction * SPEED * delta, movement_bounds)
	hero_step_phase = fposmod(hero_step_phase + distance * TAU / 27.0, TAU)
	hero_walk_amount = move_toward(hero_walk_amount, 1.0 if distance > 0.01 else 0.0, delta * 12.0)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	attack_timer = maxf(0.0, attack_timer - delta)
	if attack_hit_pending and ATTACK_DURATION - attack_timer >= ATTACK_IMPACT_TIME:
		attack_hit_pending = false
		apply_sword_hit()
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if hp == 0:
		if event.physical_keycode == KEY_R:
			get_tree().reload_current_scene()
		return
	if event.physical_keycode == KEY_SPACE and attack_cooldown <= 0.0:
		attack_cooldown = ATTACK_COOLDOWN
		attack_timer = ATTACK_DURATION
		attack_direction = facing
		attack_hit_pending = true


func take_damage(amount: int) -> void:
	if amount <= 0 or player_hurt_timer > 0.0 or hp == 0:
		return
	hp = maxi(0, hp - amount)
	player_hurt_timer = PLAYER_HURT_TIME
	health_changed.emit(hp)
	queue_redraw()


func place_at(spawn: Vector2) -> void:
	position = spawn
	attack_hit_pending = false
	attack_timer = 0.0
	hero_step_phase = 0.0
	hero_walk_amount = 0.0
	queue_redraw()


func apply_sword_hit() -> void:
	for target in get_tree().get_nodes_in_group("dungeon_damageable"):
		var offset := to_local(target.global_position)
		if offset.length_squared() <= ATTACK_RANGE * ATTACK_RANGE and attack_direction.dot(offset.normalized()) >= cos(ATTACK_HALF_ANGLE):
			target.take_damage(1)


func _draw() -> void:
	var direction := attack_direction if attack_timer > 0.0 else facing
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

	var grip := ground + Vector2(2.7 * mirror, -4.6 + bob) if side_view else ground + Vector2(4.9 if back_view else -4.9, -4.6 + bob)
	if back_view and hp > 0:
		draw_sword(grip, direction)

	var tint := Color.WHITE
	if player_hurt_timer > 0.0:
		tint = tint.lerp(Color("#f06a70"), player_hurt_timer / PLAYER_HURT_TIME)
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
	if not back_view and hp > 0:
		draw_sword(grip, direction)


func draw_sword(grip: Vector2, direction: Vector2) -> void:
	var attacking := attack_timer > 0.0
	var base_angle := direction.angle() + PI * 0.75
	var progress := 1.0 - attack_timer / ATTACK_DURATION
	var idle_angle := -0.78 * signf(direction.x) if absf(direction.x) > absf(direction.y) else 0.72
	var angle := sin(progress * PI) * 0.85 if attacking else idle_angle
	var size := 16.0 if attacking else 13.0
	draw_set_transform(grip, base_angle + angle)
	draw_texture_rect(SWORD, Rect2(Vector2(-0.67, -0.77) * size, Vector2.ONE * size), false)
	draw_set_transform(Vector2.ZERO)


