@tool
extends CharacterBody2D

signal health_changed(current_hp: int)

const Motion := preload("res://entities/actor_motion.gd")
const SPEED := 100.0
const ATTACK_RANGE := 27.0
const ATTACK_HALF_ANGLE := PI / 3.0
const ATTACK_WINDUP := 0.26
const ATTACK_SWING_END := ATTACK_WINDUP + 0.16
const ATTACK_IMPACT_TIME := (ATTACK_WINDUP + ATTACK_SWING_END) / 2.0
const ATTACK_DURATION := ATTACK_SWING_END + 0.16
const ATTACK_COOLDOWN := ATTACK_DURATION + 0.10
const PLAYER_MAX_HP := preload("res://game_state.gd").MAX_HEALTH
const PLAYER_HURT_TIME := 0.65
const FROST_DURATION := 5.0
const FREEZE_DURATION := 2.0
const FROST_SPEED_FACTOR := 0.65
const ICE_TINT := Color("#549cff")
const SHIELD_ID: StringName = &"shield"
const HERO_FRONT := preload("res://assets/hero/Hero0.png")
const HERO_BACK := preload("res://assets/hero/Hero0back.png")
const HERO_SIDE := preload("res://assets/hero/Hero0side.png")
const HERO_REGION := Rect2(80, 62, 96, 144)
const HERO_HEIGHT := 16.5
const SWORD := preload("res://assets/Weapons/wooden sword.png")

@export var movement_bounds := Rect2()

@onready var weapon_holder: WeaponHolder = $WeaponHolder

var hp := PLAYER_MAX_HP
var player_hurt_timer := 0.0
var attack_cooldown := 0.0
var attack_timer := 0.0
var attack_direction := Vector2.RIGHT
var attack_hit_pending := false
var facing := Vector2.RIGHT
var hero_step_phase := 0.0
var hero_walk_amount := 0.0
var _frost_hits := 0
var _frost_left := 0.0
var _freeze_left := 0.0


func _ready() -> void:
	if not Engine.is_editor_hint():
		hp = GameState.player_health
		GameState.weapon_changed.connect(_on_weapon_changed)
		_on_weapon_changed(GameState.equipped_weapon_id)


func _on_weapon_changed(_weapon_id: StringName) -> void:
	attack_hit_pending = false
	attack_timer = 0.0
	weapon_holder.visible = hp > 0 and weapon_holder.has_weapon() and not uses_sword()
	queue_redraw()


func uses_sword() -> bool:
	return not Engine.is_editor_hint() and GameState.equipped_weapon_id == GameState.WOODEN_SWORD


func get_attack_charge() -> float:
	if Engine.is_editor_hint() or hp == 0:
		return 0.0
	if uses_sword():
		return 1.0 - clampf(attack_cooldown / ATTACK_COOLDOWN, 0.0, 1.0)
	return weapon_holder.get_attack_charge()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or hp == 0:
		return
	player_hurt_timer = maxf(0.0, player_hurt_timer - delta)
	if _freeze_left > 0.0:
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
	var speed := SPEED * FROST_SPEED_FACTOR if _frost_hits > 0 else SPEED
	var distance := Motion.move(self, direction * speed * delta, movement_bounds)
	hero_step_phase = fposmod(hero_step_phase + distance * TAU / 27.0, TAU)
	hero_walk_amount = move_toward(hero_walk_amount, 1.0 if distance > 0.01 else 0.0, delta * 12.0)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	attack_timer = maxf(0.0, attack_timer - delta)
	if attack_hit_pending and ATTACK_DURATION - attack_timer >= ATTACK_IMPACT_TIME:
		attack_hit_pending = false
		apply_sword_hit()
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not (event is InputEventKey) or event.echo:
		return
	if hp == 0:
		if event.pressed and event.physical_keycode == KEY_R:
			GameState.reset_progress()
			get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		return
	if _freeze_left > 0.0 or event.physical_keycode != KEY_SPACE:
		return
	if not event.pressed:
		weapon_holder.release_attack()
		return
	if not uses_sword():
		weapon_holder.attack(facing)
	elif attack_cooldown <= 0.0:
		attack_cooldown = ATTACK_COOLDOWN
		attack_timer = ATTACK_DURATION
		attack_direction = facing
		attack_hit_pending = true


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
		attack_hit_pending = false
		attack_timer = 0.0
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
	GameState.player_health = hp
	player_hurt_timer = PLAYER_HURT_TIME
	if hp == 0:
		weapon_holder.cancel_attack()
		weapon_holder.hide()
		weapon_holder.process_mode = Node.PROCESS_MODE_DISABLED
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
	var minimum_alignment := cos(ATTACK_HALF_ANGLE)
	for target in get_tree().get_nodes_in_group("dungeon_damageable"):
		var offset := to_local(target.global_position)
		var alignment := attack_direction.dot(offset.normalized())
		if offset.length_squared() <= ATTACK_RANGE * ATTACK_RANGE and (alignment >= minimum_alignment or is_equal_approx(alignment, minimum_alignment)):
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

	var grip_x := 2.7 * mirror if side_view else (4.9 if back_view else -4.9)
	var grip := ground + Vector2(grip_x, -4.6 + bob)
	var draw_held_sword := hp > 0 and uses_sword()
	if back_view and draw_held_sword:
		draw_sword(grip, direction)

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
	if not back_view and draw_held_sword:
		draw_sword(grip, direction)


func draw_sword(grip: Vector2, direction: Vector2) -> void:
	var attacking := attack_timer > 0.0
	var base_angle := direction.angle() + PI * 0.75
	var idle_angle := -0.78 * signf(direction.x) if absf(direction.x) > absf(direction.y) else 0.72
	var angle := idle_angle
	var size := 13.0
	if attacking:
		var elapsed := ATTACK_DURATION - attack_timer
		var sweep := ATTACK_HALF_ANGLE * signf(idle_angle)
		if elapsed < ATTACK_WINDUP:
			var progress := smoothstep(0.0, ATTACK_WINDUP, elapsed)
			angle = lerpf(idle_angle, -sweep, progress)
			size = lerpf(13.0, 16.0, progress)
		elif elapsed < ATTACK_SWING_END:
			angle = lerpf(-sweep, sweep, smoothstep(ATTACK_WINDUP, ATTACK_SWING_END, elapsed))
			size = 16.0
		else:
			var progress := smoothstep(ATTACK_SWING_END, ATTACK_DURATION, elapsed)
			angle = lerpf(sweep, idle_angle, progress)
			size = lerpf(16.0, 13.0, progress)
	draw_set_transform(grip, base_angle + angle)
	draw_texture_rect(SWORD, Rect2(Vector2(-0.67, -0.77) * size, Vector2.ONE * size), false)
	draw_set_transform(Vector2.ZERO)


