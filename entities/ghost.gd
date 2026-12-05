@tool
extends "res://entities/slime/slime.gd"

enum State { CHASE, WINDUP, VULNERABLE }

const GHOST_TEXTURE := preload("res://assets/enemies/ghost.png")
const GHOST_REGION := Rect2(66, 47, 122, 177)
const MOVE_SPEED := 34.0
const ATTACK_RANGE := 23.0
const START_RANGE := 19.0
const WINDUP_TIME := 0.6
const VULNERABLE_TIME := 1.6

var state := State.CHASE
var time_left := 0.0
var hover_phase := 0.0
var _lean := 0.0


func _ready() -> void:
	max_hp = 1
	super._ready()
	if not Engine.is_editor_hint():
		health.invulnerable = true


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or hp == 0:
		return
	update_hit_reaction(delta)
	hover_phase = fposmod(hover_phase + delta * 4.5, TAU)
	var lean_target := 0.0
	var hero = get_tree().get_first_node_in_group("dungeon_hero")
	if state == State.VULNERABLE:
		time_left = maxf(0.0, time_left - delta)
		if time_left == 0.0:
			state = State.CHASE
			health.invulnerable = true
	elif not ai_paused and hero != null and hero.hp > 0:
		var offset := to_local(hero.global_position)
		if state == State.WINDUP:
			time_left -= delta
			if time_left <= 0.0:
				if offset.length_squared() <= ATTACK_RANGE * ATTACK_RANGE:
					hero.take_damage(1)
				state = State.VULNERABLE
				time_left = VULNERABLE_TIME
				health.invulnerable = false
		elif offset.length_squared() <= START_RANGE * START_RANGE:
			state = State.WINDUP
			time_left = WINDUP_TIME
		else:
			var distance := minf(MOVE_SPEED * delta, offset.length() - START_RANGE)
			var start := global_position
			Motion.move(self, offset.normalized() * distance, movement_bounds)
			lean_target = clampf((global_position.x - start.x) / maxf(MOVE_SPEED * delta, 0.001), -1.0, 1.0) * 0.12
	_lean = lerpf(_lean, lean_target, 1.0 - exp(-7.0 * delta))
	queue_redraw()


func set_ai_paused(value: bool) -> void:
	ai_paused = value


func get_stun_anchor() -> Vector2:
	return Vector2(0.0, -35.0)


func _draw() -> void:
	var hover := 2.0 + sin(hover_phase) * 1.25
	var center := Vector2(0.0, -13.0 - hover)
	var size := Vector2(19.0, 28.0)
	var charged := state == State.WINDUP
	var exposed := state == State.VULNERABLE

	draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 9.0, Color("#101b2488"))
	draw_set_transform(Vector2.ZERO)
	if charged:
		var progress := 1.0 - clampf(time_left / WINDUP_TIME, 0.0, 1.0)
		draw_circle(Vector2.ZERO, ATTACK_RANGE, Color(1.0, 0.35, 0.22, 0.10 + 0.16 * progress))
		draw_arc(Vector2.ZERO, ATTACK_RANGE, 0, TAU, 40, Color("#ff966c"), 0.85, true)
		var coil := smoothstep(0.0, 1.0, progress)
		size *= Vector2(1.0 + coil * 0.17, 1.0 - coil * 0.16)
		center.y += coil * 3.0
	elif exposed:
		var age := VULNERABLE_TIME - time_left
		var follow_through := 1.0 - smoothstep(0.0, 0.22, age)
		var lift := smoothstep(0.0, 0.09, age) * (1.0 - smoothstep(0.09, 0.30, age))
		size *= Vector2(1.0 + follow_through * 0.17 - lift * 0.12, 1.0 - follow_through * 0.16 + lift * 0.13)
		center.y += follow_through * 3.0 - lift * 2.0
		draw_circle(center, 13.0, Color(0.24, 0.95, 0.79, 0.2))
		draw_arc(Vector2.ZERO, 10.0, -PI / 2.0, -PI / 2.0 + TAU * time_left / VULNERABLE_TIME, 26, Color("#80ffe0"), 1.1, true)
	else:
		draw_circle(center, 12.0, Color(0.26, 0.90, 0.86, 0.12))

	var tint := Color(1.1, 1.45, 1.55, 0.67)
	if charged:
		tint = Color(1.7, 1.8, 1.4, 0.90)
	elif exposed:
		tint = Color(2.2, 3.0, 2.8, 1.0)
	tint = tint.lerp(Color("#ff9cb2"), hurt_flash / SLIME_HURT_FLASH)
	draw_set_transform(center, _lean)
	draw_texture_rect_region(GHOST_TEXTURE, Rect2(-size * 0.5, size), GHOST_REGION, tint)
	draw_set_transform(Vector2.ZERO)
