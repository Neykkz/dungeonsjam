extends Node2D

const FLOOR := Rect2(16, 34, 288, 130)
const LEFT_DOOR := Rect2(56, 34, 24, 10)
const RIGHT_DOOR := Rect2(240, 34, 24, 10)
const PLAYER_HALF_SIZE := 4.0
const SPEED := 100.0
const ATTACK_RANGE := 18.0
const ATTACK_HALF_ANGLE := PI * 50.0 / 180.0
const ATTACK_COOLDOWN := 0.42
const ATTACK_DURATION := 0.24
const ATTACK_IMPACT_TIME := 0.09
const PLAYER_MAX_HP := 6
const PLAYER_HURT_TIME := 0.65
const SLIME_HP := 3
const SLIME_HURT_FLASH := 0.14
const SLIME_BITE_START_RANGE := 17.0
const SLIME_BITE_HIT_RANGE := 20.0
const SLIME_BITE_WINDUP := 0.38
const SLIME_BITE_ACTIVE := 0.16
const SLIME_BITE_RECOVERY := 0.82
const SLIME_BITE_DURATION := SLIME_BITE_WINDUP + SLIME_BITE_ACTIVE + SLIME_BITE_RECOVERY
const HEALTH_FRAME := preload("res://assets/ui/dungeon-health-frame.png")
const HERO_FRONT := preload("res://assets/hero/Hero0.png")
const HERO_BACK := preload("res://assets/hero/Hero0back.png")
const HERO_SIDE := preload("res://assets/hero/Hero0side.png")
const HERO_REGION := Rect2(80, 62, 96, 144)
const HERO_HEIGHT := 16.5
const SWORD := preload("res://assets/Weapons/wooden sword.png")
const SLIME_SPEED := 12.0
const SLIME_ACCELERATION := 20.0
const SLIME_SLOWDOWN_DISTANCE := 12.0
const SLIME_STOP_DISTANCE := 13.0
const SLIME := preload("res://assets/enemies/exec-e83dee09-a02a-4a3d-ac42-df920d34a400.png")
const SLIME_WINDUP_REGION := Rect2(532, 109, 468, 323)
const SLIME_BITE_REGION := Rect2(1044, 109, 468, 323)
const SLIME_IDLE_REGION := Rect2(20, 132, 462, 300)
const SLIME_CRAWL_REGIONS := [
	SLIME_IDLE_REGION,
	Rect2(532, 644, 462, 300),
	Rect2(1044, 644, 462, 300),
	Rect2(532, 644, 462, 300),
]

const PLAYER_SPAWN := Vector2(160, 138)
const LEFT_SPAWNS := [Vector2(56, 79), Vector2(112, 91), Vector2(73, 117), Vector2(125, 58)]
const RIGHT_SPAWNS := [Vector2(264, 79), Vector2(208, 91), Vector2(247, 117), Vector2(195, 58)]


class SlimeState:
	var position: Vector2
	var velocity := Vector2.ZERO
	var facing_x := 1.0
	var phase := 0.0
	var squash := 0.0
	var hp := SLIME_HP
	var hurt_flash := 0.0
	var bite_time := -1.0
	var bite_direction := Vector2.RIGHT

	func _init(spawn: Vector2) -> void:
		position = spawn


@onready var status: Label = $Status
@onready var dungeon_room = $DungeonRoom

var random := RandomNumberGenerator.new()
var player := PLAYER_SPAWN
var player_hp := PLAYER_MAX_HP
var player_hurt_timer := 0.0
var enemies: Array[SlimeState] = []
var depth := 1
var attack_cooldown := 0.0
var attack_timer := 0.0
var attack_direction := Vector2.RIGHT
var attack_hit_pending := false
var facing := Vector2.RIGHT
var hero_step_phase := 0.0
var hero_walk_amount := 0.0


func _ready() -> void:
	random.randomize()
	enemies.append(SlimeState.new(Vector2(160, 80)))
	update_status()


func _physics_process(delta: float) -> void:
	if player_hp == 0:
		return
	player_hurt_timer = maxf(0.0, player_hurt_timer - delta)
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction != Vector2.ZERO:
		facing = direction.normalized()
	var obstacles: Array[Rect2] = dungeon_room.get_obstacle_bounds()
	var next := move_on_floor(player, direction * SPEED * delta, obstacles)
	var distance := player.distance_to(next)
	player = next
	hero_step_phase = fposmod(hero_step_phase + distance * TAU / 27.0, TAU)
	hero_walk_amount = move_toward(hero_walk_amount, 1.0 if distance > 0.01 else 0.0, delta * 12.0)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	attack_timer = maxf(0.0, attack_timer - delta)
	if attack_hit_pending and ATTACK_DURATION - attack_timer >= ATTACK_IMPACT_TIME:
		attack_hit_pending = false
		apply_sword_hit()
	for slime in enemies:
		update_slime(slime, delta, obstacles)
		if player_hp == 0:
			queue_redraw()
			return

	if enemies.is_empty():
		if LEFT_DOOR.has_point(player):
			enter_room(false)
		elif RIGHT_DOOR.has_point(player):
			enter_room(true)
	queue_redraw()


func update_slime(slime: SlimeState, delta: float, obstacles: Array[Rect2]) -> void:
	slime.hurt_flash = maxf(0.0, slime.hurt_flash - delta)
	if slime.bite_time >= 0.0:
		var previous_time := slime.bite_time
		slime.bite_time += delta
		if previous_time < SLIME_BITE_WINDUP and slime.bite_time >= SLIME_BITE_WINDUP:
			var offset := player - slime.position
			if offset.length() <= SLIME_BITE_HIT_RANGE and offset.dot(slime.bite_direction) >= 0.6 * offset.length():
				if bite_path_is_clear(slime.position, player, obstacles):
					hurt_player()
		if slime.bite_time >= SLIME_BITE_DURATION:
			slime.bite_time = -1.0
		return

	var toward_player := player - slime.position
	if toward_player.length() <= SLIME_BITE_START_RANGE and bite_path_is_clear(slime.position, player, obstacles):
		slime.bite_direction = toward_player.normalized()
		if absf(toward_player.x) > 1.5:
			slime.facing_x = signf(toward_player.x)
		slime.velocity = Vector2.ZERO
		slime.squash = 0.0
		slime.bite_time = 0.0
		return
	move_slime(slime, delta, obstacles)


func bite_path_is_clear(from: Vector2, to: Vector2, obstacles: Array[Rect2]) -> bool:
	for bounds in obstacles:
		for step in range(1, 5):
			if bounds.has_point(from.lerp(to, step / 5.0)):
				return false
	return true


func hurt_player() -> void:
	if player_hurt_timer > 0.0 or player_hp == 0:
		return
	player_hp -= 1
	player_hurt_timer = PLAYER_HURT_TIME
	update_status()


func move_slime(slime: SlimeState, delta: float, obstacles: Array[Rect2]) -> void:
	var toward_player := player - slime.position
	if absf(toward_player.x) > 1.5:
		slime.facing_x = signf(toward_player.x)
	var available := maxf(0.0, toward_player.length() - SLIME_STOP_DISTANCE)
	var approach := minf(1.0, available / SLIME_SLOWDOWN_DISTANCE)
	var desired_velocity := toward_player.normalized() * SLIME_SPEED * approach
	# Give the slimes enough room to remain individually visible.
	for other in enemies:
		var offset := slime.position - other.position
		var distance := offset.length()
		if other != slime and distance > 0.01 and distance < 18.0:
			desired_velocity += offset.normalized() * (18.0 - distance) * 0.7
	slime.velocity = slime.velocity.move_toward(desired_velocity, SLIME_ACCELERATION * delta)
	var motion := (slime.velocity * delta).limit_length(available)
	var next := move_on_floor(slime.position, motion, obstacles)
	var moved := slime.position.distance_to(next)
	slime.position = next
	slime.phase = fposmod(slime.phase + moved * TAU / 20.0, TAU)
	var crawl_amount := minf(1.0, moved / (SLIME_SPEED * delta))
	slime.squash = move_toward(slime.squash, sin(slime.phase) * crawl_amount, delta * 2.5)


func move_on_floor(origin: Vector2, motion: Vector2, obstacles: Array[Rect2]) -> Vector2:
	var margin := Vector2.ONE * PLAYER_HALF_SIZE
	var target := (origin + motion).clamp(FLOOR.position + margin, FLOOR.end - margin)
	origin.x = stop_at_obstacles(origin, target.x, 0, obstacles)
	origin.y = stop_at_obstacles(origin, target.y, 1, obstacles)
	return origin


func stop_at_obstacles(origin: Vector2, target: float, axis: int, obstacles: Array[Rect2]) -> float:
	var start := origin[axis]
	var cross_axis := 1 - axis
	for obstacle in obstacles:
		var bounds := obstacle.grow(PLAYER_HALF_SIZE)
		if origin[cross_axis] <= bounds.position[cross_axis] or origin[cross_axis] >= bounds.end[cross_axis]:
			continue
		if start <= bounds.position[axis] and target > bounds.position[axis]:
			target = bounds.position[axis]
		elif start >= bounds.end[axis] and target < bounds.end[axis]:
			target = bounds.end[axis]
	return target


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if player_hp == 0:
		if event.physical_keycode == KEY_R:
			get_tree().reload_current_scene()
		return
	if event.physical_keycode == KEY_SPACE and attack_cooldown <= 0.0:
		attack_cooldown = ATTACK_COOLDOWN
		attack_timer = ATTACK_DURATION
		attack_direction = facing
		attack_hit_pending = true


func apply_sword_hit() -> void:
	var barrels: Array[Rect2] = dungeon_room.intact_barrels.duplicate()
	for barrel in barrels:
		if sword_reaches(barrel.get_center()):
			dungeon_room.break_barrel(barrel)
	var defeated := false
	for index in range(enemies.size() - 1, -1, -1):
		var slime := enemies[index]
		if sword_reaches(slime.position):
			slime.hp -= 1
			slime.hurt_flash = SLIME_HURT_FLASH
			if slime.hp == 0:
				enemies.remove_at(index)
				defeated = true
	if defeated:
		update_status()


func sword_reaches(target: Vector2) -> bool:
	var offset := target - player
	return offset.length_squared() <= ATTACK_RANGE * ATTACK_RANGE and attack_direction.dot(offset.normalized()) >= cos(ATTACK_HALF_ANGLE)


func enter_room(right: bool) -> void:
	attack_hit_pending = false
	attack_timer = 0.0
	depth += 1
	player = PLAYER_SPAWN
	hero_walk_amount = 0.0
	hero_step_phase = 0.0
	dungeon_room.generate_furnishings(random, right)
	enemies.clear()

	var near_side: Array = (RIGHT_SPAWNS if right else LEFT_SPAWNS).duplicate()
	var far_side: Array = (LEFT_SPAWNS if right else RIGHT_SPAWNS).duplicate()
	var count := 2 if depth == 2 else random.randi_range(2, mini(depth, 4))
	for index in range(count):
		var points := near_side if index % 2 == 0 else far_side
		var spawn_index := random.randi_range(0, points.size() - 1)
		var spawn: Vector2 = points.pop_at(spawn_index)
		enemies.append(SlimeState.new(spawn))
	update_status()


func update_status() -> void:
	dungeon_room.cleared = enemies.is_empty()
	dungeon_room.queue_redraw()
	var instruction := "Arrows: move   Space: attack" if depth == 1 else "Slimes left: %d" % enemies.size()
	if enemies.is_empty():
		instruction = "Cleared   Choose a door: left or right"
	if player_hp == 0:
		instruction = "Defeated   R: restart"
	status.text = "Room %d    |    %s" % [depth, instruction]


func draw_hero() -> void:
	var direction := attack_direction if attack_timer > 0.0 else facing
	var side_view := absf(direction.x) > absf(direction.y)
	var back_view := not side_view and direction.y < 0.0
	var texture := HERO_SIDE if side_view else (HERO_BACK if back_view else HERO_FRONT)
	var mirror := -1.0 if side_view and direction.x < 0.0 else 1.0
	var ground := player.round() + Vector2(0, 4)
	var step := sin(hero_step_phase) * hero_walk_amount
	var bob := -absf(step) * 0.5 if player_hp > 0 else 0.0
	if player_hp == 0:
		step = 0.0

	draw_set_transform(ground, 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2(0, -1), 6.2, Color("#17122188"))
	draw_set_transform(Vector2.ZERO)

	var grip := ground + Vector2(2.7 * mirror, -4.6 + bob) if side_view else ground + Vector2(4.9 if back_view else -4.9, -4.6 + bob)
	if back_view and player_hp > 0:
		draw_sword(grip, direction)

	var tint := Color.WHITE
	if player_hurt_timer > 0.0:
		tint = tint.lerp(Color("#f06a70"), player_hurt_timer / PLAYER_HURT_TIME)
	if player_hp == 0:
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
	if not back_view and player_hp > 0:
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


func draw_slime(slime: SlimeState) -> void:
	var ground := slime.position + Vector2(0, 5)
	var size := Vector2(20.0 + slime.squash * 1.3, 12.0 - slime.squash * 0.85)
	draw_set_transform(ground, 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2(0, -1), 10.0 + slime.squash * 0.5, Color("#16132166"))
	draw_circle(Vector2(0, -2), 7.5 + slime.squash * 0.5, Color("#15112166"))
	draw_set_transform(Vector2.ZERO)
	var offset := Vector2.ZERO
	var region := SLIME_IDLE_REGION
	if slime.velocity.length_squared() > 1.0:
		var frame := int(slime.phase * SLIME_CRAWL_REGIONS.size() / TAU) % SLIME_CRAWL_REGIONS.size()
		region = SLIME_CRAWL_REGIONS[frame]
	if slime.bite_time >= 0.0 and slime.bite_time < SLIME_BITE_WINDUP + SLIME_BITE_ACTIVE:
		if slime.bite_time < SLIME_BITE_WINDUP:
			region = SLIME_WINDUP_REGION
			var windup := slime.bite_time / SLIME_BITE_WINDUP
			size += Vector2(1.0, -1.4) * windup
		else:
			region = SLIME_BITE_REGION
			var snap := (slime.bite_time - SLIME_BITE_WINDUP) / SLIME_BITE_ACTIVE
			offset = slime.bite_direction * (3.0 * (1.0 - snap))
	var sprite := Rect2(-Vector2(size.x * 0.55, size.y), size)
	var tint := Color("#b5b4bf")
	if slime.hurt_flash > 0.0:
		tint = tint.lerp(Color("#ffe3cc"), slime.hurt_flash / SLIME_HURT_FLASH)
	draw_set_transform(ground + offset, 0.0, Vector2(slime.facing_x, 1.0))
	draw_texture_rect_region(SLIME, sprite, region, tint)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	for slime in enemies:
		draw_slime(slime)
	draw_hero()
	draw_health_bar(Rect2(244, 2, 59, 12), player_hp, PLAYER_MAX_HP, Color("#b35460"))
	draw_string(ThemeDB.fallback_font, Vector2(224, 11), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#f0dac2"))


func draw_health_bar(bounds: Rect2, hp: int, max_hp: int, color: Color) -> void:
	var inner := Rect2(bounds.position + bounds.size * Vector2(0.125, 0.3), bounds.size * Vector2(0.75, 0.4))
	draw_rect(inner.grow(0.2), Color("#211a28"))
	var segment := inner.size.x / max_hp
	for index in range(hp):
		var cell := Rect2(inner.position + Vector2(index * segment, 0), Vector2(segment - 0.45, inner.size.y))
		draw_rect(cell, color)
		draw_rect(Rect2(cell.position, Vector2(cell.size.x, 0.65)), color.lightened(0.25))
	draw_texture_rect(HEALTH_FRAME, bounds, false)
