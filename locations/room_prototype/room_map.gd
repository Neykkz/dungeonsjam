extends Node2D

const DungeonRoom := preload("res://locations/dungeon_room.gd")
const Hero := preload("res://entities/hero/hero.gd")
const RoomEncounter := preload("res://locations/room_prototype/room_encounter.gd")
const ROOM_SIZE := Vector2(320, 180)
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const WALK_BOUNDS := Rect2(
	DungeonRoom.FLOOR_LEFT + 4, DungeonRoom.FLOOR_TOP + 2,
	DungeonRoom.FLOOR_WIDTH - 8, DungeonRoom.FLOOR_HEIGHT - 6
)

@export var start_cell := Vector2i(0, 2)
@export var shop_entrances: Dictionary[Vector2i, Vector2i] = {
	Vector2i(2, 1): Vector2i.RIGHT,
	Vector2i(4, 1): Vector2i.LEFT,
}
@export var shop_label := "Торговец"
@export var shop_is_passage := false
@export var rotate_side_doors := false
@export var excluded_rooms: Array[StringName] = []
@export var reset_coins_on_enter := false
@export var play_spawn_getup := false
@export var starting_weapon: StringName
@export var merchant_ejection: MerchantEjection

@onready var rooms: Node2D = $Rooms
@onready var shop: DungeonRoom = $Rooms/Shop
@onready var hero: Hero = $Hero
@onready var door_hint: Label = $DoorHint
@onready var room_label: Label = $RoomLabel

var rooms_by_cell: Dictionary[Vector2i, DungeonRoom] = {}
var current_room: DungeonRoom
var current_cell: Vector2i
var _shop_exits: Dictionary[Vector2i, Vector2i] = {}


func _ready() -> void:
	if reset_coins_on_enter:
		GameState.reset_coins()
	if starting_weapon != &"":
		GameState.unlock_weapon(starting_weapon)
		GameState.equip_weapon(starting_weapon)
	add_to_group(&"play_bounds")
	hero.movement_bounds = WALK_BOUNDS
	shop.rotate_side_doors = rotate_side_doors
	shop.set_exit_direction(Vector2i.ZERO, DungeonRoom.ExitKind.ARCHWAY)
	shop.hide()
	if shop_is_passage:
		for cell in shop_entrances:
			_shop_exits[-shop_entrances[cell]] = cell
	for room: DungeonRoom in rooms.get_children():
		if room == shop:
			continue
		if room.name in excluded_rooms:
			rooms.remove_child(room)
			room.queue_free()
			continue
		rooms_by_cell[Vector2i(room.position / ROOM_SIZE)] = room
	for cell in rooms_by_cell:
		var room := rooms_by_cell[cell]
		room.rotate_side_doors = rotate_side_doors
		var archways: Array[Vector2i] = []
		for direction in DIRECTIONS:
			if rooms_by_cell.has(cell + direction) or shop_entrances.get(cell) == direction:
				archways.append(direction)
		var exit_kind := DungeonRoom.ExitKind.ARCHWAY
		var encounter := room.get_node_or_null("Encounter") as RoomEncounter
		if encounter != null and (encounter.lock_doors or encounter.has_chests):
			exit_kind = DungeonRoom.ExitKind.DOOR
		room.set_exit_direction(Vector2i.ZERO, exit_kind)
		room.additional_archways = archways
		room.hide()
	show_room(start_cell)
	if play_spawn_getup:
		hero.play_spawn_getup()


func _process(_delta: float) -> void:
	door_hint.visible = _doors_locked() and nearby_door() != Vector2i.ZERO
	if not door_hint.visible:
		return
	var encounter := current_room.get_node_or_null("Encounter") as RoomEncounter
	if encounter != null and encounter.waiting_for_audience:
		door_hint.text = KeyBindings.format_hint("Поговорите с принцессой [E]")
	elif encounter != null and encounter.waiting_for_weapon:
		door_hint.text = "Возьмите оружие"
	else:
		door_hint.text = "Победите всех врагов"


func _physics_process(_delta: float) -> void:
	if hero.hp <= 0 or not hero.is_physics_processing() or _doors_locked():
		return
	var direction := nearby_door()
	if direction == Vector2i.ZERO or hero.movement_intent.dot(Vector2(direction)) <= 0.0:
		return
	if merchant_ejection != null and merchant_ejection.intercept_exit():
		return

	_enter_door(direction)


func _enter_door(direction: Vector2i) -> void:
	if current_room == shop:
		show_room(_shop_exits.get(direction, current_cell))
	elif shop_entrances.get(current_cell) == direction:
		var exits: Array[Vector2i] = [-direction]
		if shop_is_passage:
			exits.assign(_shop_exits.keys())
		shop.additional_archways = exits
		display_room(shop, shop_label)
	else:
		show_room(current_cell + direction)
	var entrance: Rect2 = DungeonRoom.EXIT_TRIGGERS[-direction]
	hero.place_at(entrance.get_center() + Vector2(direction) * 10.0, true)


func _doors_locked() -> bool:
	return current_room.exit_kind == DungeonRoom.ExitKind.DOOR and not current_room.cleared


func get_music_context() -> StringName:
	if current_room == shop or current_room.has_node("Market"):
		return &"shop"
	var encounter := current_room.get_node_or_null("Encounter") as RoomEncounter
	return &"fight" if encounter != null and encounter.has_live_enemies() else &"relax"


func get_play_bounds() -> Rect2:
	var floor_rect := DungeonRoom.FLOOR
	return Rect2(to_global(floor_rect.position), to_global(floor_rect.end) - to_global(floor_rect.position))


func nearby_door() -> Vector2i:
	for direction in current_room.additional_archways:
		var trigger: Rect2 = DungeonRoom.EXIT_TRIGGERS[direction]
		if trigger.grow(DungeonRoom.EXIT_TRIGGER_MARGIN).has_point(hero.position):
			return direction
	return Vector2i.ZERO


func show_room(cell: Vector2i) -> void:
	current_cell = cell
	var room := rooms_by_cell[cell]
	var label := ""
	if OS.has_feature("editor_runtime"):
		label = "Комната %d / %d" % [room.get_index() + 1, rooms_by_cell.size()]
	display_room(room, label)


func return_to_start() -> void:
	for room in rooms_by_cell.values():
		var encounter := room.get_node_or_null("Encounter") as RoomEncounter
		if encounter != null:
			encounter.reset_enemies()
	show_room(start_cell)


func display_room(room: DungeonRoom, label: String) -> void:
	if current_room != null:
		for attack in get_tree().get_nodes_in_group(&"player_attack"):
			if is_ancestor_of(attack):
				attack.queue_free()
		var previous_encounter := current_room.get_node_or_null("Encounter") as RoomEncounter
		if previous_encounter != null:
			previous_encounter.deactivate()
		current_room.hide()
	current_room = room
	rooms.position = -current_room.position
	current_room.show()
	var encounter := current_room.get_node_or_null("Encounter") as RoomEncounter
	if encounter != null:
		encounter.activate(WALK_BOUNDS)
	room_label.text = label
