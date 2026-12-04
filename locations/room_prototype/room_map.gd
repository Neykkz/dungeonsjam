extends Node2D

const DungeonRoom := preload("res://locations/dungeon_room.gd")
const Hero := preload("res://entities/hero/hero.gd")
const ROOM_SIZE := Vector2(320, 180)
const START_CELL := Vector2i(0, 2)
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const WALK_BOUNDS := Rect2(
	DungeonRoom.FLOOR_LEFT + 4, DungeonRoom.FLOOR_TOP + 2,
	DungeonRoom.FLOOR_WIDTH - 8, DungeonRoom.FLOOR_HEIGHT - 6
)

@export var shop_entrances: Dictionary[Vector2i, Vector2i] = {
	Vector2i(2, 1): Vector2i.RIGHT,
	Vector2i(4, 1): Vector2i.LEFT,
}
@export var shop_label := "Торговец"
@export var reset_coins_on_enter := false

@onready var rooms: Node2D = $Rooms
@onready var shop: DungeonRoom = $Rooms/Shop
@onready var hero: Hero = $Hero
@onready var door_hint: Label = $DoorHint
@onready var room_label: Label = $RoomLabel

var rooms_by_cell: Dictionary[Vector2i, DungeonRoom] = {}
var current_room: DungeonRoom
var current_cell := START_CELL


func _ready() -> void:
	if reset_coins_on_enter:
		GameState.reset_coins()
	hero.movement_bounds = WALK_BOUNDS
	shop.set_exit_direction(Vector2i.ZERO, DungeonRoom.ExitKind.ARCHWAY)
	shop.hide()
	for room: DungeonRoom in rooms.get_children():
		if room == shop:
			continue
		rooms_by_cell[Vector2i(room.position / ROOM_SIZE)] = room
	for cell in rooms_by_cell:
		var room := rooms_by_cell[cell]
		var archways: Array[Vector2i] = []
		for direction in DIRECTIONS:
			if rooms_by_cell.has(cell + direction) or shop_entrances.get(cell) == direction:
				archways.append(direction)
		room.set_exit_direction(Vector2i.ZERO, DungeonRoom.ExitKind.ARCHWAY)
		room.additional_archways = archways
		room.hide()
	show_room(current_cell)


func _process(_delta: float) -> void:
	door_hint.visible = nearby_door() != Vector2i.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact"):
		return
	var direction := nearby_door()
	if direction == Vector2i.ZERO:
		return

	if current_room == shop:
		show_room(current_cell)
	elif shop_entrances.get(current_cell) == direction:
		# Keep current_cell at the entrance until the player returns.
		shop.additional_archways = [-direction]
		display_room(shop, shop_label)
	else:
		show_room(current_cell + direction)
	var entrance: Rect2 = DungeonRoom.EXIT_TRIGGERS[-direction]
	hero.place_at(entrance.get_center() + Vector2(direction) * 10.0)
	get_viewport().set_input_as_handled()


func nearby_door() -> Vector2i:
	for direction in current_room.additional_archways:
		var trigger: Rect2 = DungeonRoom.EXIT_TRIGGERS[direction]
		if trigger.grow(4.0).has_point(hero.position):
			return direction
	return Vector2i.ZERO


func show_room(cell: Vector2i) -> void:
	current_cell = cell
	var room := rooms_by_cell[cell]
	var label := "Комната %d / %d" % [room.get_index() + 1, rooms_by_cell.size()]
	display_room(room, label)


func return_to_start() -> void:
	show_room(START_CELL)


func display_room(room: DungeonRoom, label: String) -> void:
	if current_room != null:
		current_room.hide()
	current_room = room
	rooms.position = -current_room.position
	current_room.show()
	room_label.text = label
