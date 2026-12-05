class_name SkullBoss
extends Node2D

enum Phase { ENTRANCE, IDLE, WINDUP, BARRAGE, SLAM, RECOVERY, DEFEATED }

const DungeonRoom := preload("res://locations/dungeon_room.gd")
const Hero := preload("res://entities/hero/hero.gd")
const IDLE := preload("res://assets/enemies/skull_boss/skull_idle.png")
const LEFT_EYE := preload("res://assets/enemies/skull_boss/skull_left_eye.png")
const RIGHT_EYE := preload("res://assets/enemies/skull_boss/skull_right_eye.png")
const LEFT_HAND := preload("res://assets/enemies/skull_boss/skull_left_hand.png")
const RIGHT_HAND := preload("res://assets/enemies/skull_boss/skull_right_hand.png")
const NECROBALL := preload("res://entities/skull_boss/necroball.tscn")
const BODY_RECT := Rect2(-53, -81, 106, 100)
const HAND_SIZE := Vector2(65, 61)
const BREACH_WIDTH := 150.0
const BREACH_DEPTH := 49.0
const IMPACT_AT := 0.48
const ENTRANCE_TIME := 1.16
const BARRAGE_WINDUP := 0.82
const BALL_COUNT := 7
const BALL_INTERVAL := 0.13
const SLAM_WINDUP := 0.67
const SLAM_IMPACT := 0.19
const SLAM_DURATION := 0.52
const SLAM_RADIUS := 22.0
const HEALTH_BAR := Rect2(-55, 83, 110, 5)

@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var shake: ScreenShakeComponent = $ScreenShakeComponent
@onready var projectiles: Node2D = $Projectiles
@onready var room := get_parent().get_parent() as DungeonRoom

var phase := Phase.ENTRANCE
var elapsed := 0.0
var attack_side := 0
var _attacks_started := 0
var _winding_up_slam := false
var _balls_launched := 0
var _slam_target := Vector2.ZERO
var _hit_flash := 0.0


func _ready() -> void:
	hurtbox.set_active(false)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_defeated)


func take_damage(amount: float, _impulse := Vector2.ZERO, source: Node = null) -> void:
	hurtbox.receive_hit(amount, source)


func set_ai_paused(value: bool) -> void:
	set_physics_process(not value)


func _physics_process(delta: float) -> void:
	var previous := elapsed
	elapsed += delta
	_hit_flash = maxf(0.0, _hit_flash - delta)
	var hero := get_tree().get_first_node_in_group(&"dungeon_hero") as Hero
	match phase:
		Phase.ENTRANCE:
			if previous < IMPACT_AT and elapsed >= IMPACT_AT:
				_break_wall_and_floor(hero)
				GameAudio.play_cue(&"hit")
				shake.shake(4.0, 0.32)
			if elapsed >= ENTRANCE_TIME:
				health.invulnerable = false
				hurtbox.set_active(true)
				_enter_phase(Phase.IDLE)
		Phase.IDLE:
			if elapsed >= 0.55 and hero != null and hero.hp > 0:
				if attack_side == 0:
					attack_side = 1 if room.to_local(hero.global_position).x >= DungeonRoom.CENTER_X else -1
				else:
					attack_side = -attack_side
				_winding_up_slam = _attacks_started % 4 >= 2
				_attacks_started += 1
				_enter_phase(Phase.WINDUP)
		Phase.WINDUP:
			if _winding_up_slam and elapsed >= SLAM_WINDUP:
				_slam_target = _get_slam_target(hero)
				GameAudio.play_cue(&"swing")
				_enter_phase(Phase.SLAM)
			elif not _winding_up_slam and elapsed >= BARRAGE_WINDUP:
				GameAudio.play_cue(&"swing")
				_balls_launched = 0
				_enter_phase(Phase.BARRAGE)
		Phase.BARRAGE:
			while _balls_launched < BALL_COUNT and elapsed >= _balls_launched * BALL_INTERVAL:
				_launch_ball(_balls_launched)
				_balls_launched += 1
			if elapsed >= BALL_COUNT * BALL_INTERVAL:
				_enter_phase(Phase.RECOVERY)
		Phase.SLAM:
			if previous < SLAM_IMPACT and elapsed >= SLAM_IMPACT:
				_hit_with_hand(hero)
			if elapsed >= SLAM_DURATION:
				_enter_phase(Phase.RECOVERY)
		Phase.RECOVERY:
			if elapsed >= 0.70:
				_enter_phase(Phase.IDLE)
		Phase.DEFEATED:
			if elapsed >= 0.55:
				queue_free()
	queue_redraw()


func _enter_phase(next: Phase) -> void:
	phase = next
	elapsed = 0.0


func _break_wall_and_floor(hero: Hero) -> void:
	room.open_north_breach(BREACH_WIDTH, BREACH_DEPTH)
	var clearance := room.north_breach_bounds.grow(5.0)
	if is_instance_valid(hero):
		var foot := room.to_local(hero.global_position)
		if clearance.has_point(foot):
			foot.y = clearance.end.y + 1.0
			var hero_parent := hero.get_parent() as Node2D
			hero.place_at(hero_parent.to_local(room.to_global(foot)))


func _launch_ball(index: int) -> void:
	var lane_width := DungeonRoom.FLOOR_WIDTH / (2.0 * BALL_COUNT)
	var launch_x := DungeonRoom.CENTER_X + attack_side * lane_width * (index + 0.5)
	var ball := NECROBALL.instantiate() as Necroball
	projectiles.add_child(ball)
	ball.global_position = room.to_global(Vector2(launch_x, DungeonRoom.FLOOR_TOP + 2.0))
	ball.launch(room.global_transform.y)


func _get_slam_target(hero: Hero) -> Vector2:
	var target := DungeonRoom.FLOOR.get_center()
	if hero != null:
		target = room.to_local(hero.global_position)
	var low := DungeonRoom.CENTER_X + SLAM_RADIUS if attack_side > 0 else DungeonRoom.FLOOR_LEFT + 9.0
	var high := DungeonRoom.FLOOR_RIGHT - 9.0 if attack_side > 0 else DungeonRoom.CENTER_X - SLAM_RADIUS
	target.x = clampf(target.x, low, high)
	target.y = clampf(target.y, DungeonRoom.FLOOR_TOP + 22.0, DungeonRoom.FLOOR_BOTTOM - 7.0)
	if room.north_breach_bounds.has_point(target):
		target.y = room.north_breach_bounds.end.y + 2.0
	return to_local(room.to_global(target))


func _hit_with_hand(hero: Hero) -> void:
	GameAudio.play_cue(&"hit")
	shake.shake(2.5, 0.18)
	if hero != null and to_local(hero.global_position).distance_squared_to(_slam_target) < SLAM_RADIUS * SLAM_RADIUS:
		hero.take_damage(2)


func _on_damaged(_amount: float, _remaining: float) -> void:
	_hit_flash = 0.14


func _on_defeated() -> void:
	hurtbox.set_active(false)
	for ball in projectiles.get_children():
		ball.queue_free()
	_enter_phase(Phase.DEFEATED)


func _draw() -> void:
	_draw_entrance()
	if phase == Phase.ENTRANCE and elapsed < IMPACT_AT:
		return
	var rise := 0.0
	var opacity := 1.0
	var hands_reveal := 1.0
	if phase == Phase.ENTRANCE:
		rise = lerpf(-24.0, 0.0, smoothstep(IMPACT_AT, ENTRANCE_TIME, elapsed))
		hands_reveal = smoothstep(IMPACT_AT + 0.24, ENTRANCE_TIME, elapsed)
	elif phase == Phase.DEFEATED:
		rise = -elapsed * 24.0
		opacity = 1.0 - clampf(elapsed / 0.55, 0.0, 1.0)

	var head := IDLE
	var raising := 0.0
	if phase == Phase.WINDUP or phase == Phase.BARRAGE or phase == Phase.SLAM:
		head = RIGHT_EYE if attack_side > 0 else LEFT_EYE
		var windup := SLAM_WINDUP if _winding_up_slam else BARRAGE_WINDUP
		raising = smoothstep(0.0, windup, elapsed) if phase == Phase.WINDUP else 1.0
	elif phase == Phase.RECOVERY and not _winding_up_slam:
		raising = 1.0 - smoothstep(0.0, 0.38, elapsed)

	var tint := Color.WHITE.lerp(Color("#ff8370"), _hit_flash / 0.14)
	tint.a = opacity
	var hand_tint := tint
	hand_tint.a *= hands_reveal
	for side: int in [-1, 1]:
		var lift := raising if side == attack_side else 0.0
		var center := Vector2(side * (lerpf(32.0, 42.0, hands_reveal) + lift * 6.0),
			lerpf(-10.0, 9.0, hands_reveal) + rise - lift * 31.0)
		if side == attack_side and phase == Phase.SLAM:
			var progress := smoothstep(0.0, SLAM_IMPACT, elapsed)
			var recoil := smoothstep(SLAM_IMPACT + 0.08, SLAM_DURATION, elapsed)
			center = center.lerp(_slam_target, progress).lerp(Vector2(side * 42.0, 9.0), recoil)
		draw_texture_rect(LEFT_HAND if side < 0 else RIGHT_HAND, Rect2(center - HAND_SIZE * 0.5, HAND_SIZE), false, hand_tint)
	draw_texture_rect(head, Rect2(BODY_RECT.position + Vector2(0, rise), BODY_RECT.size), false, tint)
	if phase != Phase.ENTRANCE and phase != Phase.DEFEATED:
		draw_rect(HEALTH_BAR.grow(1.0), Color("#170e19"))
		draw_rect(HEALTH_BAR, Color("#4b2437"))
		draw_rect(Rect2(HEALTH_BAR.position, Vector2(HEALTH_BAR.size.x * health.get_health_ratio(), HEALTH_BAR.size.y)), Color("#ef534d"))


func _draw_entrance() -> void:
	if phase != Phase.ENTRANCE:
		return
	var wall_y := DungeonRoom.FLOOR_TOP - position.y
	if elapsed < IMPACT_AT:
		for side: int in [-1, 1]:
			for index in 3:
				var start := Vector2(side * (8.0 + index * 11.0), wall_y - 13.0)
				var middle := start + Vector2(side * 5.0, 5.0)
				var end := middle + Vector2(-side * 2.0, 7.0)
				draw_polyline(PackedVector2Array([start, middle, end]), Color(0.17, 0.08, 0.15, smoothstep(0.08, IMPACT_AT, elapsed)), 1.3)
		return
	var time := elapsed - IMPACT_AT
	for index in 21:
		var offset := float(index * 59 % 81) - 40.0
		var drift := float(index * 37 % 177) - 88.0
		var point := Vector2(offset + drift * time,
			wall_y - 6.0 - (29.0 + index % 5 * 8.0) * time)
		var stone_color := Color("#9690ac").lerp(Color("#51415d"), float(index % 7) / 7.0)
		stone_color.a = 1.0 - smoothstep(0.36, 0.65, time)
		draw_set_transform(point, drift * time * 0.12)
		draw_rect(Rect2(-2, -1.5, 3 + index % 4, 3 + index % 3), stone_color)
	draw_set_transform(Vector2.ZERO)
	for index in 5:
		var radius := 6.0 + time * 18.0
		var dust := Vector2((index - 2) * (11.0 + time * 23.0), wall_y - radius - time * 8.0)
		draw_circle(dust, radius, Color(0.65, 0.55, 0.70, 0.22 * (1.0 - smoothstep(0.05, 0.65, time))))
