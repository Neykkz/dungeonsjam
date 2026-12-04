extends Node2D

const Hero := preload("res://entities/hero/hero.gd")
const DungeonRoom := preload("res://locations/dungeon_room.gd")
const Furnishings := preload("res://locations/room_furnishings.gd")
const Slime := preload("res://entities/slime/slime.gd")
const SLIME_SCENE := preload("res://entities/slime/slime.tscn")
const MAGE_SCENE := preload("res://entities/fire_mage/fire_mage.tscn")
const GHOST_SCENE := preload("res://entities/ghost.tscn")
const SPIDER_SCENE := preload("res://entities/spider/spider.tscn")
const THREAD_SPIDER_SCENE := preload("res://entities/thread_spider/thread_spider.tscn")
const KNIGHT_SCENE := preload("res://entities/excalibur_knight/excalibur_knight.tscn")
const STONE_SCENE := preload("res://interactables/excalibur_stone.tscn")
const CHEST_SCENE := preload("res://interactables/chest.tscn")
const WALK_BOUNDS := Rect2(
	DungeonRoom.FLOOR_LEFT + 4, DungeonRoom.FLOOR_TOP + 2,
	DungeonRoom.FLOOR_WIDTH - 8, DungeonRoom.FLOOR_HEIGHT - 6
)
const ROOM_COUNT := preload("res://autoload/game_state.gd").ROOM_COUNT
const LAST_COMBAT_ROOM := preload("res://autoload/game_state.gd").SHOP_ROOM - 1
const KNIGHT_ROOM := 6
const COMBAT_LAYOUTS: Array[Furnishings.Layout] = [
	Furnishings.Layout.STORAGE, Furnishings.Layout.RUINS, Furnishings.Layout.CHAPEL,
	Furnishings.Layout.ARMORY, Furnishings.Layout.CRYPT,
]
const CLEAR_REWARD := 5
const VICTORY_SCENE := preload("res://ui/victory_screen.tscn")
const SHOP_SCENE_PATH := "res://locations/pre_boss_shop.tscn"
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
var _remaining_layouts := COMBAT_LAYOUTS.duplicate()
var depth := 1
var living_enemies := 0
var boss: Slime
var knight: ExcaliburKnight
var knight_reward_pending := false
var victory_pending := false
var active_chest: Chest
var room_position := Vector2i.ZERO
var visited_rooms: Array[Vector2i] = [Vector2i.ZERO]


func _ready() -> void:
	add_to_group("play_bounds")
	random.randomize()
	hero.movement_bounds = WALK_BOUNDS
	hero.health_changed.connect(_on_hero_health_changed)
	GameState.weapon_changed.connect(_on_weapon_changed)
	if boss_only:
		depth = ROOM_COUNT
		$Queen.queue_free()
		$RoomEntities/StarterChest.queue_free()
		hero.place_at(Vector2(DungeonRoom.CENTER_X, DungeonRoom.FLOOR_BOTTOM - 28.0))
		dungeon_room.boss_entrance_direction = Vector2i.DOWN
		configure_exit()
		spawn_boss(Vector2i.UP)
		_furnish_room(Furnishings.Layout.DUEL, false)
		update_status()
		return
	active_chest = $RoomEntities/StarterChest
	active_chest.mimic_spawned.connect(_on_starter_mimic_spawned)
	configure_exit()
	_furnish_room(Furnishings.Layout.STARTER, false)
	update_status()


func _physics_process(_delta: float) -> void:
	if boss_only or hero.hp == 0 or living_enemies > 0 or knight_reward_pending:
		return
	if depth == 1 and not hero.weapon_holder.has_weapon():
		return
	if is_instance_valid(active_chest) and active_chest.reward_pending:
		return
	if dungeon_room.get_exit_trigger().has_point(hero.position):
		enter_room()


func register_enemy(enemy: Slime) -> void:
	enemy.movement_bounds = WALK_BOUNDS
	enemy.defeated.connect(_on_enemy_defeated.bind(enemy))
	living_enemies += 1


func _on_enemy_defeated(enemy: Node2D) -> void:
	living_enemies -= 1
	if living_enemies == 0:
		if boss_only:
			_show_victory.call_deferred()
		else:
			GameAudio.play_cue(&"room_clear")
			if depth > 1:
				GameState.add_coins(CLEAR_REWARD)
			if enemy == knight:
				_spawn_knight_reward.call_deferred(to_local(enemy.global_position))
			else:
				spawn_chest.call_deferred(to_local(enemy.global_position), depth)
	update_status()


func _spawn_knight_reward(defeated_at: Vector2) -> void:
	var stone := STONE_SCENE.instantiate() as WeaponPickup
	var bounds := WALK_BOUNDS.grow(-9.0)
	stone.position = defeated_at.clamp(bounds.position, bounds.end)
	stone.collected.connect(_on_knight_reward_collected, CONNECT_ONE_SHOT)
	room_entities.add_child(stone)


func _on_knight_reward_collected(_weapon: WeaponData) -> void:
	knight_reward_pending = false
	update_status()


func spawn_chest(defeated_at: Vector2, room_depth: int) -> void:
	if depth != room_depth or is_instance_valid(active_chest) or not room_entities.is_inside_tree():
		return
	var chest_bounds := WALK_BOUNDS.grow(-12.0)
	var chest := CHEST_SCENE.instantiate() as Chest
	chest.position = defeated_at.clamp(chest_bounds.position, chest_bounds.end)
	chest.animate_spawn = true
	if room_depth == 1:
		chest.mimic_spawned.connect(_on_starter_mimic_spawned)
	room_entities.add_child(chest)
	active_chest = chest


func _on_starter_mimic_spawned(mimic: Node) -> void:
	var chest_position := active_chest.position
	mimic.tree_exited.connect(_restore_starter_chest.bind(chest_position), CONNECT_ONE_SHOT)


func _restore_starter_chest(chest_position: Vector2) -> void:
	if is_inside_tree() and depth == 1 and hero.hp > 0 and not hero.weapon_holder.has_weapon():
		spawn_chest.call_deferred(chest_position, 1)


func get_play_bounds() -> Rect2:
	var room_floor := DungeonRoom.FLOOR
	return Rect2(to_global(room_floor.position), to_global(room_floor.end) - to_global(room_floor.position))


func _on_hero_health_changed(_hp: int) -> void:
	update_status()


func _on_weapon_changed(_weapon_id: StringName) -> void:
	update_status()


func configure_exit() -> void:
	var exit_direction := Vector2i.ZERO
	if depth <= LAST_COMBAT_ROOM:
		var available: Array[Vector2i] = []
		for direction in DIRECTIONS:
			if not visited_rooms.has(room_position + direction):
				available.append(direction)
		if available.is_empty():
			available.assign(DIRECTIONS)
		exit_direction = available[random.randi_range(0, available.size() - 1)]
	var kind := DungeonRoom.ExitKind.DOOR
	if depth == 1:
		kind = DungeonRoom.ExitKind.ARCHWAY
	elif depth == LAST_COMBAT_ROOM:
		kind = DungeonRoom.ExitKind.BOSS_GATE
	dungeon_room.set_exit_direction(exit_direction, kind)


func enter_room() -> void:
	if depth == LAST_COMBAT_ROOM:
		var error := get_tree().change_scene_to_file(SHOP_SCENE_PATH)
		if error != OK:
			status.text = "Не удалось войти к торговцу"
		return
	if depth == 1:
		$Queen.queue_free()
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
	var layout := Furnishings.Layout.DUEL
	if depth == KNIGHT_ROOM:
		spawn_knight(direction)
	else:
		spawn_enemies(right)
		if depth >= 3:
			spawn_reinforcements(right)
		layout = _remaining_layouts.pop_at(random.randi_range(0, _remaining_layouts.size() - 1))
	_furnish_room(layout, random.randf() < 0.5)
	update_status()


func _furnish_room(layout: Furnishings.Layout, mirrored: bool) -> void:
	var occupied: Array[Vector2] = [hero.position]
	if layout == Furnishings.Layout.STARTER:
		occupied.append(active_chest.position)
		occupied.append($Queen.position)
	for enemy in enemies.get_children():
		if enemy is Node2D:
			occupied.append(to_local(enemy.global_position))
	dungeon_room.generate_furnishings(random, layout, mirrored, occupied)


func spawn_knight(direction: Vector2i) -> void:
	knight = KNIGHT_SCENE.instantiate() as ExcaliburKnight
	knight.position = WALK_BOUNDS.get_center() + Vector2(direction) * Vector2(39, 13)
	knight.movement_bounds = WALK_BOUNDS
	knight_reward_pending = true
	enemies.add_child(knight)
	knight.health.health_changed.connect(queue_redraw.unbind(2))
	knight.health.died.connect(_on_enemy_defeated.bind(knight), CONNECT_ONE_SHOT)
	living_enemies += 1


func spawn_boss(direction: Vector2i) -> void:
	boss = SLIME_SCENE.instantiate() as Slime
	boss.name = "SlimeKing"
	boss.is_boss = true
	boss.position = WALK_BOUNDS.get_center() + Vector2(direction) * Vector2(32, 17)
	boss.health_changed.connect(queue_redraw)
	register_enemy(boss)
	enemies.add_child(boss)


func spawn_enemies(right: bool) -> void:
	var near_side: Array = (RIGHT_SPAWNS if right else LEFT_SPAWNS).duplicate()
	var far_side: Array = (LEFT_SPAWNS if right else RIGHT_SPAWNS).duplicate()
	var count := 2 if depth == 2 else random.randi_range(2, mini(depth, 4))
	for index in range(count):
		var points := near_side if index % 2 == 0 else far_side
		var spawn_index := random.randi_range(0, points.size() - 1)
		var scene := MAGE_SCENE if index == 0 else SLIME_SCENE
		var enemy := scene.instantiate() as Slime
		enemy.position = points.pop_at(spawn_index)
		register_enemy(enemy)
		enemies.add_child(enemy)


func spawn_reinforcements(right: bool) -> void:
	var ghost := GHOST_SCENE.instantiate() as Slime
	ghost.position = Vector2(105 if right else 215, 100)
	register_enemy(ghost)
	enemies.add_child(ghost)
	_spawn_spider(SPIDER_SCENE)
	if depth == LAST_COMBAT_ROOM:
		_spawn_spider(THREAD_SPIDER_SCENE)
	var point := Vector2(195 if right else 125, 96)
	for enemy in wave_director.spawn_wave(enemies, [to_global(point)], 25):
		var health := enemy.get_node("HealthComponent") as HealthComponent
		health.died.connect(_on_enemy_defeated.bind(enemy), CONNECT_ONE_SHOT)
		living_enemies += 1


func _spawn_spider(scene: PackedScene) -> void:
	var spider := scene.instantiate() as Spider
	enemies.add_child(spider)
	spider.health.died.connect(_on_enemy_defeated.bind(spider), CONNECT_ONE_SHOT)
	living_enemies += 1


func _show_victory() -> void:
	if victory_pending or not is_inside_tree():
		return
	victory_pending = true
	GameAudio.play_cue(&"victory")
	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree():
		return
	add_child(VICTORY_SCENE.instantiate())


func update_status() -> void:
	dungeon_room.cleared = living_enemies == 0 and not knight_reward_pending
	dungeon_room.queue_redraw()
	var room_text := "Комната %d/%d" % [depth, ROOM_COUNT]
	if hero.hp == 0:
		room_text += " · Поражение · Ctrl+R: заново"
	elif boss_only:
		room_text += " · Король слизней" if living_enemies > 0 else " · Победа"
	elif is_instance_valid(knight) and not knight.health.is_dead:
		room_text += " · Рыцарь Экскалибура"
	elif knight_reward_pending:
		room_text += " · Забери Экскалибур"
	elif living_enemies > 0:
		room_text += " · Врагов: %d" % living_enemies
	elif depth == LAST_COMBAT_ROOM:
		room_text += " · К торговцу"
	status.text = room_text
	queue_redraw()


func _draw() -> void:
	if is_instance_valid(knight) and not knight.health.is_dead:
		draw_health_bar(Rect2(100, 159, 120, 15), knight.health.health, int(knight.health.max_health), Color("#d29a43"))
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
