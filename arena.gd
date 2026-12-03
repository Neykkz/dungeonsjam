extends Node2D

const FLOOR := Rect2(16, 34, 288, 130)
const LEFT_DOOR := Rect2(56, 34, 24, 10)
const RIGHT_DOOR := Rect2(240, 34, 24, 10)
const PLAYER_HALF_SIZE := 4.0
const SPEED := 100.0
const ATTACK_RANGE := 26.0
const ATTACK_DURATION := 0.24
const SWORD := preload("res://assets/Weapons/wooden sword.png")

@export_group("Chest Drop")
## Сцена сундука, которая появляется на месте убитого моба.
@export var chest_scene: PackedScene
## Включает/выключает выпадение сундука с моба.
@export var spawn_chest_on_kill: bool = true
## Шанс выпадения сундука (1.0 = 100%).
@export_range(0.0, 1.0, 0.01) var chest_spawn_chance: float = 1.0

@onready var status: Label = $Status
@onready var dungeon_room = $DungeonRoom
@onready var player_body: CharacterBody2D = $PlayerBody
@onready var weapon_controller: WeaponController = $PlayerBody/WeaponController
@onready var enemy_target: EnemyTarget = $EnemyTarget

var player := Vector2(160, 138)
var enemy_alive := true
var depth := 1
var attack_flash := 0.0
var attack_timer := 0.0
var facing := Vector2.RIGHT
var active_chest: TreasureChest


func _ready() -> void:
	add_to_group("play_bounds")
	player_body.position = player
	enemy_target.position = Vector2(160, 80)
	enemy_target.died.connect(_on_enemy_died)
	update_status()


## Мировые границы игровой зоны. Пицца использует их для отскока от стен.
func get_play_bounds() -> Rect2:
	return Rect2(to_global(FLOOR.position), FLOOR.size * global_scale)


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction != Vector2.ZERO:
		facing = direction.normalized()
	move_player(direction * SPEED * delta)
	player_body.position = player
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
	if is_instance_valid(active_chest):
		var chest_local := to_local(active_chest.global_position)
		obstacles.append(Rect2(chest_local + Vector2(-12, -6), Vector2(24, 18)))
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
		if not weapon_controller.try_attack():
			apply_sword_hit()


func apply_sword_hit() -> void:
	var barrels: Array[Rect2] = dungeon_room.intact_barrels.duplicate()
	for barrel in barrels:
		if sword_reaches(barrel.get_center()):
			dungeon_room.break_barrel(barrel)
	if enemy_alive and sword_reaches(enemy_target.position):
		enemy_target.take_damage(9999.0)


func _on_enemy_died(world_position: Vector2) -> void:
	if not enemy_alive:
		return
	enemy_alive = false
	update_status()
	_spawn_chest_at.call_deferred(world_position)


func _spawn_chest_at(world_position: Vector2) -> void:
	if not spawn_chest_on_kill or chest_scene == null:
		return
	if randf() >= chest_spawn_chance:
		return

	var chest := chest_scene.instantiate() as TreasureChest
	if chest == null:
		return
	var container := get_tree().current_scene
	if container == null:
		container = self
	container.add_child(chest)
	chest.global_position = world_position
	chest.scale = Vector2.ZERO
	active_chest = chest

	# Мягкое появление: scale 0 -> 1 с небольшим отскоком.
	var tween := create_tween()
	tween.tween_property(chest, "scale", Vector2(1.08, 1.08), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(chest, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_SINE)


func _clear_encounter() -> void:
	if is_instance_valid(active_chest):
		active_chest.queue_free()
	active_chest = null
	for node in get_tree().get_nodes_in_group("loot"):
		node.queue_free()
	for node in get_tree().get_nodes_in_group("player_attack"):
		node.queue_free()


func sword_reaches(target: Vector2) -> bool:
	var offset := target - player
	return offset.length_squared() <= ATTACK_RANGE * ATTACK_RANGE and facing.dot(offset.normalized()) >= 0.45


func enter_room(right: bool) -> void:
	depth += 1
	_clear_encounter()
	player = Vector2(160, 138)
	player_body.position = player
	enemy_target.reset_target(Vector2(224, 72) if right else Vector2(96, 72))
	dungeon_room.route = 2 if right else 1
	dungeon_room.reset_barrels()
	enemy_alive = true
	update_status()


func update_status() -> void:
	dungeon_room.cleared = not enemy_alive
	dungeon_room.queue_redraw()
	var instruction := "Arrows: move   Space: attack   E: interact" if enemy_alive else "Cleared   E: interact   Door: left or right"
	status.text = "Room %d    |    %s" % [depth, instruction]


func draw_sword() -> void:
	if weapon_controller.has_custom_weapon():
		return
	var base_angle := atan2(facing.y, facing.x) + PI * 0.75
	var swing_progress := 1.0 - attack_timer / ATTACK_DURATION
	var swing_angle := sin(swing_progress * PI) * 0.85 if attack_timer > 0.0 else 0.0
	draw_set_transform(player.round() + facing * 3.0, base_angle + swing_angle, Vector2.ONE)
	draw_texture_rect(SWORD, Rect2(-12, -12, 24, 24), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	if attack_flash > 0.0:
		draw_circle(player.round(), ATTACK_RANGE, Color("#e9cf91"), false, 1.0)
	draw_rect(Rect2(player.round() - Vector2(4, 4), Vector2(8, 8)), Color("#f8e7bb"))
	draw_sword()
