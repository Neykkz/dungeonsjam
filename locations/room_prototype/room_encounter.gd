extends Node2D

const DungeonRoom := preload("res://locations/dungeon_room.gd")
const EnemySpawnPoint := preload("res://locations/room_prototype/enemy_spawn_point.gd")
const Slime := preload("res://entities/slime/slime.gd")

@export var lock_doors := true

@onready var _room := get_parent() as DungeonRoom

var _started := false
var _enemies_left := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED


func activate(movement_bounds: Rect2) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	add_to_group(SpawnUtils.WORLD_GROUP)
	if _started:
		return

	_started = true
	for child in get_children():
		var point := child as EnemySpawnPoint
		if point != null and point.enemy_scene != null:
			_spawn_enemy(point, movement_bounds)
	_update_doors()


func deactivate() -> void:
	remove_from_group(SpawnUtils.WORLD_GROUP)
	process_mode = Node.PROCESS_MODE_DISABLED
	for child in get_children():
		if child.is_in_group(&"encounter") or child.is_in_group(&"enemy_projectile"):
			child.queue_free()


func _spawn_enemy(point: EnemySpawnPoint, movement_bounds: Rect2) -> void:
	var enemy := point.enemy_scene.instantiate()
	var health := enemy.get_node_or_null("HealthComponent") as HealthComponent
	if not enemy is Node2D or health == null:
		push_error("Сцена противника должна содержать Node2D и HealthComponent: %s" % point.enemy_scene.resource_path)
		enemy.free()
		return

	enemy.position = point.position
	if enemy is Slime:
		enemy.movement_bounds = movement_bounds
	_enemies_left += 1
	health.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)
	add_child(enemy)


func _on_enemy_died() -> void:
	_enemies_left -= 1
	_update_doors()


func _update_doors() -> void:
	_room.cleared = _enemies_left == 0
	_room.queue_redraw()
