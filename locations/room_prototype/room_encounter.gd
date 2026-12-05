extends Node2D

const DungeonRoom := preload("res://locations/dungeon_room.gd")
const EnemySpawnPoint := preload("res://locations/room_prototype/enemy_spawn_point.gd")
const Slime := preload("res://entities/slime/slime.gd")
const STARTER_CHEST_SCENE := preload("res://interactables/chest.tscn")
const VICTORY_SCENE := preload("res://ui/victory_screen.tscn")
const Hero := preload("res://entities/hero/hero.gd")
const SPAWNED_ENEMY_GROUP := &"room_spawned_enemy"

@export var lock_doors := true
@export var require_starter_chest := false
@export var completion_reward: PackedScene
@export var skip_if_weapon_unlocked: StringName
@export var finishes_run := false

@onready var _room := get_parent() as DungeonRoom

var _started := false
var _enemies_left := 0
var waiting_for_starter_chest := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	waiting_for_starter_chest = require_starter_chest
	if require_starter_chest:
		_connect_starter_chest($StarterChest)


func activate(movement_bounds: Rect2) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	add_to_group(SpawnUtils.WORLD_GROUP)
	if _started:
		return

	_started = true
	if skip_if_weapon_unlocked != &"" and GameState.is_weapon_unlocked(skip_if_weapon_unlocked):
		_update_doors()
		return
	var corner := to_local(_room.to_global(movement_bounds.position))
	var local_bounds := Rect2(corner, to_local(_room.to_global(movement_bounds.end)) - corner)
	for child in get_children():
		var point := child as EnemySpawnPoint
		if point != null and point.enemy_scene != null:
			_spawn_enemy(point, local_bounds)
	_update_doors()


func deactivate() -> void:
	remove_from_group(SpawnUtils.WORLD_GROUP)
	process_mode = Node.PROCESS_MODE_DISABLED
	for child in get_children():
		if child.is_in_group(&"encounter") or child.is_in_group(&"enemy_projectile") or child.is_in_group(&"player_attack"):
			child.queue_free()


func reset_enemies() -> void:
	_started = false
	_enemies_left = 0
	for child in get_children():
		if child.is_in_group(SPAWNED_ENEMY_GROUP) or child is Coin:
			child.queue_free()


func _spawn_enemy(point: EnemySpawnPoint, movement_bounds: Rect2) -> void:
	var enemy := point.enemy_scene.instantiate()
	var health := enemy.get_node_or_null("HealthComponent") as HealthComponent
	if not enemy is Node2D or health == null:
		push_error("Сцена противника должна содержать Node2D и HealthComponent: %s" % point.enemy_scene.resource_path)
		enemy.free()
		return

	enemy.position = point.position
	if enemy is Slime or enemy is ExcaliburKnight:
		enemy.movement_bounds = movement_bounds
	var coin_drop := enemy.get_node_or_null("CoinDropComponent") as CoinDropComponent
	if coin_drop != null and point.coin_count >= 0:
		coin_drop.coin_count = point.coin_count
	enemy.add_to_group(SPAWNED_ENEMY_GROUP)
	_enemies_left += 1
	health.died.connect(_on_enemy_died.bind(enemy), CONNECT_ONE_SHOT)
	add_child(enemy)


func _on_enemy_died(enemy: Node2D) -> void:
	_enemies_left -= 1
	_update_doors()
	if _enemies_left != 0:
		return
	if finishes_run:
		_show_victory.call_deferred()
	elif completion_reward != null:
		_spawn_completion_reward.call_deferred(enemy.position)


func _spawn_completion_reward(position_in_room: Vector2) -> void:
	var reward := completion_reward.instantiate() as Node2D
	reward.position = position_in_room
	add_child(reward)


func _show_victory() -> void:
	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var hero := get_tree().get_first_node_in_group(&"dungeon_hero") as Hero
	if is_instance_valid(hero) and hero.hp > 0:
		GameAudio.play_cue(&"victory")
		add_child(VICTORY_SCENE.instantiate())


func _connect_starter_chest(chest: Chest) -> void:
	chest.mimic_spawned.connect(_on_starter_mimic_spawned.bind(chest.position))
	chest.loot_revealed.connect(_on_starter_loot_revealed, CONNECT_ONE_SHOT)


func _on_starter_loot_revealed() -> void:
	waiting_for_starter_chest = false
	_update_doors()


func _on_starter_mimic_spawned(mimic: Node, chest_position: Vector2) -> void:
	mimic.tree_exited.connect(_replace_starter_chest.bind(chest_position), CONNECT_DEFERRED | CONNECT_ONE_SHOT)


func _replace_starter_chest(chest_position: Vector2) -> void:
	if not is_inside_tree() or GameState.player_health <= 0 or not waiting_for_starter_chest:
		return
	var chest := STARTER_CHEST_SCENE.instantiate() as Chest
	chest.position = chest_position
	chest.keep_loot_in_room = true
	_connect_starter_chest(chest)
	add_child(chest)


func _update_doors() -> void:
	_room.cleared = _enemies_left == 0 and not waiting_for_starter_chest and not finishes_run
	_room.queue_redraw()
