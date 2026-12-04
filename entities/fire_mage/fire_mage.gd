@tool
extends "res://entities/slime/slime.gd"

const IDLE := preload("res://assets/enemies/mage_idle.png")
const CAST := preload("res://assets/enemies/mage_cast.png")
const CHARGE := preload("res://assets/enemies/mage_charge.png")
const FIREBALL := preload("res://entities/fire_mage/mage_fireball.tscn")
const IDLE_REGION := Rect2(76, 70, 111, 152)
const CAST_REGION := Rect2(52, 70, 145, 152)
const CHARGE_REGION := Rect2(105, 57, 53, 88)
const SPRITE_ORIGIN := Vector2(126, 220)
const SPRITE_SCALE := 0.18
const ATTACK_RANGE := 132.0
const CHARGE_AT := 0.55
const RAISE_AT := CHARGE_AT + 1.0
const THROW_AT := CHARGE_AT + 2.2
const LOWER_AT := THROW_AT + 0.22
const CYCLE_END := LOWER_AT + 0.42
const RETREAT_DURATION := 0.36
const RETREAT_SPEED := 42.0

@onready var hit_shape: CollisionShape2D = $HurtboxComponent/CollisionShape2D

var cast_elapsed := 0.0
var retreat_direction := Vector2.ZERO
var _pose_clock := 0.0


func set_ai_paused(paused: bool) -> void:
	super.set_ai_paused(paused)
	if paused:
		cast_elapsed = 0.0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or hp == 0:
		return
	update_hit_reaction(delta)
	_pose_clock = fposmod(_pose_clock + delta * 3.6, TAU)
	var hero = get_tree().get_first_node_in_group("dungeon_hero")
	if hero == null or hero.hp == 0 or ai_paused:
		cast_elapsed = 0.0
		queue_redraw()
		return
	var target := to_local(hero.global_position)
	if cast_elapsed < THROW_AT and absf(target.x) > 2.0:
		facing_x = signf(target.x)
	if cast_elapsed > 0.0 or target.length_squared() <= ATTACK_RANGE * ATTACK_RANGE:
		var previous := cast_elapsed
		cast_elapsed += delta
		if previous < THROW_AT and cast_elapsed >= THROW_AT:
			throw_fireball(hero.global_position)
			retreat_direction = -target.normalized() if not target.is_zero_approx() else Vector2(-facing_x, 0)
		var retreat_step := minf(cast_elapsed, THROW_AT + RETREAT_DURATION) - maxf(previous, THROW_AT)
		if retreat_step > 0.0:
			Motion.move(self, retreat_direction * RETREAT_SPEED * retreat_step, movement_bounds)
		if cast_elapsed >= CYCLE_END:
			cast_elapsed = 0.0
	queue_redraw()


func throw_fireball(target: Vector2) -> void:
	var hand_offset := Vector2(11.0 * facing_x, 0)
	if movement_bounds.has_area():
		hand_offset = (position + hand_offset).clamp(movement_bounds.position, movement_bounds.end) - position
	var origin := to_global(hand_offset)
	var fireball := SpawnUtils.spawn(self, FIREBALL, origin) as MageFireball
	if fireball != null:
		fireball.launch(target, facing_x)


func get_melee_hit_position(attacker_position: Vector2) -> Vector2:
	var shape := hit_shape.shape as RectangleShape2D
	var half_size := shape.size * 0.5
	var nearest := hit_shape.to_local(attacker_position).clamp(-half_size, half_size)
	return hit_shape.to_global(nearest)


func get_stun_anchor() -> Vector2:
	return Vector2(0.0, -33.0)


func _draw() -> void:
	draw_set_transform(Vector2(0, 1), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 9.0, Color("#15112088"))
	var prepare := smoothstep(CHARGE_AT, RAISE_AT, cast_elapsed) * (1.0 - smoothstep(THROW_AT - 0.18, THROW_AT, cast_elapsed))
	var release := smoothstep(THROW_AT - 0.18, THROW_AT, cast_elapsed) * (1.0 - smoothstep(LOWER_AT, CYCLE_END, cast_elapsed))
	var breath := sin(_pose_clock) * (1.0 - maxf(prepare, release))
	if ai_paused:
		breath *= 0.2
	var body_offset := Vector2(facing_x * (2.4 * release - 1.6 * prepare), -0.7 * breath - prepare)
	draw_set_transform(body_offset, facing_x * (0.09 * release - 0.06 * prepare), Vector2(facing_x, 1.0))
	var raised := cast_elapsed >= RAISE_AT and cast_elapsed < LOWER_AT
	var texture := CAST if raised else IDLE
	var region := CAST_REGION if raised else IDLE_REGION
	var tint := Color.WHITE.lerp(Color("#ff8894"), hurt_flash / SLIME_HURT_FLASH)
	if ai_paused:
		tint = tint.lerp(Color("#eaa1d7"), 0.5)
	draw_texture_rect_region(texture, Rect2((region.position - SPRITE_ORIGIN) * SPRITE_SCALE, region.size * SPRITE_SCALE), region, tint)
	if cast_elapsed >= CHARGE_AT and cast_elapsed < THROW_AT:
		var progress := smoothstep(CHARGE_AT, THROW_AT, cast_elapsed)
		var center := Vector2(12.0, -18.0 - progress * 4.0)
		var size := CHARGE_REGION.size * lerpf(0.10, 0.17, progress)
		draw_circle(center, lerpf(4.0, 8.0, progress), Color(1.0, 0.34, 0.06, 0.2))
		draw_texture_rect_region(CHARGE, Rect2(center - size / 2.0, size), CHARGE_REGION)
	draw_set_transform(Vector2.ZERO)
