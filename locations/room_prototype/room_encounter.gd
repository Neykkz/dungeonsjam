extends Node2D

const DungeonRoom := preload("res://locations/dungeon_room.gd")
const EnemySpawnPoint := preload("res://locations/room_prototype/enemy_spawn_point.gd")
const Slime := preload("res://entities/slime/slime.gd")
const STARTER_CHEST_SCENE := preload("res://interactables/chest.tscn")
const VICTORY_SCENE := preload("res://ui/victory_screen.tscn")
const ScreenFade := preload("res://ui/screen_fade.gd")
const Hero := preload("res://entities/hero/hero.gd")
const SPAWNED_ENEMY_GROUP := &"room_spawned_enemy"

@export var lock_doors := true
@export var require_starter_chest := false
@export var required_pickup: WeaponPickup
@export var required_audience: Queen
@export var completion_reward: PackedScene
@export var skip_if_weapon_unlocked: StringName
@export var finishes_run := false
@export var victory_comic: PackedScene

@onready var _room := get_parent() as DungeonRoom

var _started := false
var _enemies_left := 0
var _waiting_for_reward := false
var _waiting_for_pickup := false
var has_chests := false
var waiting_for_weapon := false
var waiting_for_audience: bool:
	get:
		return required_audience != null and required_audience.has_pending_audience()


func has_live_enemies() -> bool:
	return _enemies_left > 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	if required_pickup != null:
		_waiting_for_pickup = true
		required_pickup.collected.connect(_on_required_pickup_collected, CONNECT_ONE_SHOT)
	if required_audience != null:
		required_audience.audience_finished.connect(_update_doors, CONNECT_ONE_SHOT)
	for child in get_children():
		if child is Chest:
			_register_chest(child)
	GameState.weapon_changed.connect(_on_weapon_changed)


func activate(movement_bounds: Rect2) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	add_to_group(SpawnUtils.WORLD_GROUP)
	if _started:
		return

	_started = true
	if _waiting_for_reward:
		_update_doors()
		return
	if skip_if_weapon_unlocked != &"" and GameState.is_weapon_unlocked(skip_if_weapon_unlocked):
		_update_doors()
		return
	var corner := to_local(_room.to_global(movement_bounds.position))
	var local_bounds := Rect2(corner, to_local(_room.to_global(movement_bounds.end)) - corner)
	for child in get_children():
		var point := child as EnemySpawnPoint
		if point != null and point.enemy_scene != null:
			_spawn_enemy(point, local_bounds)
	_sync_chest_availability()
	_update_doors()


func deactivate() -> void:
	remove_from_group(SpawnUtils.WORLD_GROUP)
	process_mode = Node.PROCESS_MODE_DISABLED
	for child in get_children():
		if child.is_in_group(&"encounter") or child.is_in_group(&"enemy_projectile"):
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
	if _enemies_left == 0 and not finishes_run and completion_reward != null:
		_waiting_for_reward = true
		_spawn_completion_reward.call_deferred(enemy.position)
	_sync_chest_availability()
	_update_doors()
	if _enemies_left != 0:
		return
	if finishes_run:
		_show_victory.call_deferred()


func _spawn_completion_reward(position_in_room: Vector2) -> void:
	var reward := completion_reward.instantiate() as Node2D
	var bounds := DungeonRoom.FLOOR.grow(-9.0)
	reward.position = position_in_room.clamp(bounds.position, bounds.end)
	if reward is Chest:
		_register_chest(reward)
	if reward is WeaponPickup:
		reward.collected.connect(_on_reward_collected, CONNECT_ONE_SHOT)
	else:
		_waiting_for_reward = false
	add_child(reward)
	_update_doors()


func _on_reward_collected(_weapon: WeaponData) -> void:
	_waiting_for_reward = false
	_update_doors()


func _on_required_pickup_collected(_weapon: WeaponData) -> void:
	_waiting_for_pickup = false
	_update_doors()


func _show_victory() -> void:
	await get_tree().create_timer(0.15, false).timeout
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var hero := get_tree().get_first_node_in_group(&"dungeon_hero") as Hero
	if is_instance_valid(hero) and hero.hp > 0:
		var tree := get_tree()
		tree.paused = true
		GameAudio.play_cue(&"victory")
		var curtain := await ScreenFade.to_black(tree.current_scene)
		if victory_comic != null:
			tree.paused = false
			if tree.change_scene_to_packed(victory_comic) == OK:
				return
		add_child(VICTORY_SCENE.instantiate())
		curtain.queue_free()


func _register_chest(chest: Chest) -> void:
	has_chests = true
	if require_starter_chest:
		chest.mimic_spawned.connect(_on_starter_mimic_spawned.bind(chest.position))


func _sync_chest_availability() -> void:
	var available := _enemies_left == 0
	for chest in get_children():
		if chest is Chest:
			chest.visible = available
			chest.set_deferred("process_mode", Node.PROCESS_MODE_INHERIT if available else Node.PROCESS_MODE_DISABLED)


func _on_starter_mimic_spawned(mimic: Node, chest_position: Vector2) -> void:
	mimic.tree_exited.connect(_replace_starter_chest.bind(chest_position), CONNECT_DEFERRED | CONNECT_ONE_SHOT)


func _replace_starter_chest(chest_position: Vector2) -> void:
	if not is_inside_tree() or is_queued_for_deletion() or GameState.player_health <= 0:
		return
	var chest := STARTER_CHEST_SCENE.instantiate() as Chest
	chest.position = chest_position
	chest.keep_loot_in_room = true
	_register_chest(chest)
	add_child(chest)
	_sync_chest_availability()


func _on_weapon_changed(_weapon_id: StringName) -> void:
	if _started and has_chests:
		_update_doors()


func _update_doors() -> void:
	if not is_inside_tree():
		return
	var hero := get_tree().get_first_node_in_group(&"dungeon_hero") as Hero
	waiting_for_weapon = _waiting_for_pickup or _waiting_for_reward or (_enemies_left == 0 and has_chests and is_instance_valid(hero) \
		and hero.weapon_holder.get_weapon_data(GameState.equipped_weapon_id) == null)
	_room.cleared = _enemies_left == 0 and not waiting_for_weapon and not waiting_for_audience and not finishes_run
	_room.queue_redraw()
