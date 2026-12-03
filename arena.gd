extends Node2D

const FLOOR := Rect2(16, 34, 288, 130)
const LEFT_DOOR := Rect2(56, 34, 24, 10)
const RIGHT_DOOR := Rect2(240, 34, 24, 10)
const PLAYER_HALF_SIZE := 4.0
const SPEED := 100.0
const ATTACK_RANGE := 26.0
const ATTACK_DURATION := 0.24
const SWORD := preload("res://assets/Weapons/wooden sword.png")

@onready var status: Label = $Status
@onready var dungeon_room = $DungeonRoom

var player := Vector2(160, 138)
var enemy := Vector2(160, 80)
var enemy_alive := true
var depth := 1
var attack_flash := 0.0
var attack_timer := 0.0
var facing := Vector2.RIGHT


func _ready() -> void:
	update_status()


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction != Vector2.ZERO:
		facing = direction.normalized()
	move_player(direction * SPEED * delta)
	attack_flash = maxf(0.0, attack_flash - delta)
	attack_timer = maxf(0.0, attack_timer - delta)

	if not enemy_alive:
		if LEFT_DOOR.has_point(player):
			enter_room(false)
		elif RIGHT_DOOR.has_point(player):
			enter_room(true)
	queue_redraw()


func move_player(motion: Vector2) -> void:
	var margin := Vector2.ONE * PLAYER_HALF_SIZE
	var target := (player + motion).clamp(FLOOR.position + margin, FLOOR.end - margin)
	var obstacles: Array[Rect2] = dungeon_room.get_obstacle_bounds()
	player.x = stop_at_obstacles(target.x, 0, obstacles)
	player.y = stop_at_obstacles(target.y, 1, obstacles)


func stop_at_obstacles(target: float, axis: int, obstacles: Array[Rect2]) -> float:
	var start := player[axis]
	var cross_axis := 1 - axis
	for obstacle in obstacles:
		var bounds := obstacle.grow(PLAYER_HALF_SIZE)
		if player[cross_axis] <= bounds.position[cross_axis] or player[cross_axis] >= bounds.end[cross_axis]:
			continue
		if start <= bounds.position[axis] and target > bounds.position[axis]:
			target = bounds.position[axis]
		elif start >= bounds.end[axis] and target < bounds.end[axis]:
			target = bounds.end[axis]
	return target


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		attack_flash = 0.12
		attack_timer = ATTACK_DURATION
		apply_sword_hit()


func apply_sword_hit() -> void:
	var barrels: Array[Rect2] = dungeon_room.intact_barrels.duplicate()
	for barrel in barrels:
		if sword_reaches(barrel.get_center()):
			dungeon_room.break_barrel(barrel)
	if enemy_alive and sword_reaches(enemy):
		enemy_alive = false
		update_status()


func sword_reaches(target: Vector2) -> bool:
	var offset := target - player
	return offset.length_squared() <= ATTACK_RANGE * ATTACK_RANGE and facing.dot(offset.normalized()) >= 0.45


func enter_room(right: bool) -> void:
	depth += 1
	player = Vector2(160, 138)
	enemy = Vector2(224, 72) if right else Vector2(96, 72)
	dungeon_room.route = 2 if right else 1
	dungeon_room.reset_barrels()
	enemy_alive = true
	update_status()


func update_status() -> void:
	dungeon_room.cleared = not enemy_alive
	dungeon_room.queue_redraw()
	var instruction := "Arrows: move   Space: attack" if enemy_alive else "Cleared   Choose a door: left or right"
	status.text = "Room %d    |    %s" % [depth, instruction]


func draw_sword() -> void:
	var base_angle := atan2(facing.y, facing.x) + PI * 0.75
	var swing_progress := 1.0 - attack_timer / ATTACK_DURATION
	var swing_angle := sin(swing_progress * PI) * 0.85 if attack_timer > 0.0 else 0.0
	draw_set_transform(player.round() + facing * 3.0, base_angle + swing_angle, Vector2.ONE)
	draw_texture_rect(SWORD, Rect2(-12, -12, 24, 24), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	if enemy_alive:
		draw_rect(Rect2(enemy.round() - Vector2(5, 5), Vector2(10, 10)), Color("#f06b75"))
	if attack_flash > 0.0:
		draw_circle(player.round(), ATTACK_RANGE, Color("#e9cf91"), false, 1.0)
	draw_rect(Rect2(player.round() - Vector2(4, 4), Vector2(8, 8)), Color("#f8e7bb"))
	draw_sword()
