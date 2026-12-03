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
const SWORD := preload("res://assets/Weapons/wooden sword.png")
const SLIME_SPEED := 12.0
const SLIME_ACCELERATION := 20.0
const SLIME_SLOWDOWN_DISTANCE := 12.0
const SLIME_STOP_DISTANCE := 13.0
const SLIME := preload("res://assets/enemies/exec-e83dee09-a02a-4a3d-ac42-df920d34a400.png")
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

	func _init(spawn: Vector2) -> void:
		position = spawn


@onready var status: Label = $Status
@onready var dungeon_room = $DungeonRoom

var random := RandomNumberGenerator.new()
var player := PLAYER_SPAWN
var enemies: Array[SlimeState] = []
var depth := 1
var attack_cooldown := 0.0
var attack_timer := 0.0
var facing := Vector2.RIGHT


func _ready() -> void:
	random.randomize()
	enemies.append(SlimeState.new(Vector2(160, 80)))
	update_status()


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction != Vector2.ZERO:
		facing = direction.normalized()
	var obstacles: Array[Rect2] = dungeon_room.get_obstacle_bounds()
	player = move_on_floor(player, direction * SPEED * delta, obstacles)
	for slime in enemies:
		move_slime(slime, delta, obstacles)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	attack_timer = maxf(0.0, attack_timer - delta)

	if enemies.is_empty():
		if LEFT_DOOR.has_point(player):
			enter_room(false)
		elif RIGHT_DOOR.has_point(player):
			enter_room(true)
	queue_redraw()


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
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		if attack_cooldown > 0.0:
			return
		attack_cooldown = ATTACK_COOLDOWN
		attack_timer = ATTACK_DURATION
		apply_sword_hit()


func apply_sword_hit() -> void:
	var barrels: Array[Rect2] = dungeon_room.intact_barrels.duplicate()
	for barrel in barrels:
		if sword_reaches(barrel.get_center()):
			dungeon_room.break_barrel(barrel)
	var defeated := false
	for index in range(enemies.size() - 1, -1, -1):
		if sword_reaches(enemies[index].position):
			enemies.remove_at(index)
			defeated = true
	if defeated:
		update_status()


func sword_reaches(target: Vector2) -> bool:
	var offset := target - player
	return offset.length_squared() <= ATTACK_RANGE * ATTACK_RANGE and facing.dot(offset.normalized()) >= cos(ATTACK_HALF_ANGLE)


func enter_room(right: bool) -> void:
	depth += 1
	player = PLAYER_SPAWN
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
	status.text = "Room %d    |    %s" % [depth, instruction]


func draw_sword() -> void:
	var base_angle := atan2(facing.y, facing.x) + PI * 0.75
	var swing_progress := 1.0 - attack_timer / ATTACK_DURATION
	var swing_angle := sin(swing_progress * PI) * 0.85 if attack_timer > 0.0 else 0.0
	draw_set_transform(player.round() + facing * 3.0, base_angle + swing_angle, Vector2.ONE)
	draw_texture_rect(SWORD, Rect2(-12, -12, 24, 24), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_slime(slime: SlimeState) -> void:
	var ground := slime.position + Vector2(0, 5)
	var size := Vector2(20.0 + slime.squash * 1.3, 12.0 - slime.squash * 0.85)
	draw_set_transform(ground, 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2(0, -1), 10.0 + slime.squash * 0.5, Color("#16132166"))
	draw_circle(Vector2(0, -2), 7.5 + slime.squash * 0.5, Color("#15112166"))
	draw_set_transform(Vector2.ZERO)
	var sprite := Rect2(-Vector2(size.x * 0.55, size.y), size)
	var region := SLIME_IDLE_REGION
	if slime.velocity.length_squared() > 1.0:
		var frame := int(slime.phase * SLIME_CRAWL_REGIONS.size() / TAU) % SLIME_CRAWL_REGIONS.size()
		region = SLIME_CRAWL_REGIONS[frame]
	draw_set_transform(ground, 0.0, Vector2(slime.facing_x, 1.0))
	draw_texture_rect_region(SLIME, sprite, region, Color("#b5b4bf"))
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	for slime in enemies:
		draw_slime(slime)
	draw_rect(Rect2(player.round() - Vector2(4, 4), Vector2(8, 8)), Color("#f8e7bb"))
	draw_sword()
