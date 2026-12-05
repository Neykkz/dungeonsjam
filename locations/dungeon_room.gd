@tool
extends Node2D

enum ExitFrame { ARCHWAY, CLOSED, OPEN }
enum ExitKind { DOOR, ARCHWAY, BOSS_GATE }

const FLOOR_TILES: Array[Texture2D] = [
	preload("res://assets/location/floor_cobble.png"),
	preload("res://assets/location/floor_gravel.png"),
	preload("res://assets/location/floor_brick.png"),
]
const WALLS := preload("res://assets/location/walls.png")
const UPPER_WALL := preload("res://assets/location/upper_wall.png")
const LEFT_WALL := preload("res://assets/location/left_wall.png")
const LEFT_WALL_CORNER := preload("res://assets/location/wall_left_angle.png")
const RIGHT_WALL_CORNER := preload("res://assets/location/wall_right_angle.png")
const DOORS := preload("res://assets/location/doors_directional.png")
const GATES := preload("res://assets/location/doors.png")
const GATE_GLOW := preload("res://assets/location/boss_gate_glow.tres")
const COLUMNS := preload("res://assets/location/columns.png")
const DECOR_ATLAS := preload("res://assets/location/shop_furniture_atlas.png")
const WEB_REGION := Rect2(875, 710, 144, 115)
const WEB_SIZE := Vector2(18, 14)
const FLOOR_TINT := Color("#b5afc5")
const VOID_TINT := Color("#13121c")
const Furnishings := preload("res://locations/room_furnishings.gd")

const FLOOR_WIDTH := 228.8
const FLOOR_HEIGHT := 97.6
const CENTER_X := 160.0
const CENTER_Y := 99.0
const FLOOR_LEFT := CENTER_X - FLOOR_WIDTH / 2.0
const FLOOR_TOP := CENTER_Y + 1.0 - FLOOR_HEIGHT / 2.0
const FLOOR_RIGHT := FLOOR_LEFT + FLOOR_WIDTH
const FLOOR_BOTTOM := FLOOR_TOP + FLOOR_HEIGHT
const FLOOR := Rect2(FLOOR_LEFT, FLOOR_TOP, FLOOR_WIDTH, FLOOR_HEIGHT)
const TILE_SIZE := 16
const WALL_LEFT := FLOOR_LEFT - 8
const WALL_RIGHT := FLOOR_RIGHT + 8
const EXIT_CENTERS := {
	Vector2i.UP: Vector2(CENTER_X, FLOOR_TOP - 9),
	Vector2i.RIGHT: Vector2(FLOOR_RIGHT, CENTER_Y),
	Vector2i.DOWN: Vector2(CENTER_X, FLOOR_BOTTOM - 8),
	Vector2i.LEFT: Vector2(FLOOR_LEFT, CENTER_Y),
}
const EXIT_TRIGGERS := {
	Vector2i.UP: Rect2(CENTER_X - 12, FLOOR_TOP - 2, 24, 10),
	Vector2i.RIGHT: Rect2(FLOOR_RIGHT - 14, CENTER_Y - 11, 14, 22),
	Vector2i.DOWN: Rect2(CENTER_X - 12, FLOOR_BOTTOM - 14, 24, 14),
	Vector2i.LEFT: Rect2(FLOOR_LEFT, CENTER_Y - 11, 14, 22),
}
const EXIT_TRIGGER_MARGIN := 4.0
const EXIT_FRAMES := {
	Vector2i.UP: [Rect2(245, 32, 208, 194), Rect2(457, 32, 196, 187), Rect2(659, 32, 195, 187)],
	Vector2i.RIGHT: [Rect2(1153, 237, 140, 193), Rect2(1004, 239, 139, 191), Rect2(861, 242, 140, 192)],
	Vector2i.DOWN: [Rect2(236, 239, 208, 194), Rect2(456, 240, 196, 187), Rect2(667, 237, 193, 188)],
	Vector2i.LEFT: [Rect2(1017, 34, 132, 193), Rect2(1162, 39, 132, 191), Rect2(1300, 45, 132, 187)],
}
const WALL_FACE := Rect2(35, 68, 71, 74)
const UPPER_WALL_REGION := Rect2(0, 0, 254, 240)
const LEFT_WALL_REGION := Rect2(17, 0, 154, 240)
const WALL_CORNER_REGION := Rect2(44, 35, 164, 168)
const WALL_CORNER_SIZE := Vector2(18, 18)
const WALL_TINT := Color("#aca7b8")
const DOOR_TINT := Color(0.645, 0.518, 0.722, 1)
const HORIZONTAL_WALL_DEPTH := 18.0
const SIDE_WALL_DEPTH := 15.0
const SIDE_DOOR_SPRITE_OFFSET := 6.0
const ROTATED_SIDE_DOOR_SPRITE_OFFSET := 12.0
const GATE_CLOSED := Rect2(653, 13, 195, 222)
const GATE_OPEN := Rect2(1240, 12, 198, 225)
const COLUMN := Rect2(10, 11, 101, 178)

@export var use_new_walls := false:
	set(value):
		use_new_walls = value
		queue_redraw()

@export var open_archway_directions: Array[Vector2i] = []

var cleared := false
var rotate_side_doors := false
var exit_direction := Vector2i.UP
var exit_kind := ExitKind.ARCHWAY
var boss_entrance_direction := Vector2i.ZERO
var north_breach_bounds := Rect2()
var _north_breach_floor := PackedVector2Array()
var additional_archways: Array[Vector2i] = []:
	set(value):
		additional_archways = value
		queue_redraw()
var floor_seed := 821
@onready var props: Node2D = $Props
@onready var wall_torches: Node2D = $WallTorches


func set_exit_direction(direction: Vector2i, kind: ExitKind) -> void:
	exit_direction = direction
	exit_kind = kind
	wall_torches.visible = direction != Vector2i.ZERO and kind != ExitKind.BOSS_GATE
	if wall_torches.visible:
		var center: Vector2 = EXIT_CENTERS[direction]
		var offset := Vector2(-direction.y, direction.x) * 21.0
		wall_torches.get_child(0).position = center - offset
		wall_torches.get_child(1).position = center + offset
	queue_redraw()


func get_exit_trigger() -> Rect2:
	return EXIT_TRIGGERS.get(exit_direction, Rect2())


func open_north_breach(width: float, depth: float) -> void:
	if north_breach_bounds.has_area():
		return
	north_breach_bounds = Rect2(CENTER_X - width * 0.5, FLOOR_TOP, width, depth)
	var outline := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.97, 0.33), Vector2(1.0, 0.60),
		Vector2(0.95, 0.93), Vector2(0.87, 0.85), Vector2(0.77, 0.99), Vector2(0.68, 0.93),
		Vector2(0.56, 1.0), Vector2(0.43, 0.95), Vector2(0.33, 1.0), Vector2(0.23, 0.91),
		Vector2(0.13, 0.98), Vector2(0.04, 0.88), Vector2(0.02, 0.58), Vector2(0.05, 0.31),
	])
	for point in outline:
		_north_breach_floor.append(north_breach_bounds.position + point * north_breach_bounds.size)
	additional_archways.erase(Vector2i.UP)
	var decor := get_node_or_null("Decor")
	if decor != null:
		var collapse := north_breach_bounds.grow(5.0)
		collapse.position.y -= HORIZONTAL_WALL_DEPTH
		collapse.size.y += HORIZONTAL_WALL_DEPTH
		for prop in decor.get_children():
			if prop is Node2D and collapse.has_point(to_local(prop.global_position)):
				prop.queue_free()

	var edge := StaticBody2D.new()
	edge.name = "NorthBreachEdge"
	edge.collision_layer = 16
	edge.collision_mask = 0
	var shape := CollisionPolygon2D.new()
	shape.name = "CollisionPolygon2D"
	shape.polygon = _north_breach_floor
	edge.add_child(shape)
	add_child(edge)
	queue_redraw()


func generate_furnishings(
	random: RandomNumberGenerator, layout: Furnishings.Layout, mirrored: bool, actor_spots: Array[Vector2]
) -> void:
	floor_seed = random.randi()
	for prop in props.get_children():
		props.remove_child(prop)
		prop.queue_free()

	var reserved: Array[Rect2] = []
	var exit := get_exit_trigger()
	if exit.has_area():
		reserved.append(exit.grow(10.0))
	if boss_entrance_direction != Vector2i.ZERO:
		var entrance: Rect2 = EXIT_TRIGGERS[boss_entrance_direction]
		reserved.append(entrance.grow(10.0))
	for spot in actor_spots:
		reserved.append(Rect2(spot - Vector2(10, 9), Vector2(20, 18)))

	Furnishings.populate(props, FLOOR, layout, mirrored, random, reserved)
	queue_redraw()


func draw_floor() -> void:
	draw_rect(FLOOR, Color("#27283a"))
	var random := RandomNumberGenerator.new()
	random.seed = floor_seed
	# Reuse this room's seed so opening its door keeps the same tile layout.
	var columns := ceili(FLOOR_WIDTH / TILE_SIZE)
	var rows := ceili(FLOOR_HEIGHT / TILE_SIZE)
	for row in range(rows):
		for col in range(columns):
			var texture := FLOOR_TILES[random.randi_range(0, FLOOR_TILES.size() - 1)]
			var tile_position := FLOOR.position + Vector2(col, row) * TILE_SIZE
			var tile_size := Vector2(TILE_SIZE, TILE_SIZE).min(FLOOR.end - tile_position)
			var tile := Rect2(tile_position, tile_size)
			var region := Rect2(Vector2.ZERO, texture.get_size() * tile_size / TILE_SIZE)
			draw_texture_rect_region(texture, tile, region, FLOOR_TINT)

	draw_rect(Rect2(FLOOR_LEFT, FLOOR_TOP, FLOOR_WIDTH, 7), Color("#15112066"))
	draw_rect(Rect2(FLOOR_LEFT, FLOOR_TOP + 7, FLOOR_WIDTH, 4), Color("#15112029"))
	draw_rect(Rect2(FLOOR_LEFT, FLOOR_TOP, 5, FLOOR_HEIGHT), Color("#15112052"))
	draw_rect(Rect2(FLOOR_RIGHT - 5, FLOOR_TOP, 5, FLOOR_HEIGHT), Color("#15112052"))


func draw_walls() -> void:
	var stone_base := Color("#303047")
	var trim := Color("#696982")
	var width := WALL_RIGHT - WALL_LEFT
	draw_rect(Rect2(WALL_LEFT, FLOOR_TOP - 18, width, 18), stone_base)
	draw_rect(Rect2(WALL_LEFT, FLOOR_TOP - 1, 8, FLOOR_HEIGHT + 2), stone_base)
	draw_rect(Rect2(FLOOR_RIGHT, FLOOR_TOP - 1, 8, FLOOR_HEIGHT + 2), stone_base)
	draw_rect(Rect2(WALL_LEFT, FLOOR_BOTTOM, width, 8), stone_base)

	for col in range(ceili(width / TILE_SIZE)):
		var x := WALL_LEFT + col * TILE_SIZE
		var tile_width := minf(TILE_SIZE, WALL_RIGHT - x)
		var region := WALL_FACE
		region.size.x *= tile_width / TILE_SIZE
		draw_texture_rect_region(WALLS, Rect2(x, FLOOR_TOP - 15, tile_width, 14), region, Color("#9693a7"))
		draw_line(Vector2(x + 7, FLOOR_BOTTOM + 1), Vector2(x + 7, FLOOR_BOTTOM + 8), Color("#1d1c2a"))
	for y in range(int(FLOOR_TOP) + 6, int(FLOOR_BOTTOM), 14):
		draw_line(Vector2(WALL_LEFT, y), Vector2(FLOOR_LEFT - 1, y), Color("#1d1c2a"))
		draw_line(Vector2(FLOOR_RIGHT + 1, y), Vector2(WALL_RIGHT, y), Color("#1d1c2a"))

	draw_line(Vector2(WALL_LEFT, FLOOR_TOP - 17), Vector2(WALL_RIGHT, FLOOR_TOP - 17), trim)
	draw_line(Vector2(FLOOR_LEFT - 1, FLOOR_TOP), Vector2(FLOOR_LEFT - 1, FLOOR_BOTTOM), trim)
	draw_line(Vector2(FLOOR_RIGHT, FLOOR_TOP), Vector2(FLOOR_RIGHT, FLOOR_BOTTOM), trim)
	draw_line(Vector2(WALL_LEFT, FLOOR_BOTTOM), Vector2(WALL_RIGHT, FLOOR_BOTTOM), trim)
	for x in [WALL_LEFT + 1, WALL_RIGHT - 13]:
		draw_texture_rect_region(COLUMNS, Rect2(x, FLOOR_TOP - 19, 12, 21), COLUMN, Color("#b7b2c3"))


func draw_textured_walls() -> void:
	var outer_bounds := Rect2(
		FLOOR.position - Vector2(SIDE_WALL_DEPTH, HORIZONTAL_WALL_DEPTH),
		FLOOR.size + 2.0 * Vector2(SIDE_WALL_DEPTH, HORIZONTAL_WALL_DEPTH)
	)
	var horizontal_size := Vector2(
		outer_bounds.size.x - 2.0 * (WALL_CORNER_SIZE.x - 2.0), HORIZONTAL_WALL_DEPTH
	)
	var side_size := Vector2(
		SIDE_WALL_DEPTH, outer_bounds.size.y - 2.0 * (WALL_CORNER_SIZE.y - 2.0)
	)
	var top_center := Vector2(CENTER_X, FLOOR_TOP - HORIZONTAL_WALL_DEPTH / 2.0)
	var bottom_center := Vector2(CENTER_X, FLOOR_BOTTOM + HORIZONTAL_WALL_DEPTH / 2.0)
	var left_center := Vector2(FLOOR_LEFT - SIDE_WALL_DEPTH / 2.0, FLOOR.get_center().y)
	var right_center := Vector2(FLOOR_RIGHT + SIDE_WALL_DEPTH / 2.0, FLOOR.get_center().y)

	draw_wall_strip(UPPER_WALL, UPPER_WALL_REGION, top_center, horizontal_size, Vector2i.UP, Vector2.ONE)
	draw_wall_strip(UPPER_WALL, UPPER_WALL_REGION, bottom_center, horizontal_size, Vector2i.DOWN, -Vector2.ONE)
	draw_wall_strip(LEFT_WALL, LEFT_WALL_REGION, left_center, side_size, Vector2i.LEFT, Vector2.ONE)
	draw_wall_strip(LEFT_WALL, LEFT_WALL_REGION, right_center, side_size, Vector2i.RIGHT, Vector2(-1, 1))

	var corner_offset := WALL_CORNER_SIZE / 2.0
	var top_left := outer_bounds.position + corner_offset
	var top_right := Vector2(outer_bounds.end.x - corner_offset.x, top_left.y)
	var bottom_left := Vector2(top_left.x, outer_bounds.end.y - corner_offset.y)
	var bottom_right := outer_bounds.end - corner_offset
	draw_wall_corner(LEFT_WALL_CORNER, top_left, Vector2.ONE)
	draw_wall_corner(RIGHT_WALL_CORNER, top_right, Vector2.ONE)
	draw_wall_corner(RIGHT_WALL_CORNER, bottom_left, -Vector2.ONE)
	draw_wall_corner(LEFT_WALL_CORNER, bottom_right, -Vector2.ONE)
	draw_set_transform(Vector2.ZERO)


func draw_wall_strip(
	texture: Texture2D, region: Rect2, center: Vector2, size: Vector2,
	direction: Vector2i, texture_scale: Vector2
) -> void:
	var horizontal := direction.y != 0
	var axis := Vector2.RIGHT if horizontal else Vector2.DOWN
	var length := size.dot(axis)
	var opening_width := 0.0
	if direction == Vector2i.UP and north_breach_bounds.has_area():
		opening_width = north_breach_bounds.size.x
	elif direction == boss_entrance_direction or (direction == exit_direction and exit_kind == ExitKind.BOSS_GATE):
		opening_width = 31.0
	elif direction == exit_direction or direction in additional_archways:
		opening_width = 26.0

	draw_set_transform(center, 0.0, texture_scale)
	if opening_width == 0.0:
		draw_wall_tiles(texture, region, size, axis, -length / 2.0, length)
		return

	var exit_center: Vector2 = EXIT_CENTERS[direction]
	var opening_center := ((exit_center - center) * texture_scale).dot(axis)
	var opening_start := opening_center - opening_width / 2.0
	var opening_end := opening_center + opening_width / 2.0
	draw_wall_tiles(texture, region, size, axis, -length / 2.0, opening_start + length / 2.0)
	draw_wall_tiles(texture, region, size, axis, opening_end, length / 2.0 - opening_end)


func draw_wall_tiles(
	texture: Texture2D, region: Rect2, size: Vector2, axis: Vector2,
	start: float, length: float
) -> void:
	var cross_axis := Vector2(axis.y, axis.x)
	var depth := size.dot(cross_axis)
	var tile_length := depth * region.size.dot(axis) / region.size.dot(cross_axis)
	var tile_count := maxi(1, roundi(length / tile_length))
	var tile_size := axis * (length / tile_count) + cross_axis * depth
	for index in range(tile_count):
		var tile_start := start + index * length / tile_count
		var current_position := axis * tile_start - cross_axis * depth / 2.0
		draw_texture_rect_region(texture, Rect2(current_position, tile_size), region, WALL_TINT)


func draw_wall_corner(texture: Texture2D, center: Vector2, texture_scale: Vector2) -> void:
	draw_set_transform(center, 0.0, texture_scale)
	draw_texture_rect_region(
		texture, Rect2(-WALL_CORNER_SIZE / 2.0, WALL_CORNER_SIZE), WALL_CORNER_REGION, WALL_TINT
	)


func draw_corner_webs() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = floor_seed ^ 0x5973a3
	var corners := [Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]
	var count := random.randi_range(2, 3)
	for index in range(count):
		var flip: Vector2 = corners.pop_at(random.randi_range(0, corners.size() - 1))
		var corner := FLOOR.get_center() - flip * FLOOR.size * 0.5
		draw_set_transform(corner + flip * Vector2(1.0, 0.5), 0.0, flip)
		draw_texture_rect_region(DECOR_ATLAS, Rect2(Vector2.ZERO, WEB_SIZE), WEB_REGION, Color("#ada3bc"))
	draw_set_transform(Vector2.ZERO)


func draw_exit() -> void:
	if exit_direction == Vector2i.ZERO:
		return
	var center: Vector2 = EXIT_CENTERS[exit_direction]
	if exit_kind == ExitKind.BOSS_GATE:
		draw_boss_gate(center, cleared)
		return
	var state := ExitFrame.ARCHWAY if exit_kind == ExitKind.ARCHWAY else (ExitFrame.OPEN if cleared else ExitFrame.CLOSED)
	draw_directional_door(exit_direction, state)


func draw_directional_door(direction: Vector2i, state: ExitFrame) -> void:
	var center: Vector2 = EXIT_CENTERS[direction]
	var side_offset := ROTATED_SIDE_DOOR_SPRITE_OFFSET if rotate_side_doors else SIDE_DOOR_SPRITE_OFFSET
	center.x += direction.x * side_offset
	var frame_direction := direction
	var angle := 0.0
	if rotate_side_doors and direction.x != 0:
		frame_direction = Vector2i.UP
		angle = direction.x * PI / 2.0
	var frame: Rect2 = EXIT_FRAMES[frame_direction][state]
	var size := frame.size * (28.0 / frame.size.y)
	if direction == Vector2i.DOWN:
		center.y = FLOOR_BOTTOM + size.y * 0.5
		angle = PI
	draw_set_transform(center, angle)
	draw_texture_rect_region(DOORS, Rect2(-size / 2.0, size), frame, DOOR_TINT)
	draw_set_transform(Vector2.ZERO)


func draw_boss_gate(center: Vector2, opened: bool) -> void:
	var glow_center := center + Vector2(0, 5)
	var halo_size := Vector2(76, 60)
	draw_texture_rect(GATE_GLOW, Rect2(glow_center - halo_size / 2, halo_size), false, Color(1, 1, 1, 0.68))
	var frame := GATE_OPEN if opened else GATE_CLOSED
	var size := frame.size * (35.0 / frame.size.y)
	draw_texture_rect_region(GATES, Rect2(center - size / 2.0, size), frame)
	var opening_size := Vector2(18, 24)
	draw_texture_rect(GATE_GLOW, Rect2(glow_center - opening_size / 2, opening_size), false, Color(1, 1, 1, 0.64))


func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 180), VOID_TINT)
	draw_floor()
	if use_new_walls:
		draw_textured_walls()
		if north_breach_bounds.has_area():
			_draw_breach_edges()
	else:
		draw_walls()
	draw_corner_webs()
	draw_exit()
	var archway_frame := ExitFrame.ARCHWAY
	if exit_kind == ExitKind.DOOR:
		archway_frame = ExitFrame.OPEN if cleared else ExitFrame.CLOSED
	for direction in additional_archways:
		var frame := archway_frame
		if frame == ExitFrame.ARCHWAY and direction in open_archway_directions:
			frame = ExitFrame.OPEN
		draw_directional_door(direction, frame)
	if boss_entrance_direction != Vector2i.ZERO:
		draw_boss_gate(EXIT_CENTERS[boss_entrance_direction], true)


func _draw_breach_edges() -> void:
	draw_colored_polygon(_north_breach_floor, VOID_TINT)
	var rim := _north_breach_floor.slice(1)
	rim.append(_north_breach_floor[0])
	draw_polyline(rim, Color("#382e47"), 3.5)
	draw_polyline(rim, Color("#664f72"), 1.1)
	for side: int in [-1, 1]:
		var edge := CENTER_X + side * north_breach_bounds.size.x * 0.5
		var top := FLOOR_TOP - HORIZONTAL_WALL_DEPTH
		var contour := PackedVector2Array([
			Vector2(edge, top), Vector2(edge - side * 5.0, top + 2.5),
			Vector2(edge + side * 2.0, top + 7.0), Vector2(edge - side * 4.0, top + 12.0),
			Vector2(edge + side * 1.0, FLOOR_TOP), Vector2(edge + side * 7.0, FLOOR_TOP),
			Vector2(edge + side * 7.0, top),
		])
		draw_colored_polygon(contour, Color("#574b65"))
