extends Node2D

const Hero := preload("res://entities/hero.gd")
const DungeonRoom := preload("res://dungeon_room.gd")
const Slime := preload("res://entities/slime.gd")
const SPIDER_SCENE := preload("res://entities/spider/spider.tscn")
const SLIME_SCENE := preload("res://entities/slime.tscn")
const CHEST_SCENE := preload("res://interactables/chest.tscn")
const WALK_BOUNDS := Rect2(
	DungeonRoom.FLOOR_LEFT + 4, DungeonRoom.FLOOR_TOP + 2,
	DungeonRoom.FLOOR_WIDTH - 8, DungeonRoom.FLOOR_HEIGHT - 6
)
const ROOM_COUNT := 5
const CLEAR_REWARD := 5
const SHOP_SCENE_PATH := "res://locations/pre_boss_shop.tscn"
const LOCAL_DEBUG_SCRIPT := "res://local_debug/clear_enemies.gd"
const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const HEALTH_FRAME := preload("res://assets/ui/dungeon-health-frame.png")
const LEFT_SPAWNS := [Vector2(111, 72), Vector2(131, 91), Vector2(131, 112), Vector2(111, 128)]
const RIGHT_SPAWNS := [Vector2(209, 72), Vector2(189, 91), Vector2(189, 112), Vector2(209, 128)]



@export var boss_only := false

@onready var wave_director: WaveDirector = $WaveDirector
@onready var status: Label = $Status
@onready var dungeon_room: DungeonRoom = $DungeonRoom
@onready var hero: Hero = $Hero
@onready var enemies: Node2D = $Enemies
@onready var room_entities: Node2D = $RoomEntities

var random := RandomNumberGenerator.new()
var depth := 1
var living_enemies := 0
var boss: Slime
var active_chest: Chest
var room_position := Vector2i.ZERO
var visited_rooms: Array[Vector2i] = [Vector2i.ZERO]


func _ready() -> void:
	if OS.is_debug_build() and FileAccess.file_exists(LOCAL_DEBUG_SCRIPT):
		var local_debug := load(LOCAL_DEBUG_SCRIPT) as Script
		if local_debug != null and local_debug.can_instantiate():
			add_child(local_debug.new())
	add_to_group("play_bounds")
	random.randomize()
	hero.movement_bounds = WALK_BOUNDS
	hero.health_changed.connect(_on_hero_health_changed)
	GameState.weapon_changed.connect(_on_weapon_changed)
	if boss_only:
		depth = ROOM_COUNT
		$Guide.queue_free()
		$RoomEntities/StarterChest.queue_free()
		hero.place_at(Vector2(160, 133))
		dungeon_room.boss_entrance_direction = Vector2i.DOWN
		configure_exit()
		dungeon_room.generate_furnishings(random, true, true)
		spawn_boss(Vector2i.UP)
		update_status()
		return
	active_chest = $RoomEntities/StarterChest
	active_chest.mimic_spawned.connect(_on_starter_mimic_spawned)
	dungeon_room.floor_seed = random.randi()
	configure_exit()
	update_status()


func _physics_process(_delta: float) -> void:
	if boss_only or hero.hp == 0 or living_enemies > 0:
		return
	if depth == 1 and not hero.weapon_holder.has_weapon():
		return
	if is_instance_valid(active_chest) and active_chest.reward_pending:
		return
	if dungeon_room.get_exit_trigger().has_point(hero.position):
		enter_room()


func register_slime(slime: Slime) -> void:
	slime.movement_bounds = WALK_BOUNDS
	slime.defeated.connect(_on_slime_defeated.bind(slime))
	living_enemies += 1


func _on_slime_defeated(slime: Slime) -> void:
	_on_enemy_defeated(slime.global_position)


func _on_spawned_enemy_defeated(enemy: Node2D) -> void:
	_on_enemy_defeated(enemy.global_position)


func _on_enemy_defeated(world_position: Vector2) -> void:
	living_enemies -= 1
	if living_enemies == 0:
		if depth > 1 and not boss_only:
			GameState.add_coins(CLEAR_REWARD)
		spawn_chest.call_deferred(to_local(world_position), depth)
	update_status()


func spawn_chest(defeated_at: Vector2, room_depth: int) -> void:
	if depth != room_depth or is_instance_valid(active_chest):
		return
	var chest_bounds := WALK_BOUNDS.grow(-12.0)
	var chest := CHEST_SCENE.instantiate() as Chest
	chest.position = defeated_at.clamp(chest_bounds.position, chest_bounds.end)
	room_entities.add_child(chest)
	active_chest = chest
	if room_depth == 1:
		chest.mimic_spawned.connect(_on_starter_mimic_spawned)
	var sprite := chest.chest_sprite
	var full_scale := sprite.scale
	sprite.scale = Vector2.ZERO
	var pop := sprite.create_tween()
	pop.tween_property(sprite, "scale", full_scale, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_starter_mimic_spawned(mimic: Node) -> void:
	var chest_position := active_chest.position
	mimic.tree_exited.connect(_restore_starter_chest.bind(chest_position), CONNECT_ONE_SHOT)


func _restore_starter_chest(chest_position: Vector2) -> void:
	if is_inside_tree() and depth == 1 and hero.hp > 0 and not hero.weapon_holder.has_weapon():
		spawn_chest.call_deferred(chest_position, 1)


func get_play_bounds() -> Rect2:
	var floor := DungeonRoom.FLOOR
	return Rect2(to_global(floor.position), to_global(floor.end) - to_global(floor.position))


func _on_hero_health_changed(_hp: int) -> void:
	update_status()


func _on_weapon_changed(_weapon_id: StringName) -> void:
	update_status()


func configure_exit() -> void:
	var exit_direction := Vector2i.ZERO
	if depth < ROOM_COUNT:
		var available: Array[Vector2i] = []
		for direction in DIRECTIONS:
			if not visited_rooms.has(room_position + direction):
				available.append(direction)
		exit_direction = available[random.randi_range(0, available.size() - 1)]
	var kind := DungeonRoom.ExitKind.DOOR
	if depth == 1:
		kind = DungeonRoom.ExitKind.ARCHWAY
	elif depth == ROOM_COUNT - 1:
		kind = DungeonRoom.ExitKind.BOSS_GATE
	dungeon_room.set_exit_direction(exit_direction, kind)


func enter_room() -> void:
	if depth == ROOM_COUNT - 1:
		get_tree().change_scene_to_file(SHOP_SCENE_PATH)
		return
	if depth == 1:
		$Guide.queue_free()
	active_chest = null
	for node in get_children():
		if node.is_in_group("encounter") or node.is_in_group("loot"):
			node.queue_free()
	for entity in room_entities.get_children():
		room_entities.remove_child(entity)
		entity.queue_free()
	var direction: Vector2i = dungeon_room.exit_direction
	room_position += direction
	visited_rooms.append(room_position)
	depth += 1
	hero.place_at(WALK_BOUNDS.get_center() - Vector2(direction) * Vector2(60.2, 21))
	configure_exit()
	var right := direction.x > 0 if direction.x != 0 else random.randi_range(0, 1) == 1
	dungeon_room.generate_furnishings(random, right, false)
	spawn_slimes(right)
	spawn_spider()
	_spawn_ranged_wave(right)
	update_status()


func spawn_boss(direction: Vector2i) -> void:
	boss = SLIME_SCENE.instantiate() as Slime
	boss.name = "SlimeKing"
	boss.is_boss = true
	boss.position = WALK_BOUNDS.get_center() + Vector2(direction) * Vector2(32, 17)
	boss.health_changed.connect(queue_redraw)
	register_slime(boss)
	enemies.add_child(boss)


func spawn_slimes(right: bool) -> void:
	var near_side: Array = (RIGHT_SPAWNS if right else LEFT_SPAWNS).duplicate()
	var far_side: Array = (LEFT_SPAWNS if right else RIGHT_SPAWNS).duplicate()
	var count := 2 if depth == 2 else random.randi_range(2, mini(depth, 4))
	for index in range(count):
		var points := near_side if index % 2 == 0 else far_side
		var spawn_index := random.randi_range(0, points.size() - 1)
		var slime := SLIME_SCENE.instantiate() as Slime
		slime.position = points.pop_at(spawn_index)
		register_slime(slime)
		enemies.add_child(slime)


func spawn_spider() -> void:
	var spider := SPIDER_SCENE.instantiate() as Spider
	room_entities.add_child(spider)
	_register_spawned_enemy(spider)


func _spawn_ranged_wave(right: bool) -> void:
	var point := Vector2(195 if right else 125, 96)
	for enemy in wave_director.spawn_wave(room_entities, [to_global(point)], 25):
		_register_spawned_enemy(enemy)


func _register_spawned_enemy(enemy: Node2D) -> void:
	var health := enemy.get_node_or_null("HealthComponent") as HealthComponent
	if health != null:
		health.died.connect(_on_spawned_enemy_defeated.bind(enemy), CONNECT_ONE_SHOT)
		living_enemies += 1


func update_status() -> void:
	dungeon_room.cleared = living_enemies == 0
	dungeon_room.queue_redraw()
	var instruction := "Space: attack   Enemies left: %d" % living_enemies
	if living_enemies == 0:
		instruction = "Dungeon cleared" if depth == ROOM_COUNT else "Cleared   Enter the open door"
		if depth == ROOM_COUNT - 1:
			instruction = "Cleared   Enter the merchant room"
	if depth == 1:
		instruction = "Take the archway" if hero.weapon_holder.has_weapon() else "E: Open chest and take weapon"
	elif depth == ROOM_COUNT and living_enemies > 0:
		instruction = "Slime King   Space: attack"
	if hero.hp == 0:
		instruction = "Defeated   R: restart"
	status.text = "Room %d/%d    |    %s" % [depth, ROOM_COUNT, instruction]
	queue_redraw()


func _draw() -> void:
	if is_instance_valid(boss) and boss.hp > 0:
		draw_health_bar(Rect2(100, 159, 120, 15), boss.hp, boss.max_hp, Color("#e24453"))


func draw_health_bar(bounds: Rect2, hp: float, max_hp: int, color: Color) -> void:
	var inner := Rect2(bounds.position + bounds.size * Vector2(0.125, 0.3), bounds.size * Vector2(0.75, 0.4))
	draw_rect(inner.grow(0.2), Color("#211a28"))
	var segment := inner.size.x / max_hp
	for index in range(ceili(hp)):
		var fill := minf(hp - index, 1.0)
		var cell := Rect2(inner.position + Vector2(index * segment, 0), Vector2((segment - 0.45) * fill, inner.size.y))
		draw_rect(cell, color)
		draw_rect(Rect2(cell.position, Vector2(cell.size.x, 0.65)), color.lightened(0.25))
	draw_texture_rect(HEALTH_FRAME, bounds, false)
