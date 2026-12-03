@tool
extends Node2D

const FLOORS := preload("res://assets/location/floors.png")
const COBBLES := preload("res://assets/location/new_floors.png")
const WALLS := preload("res://assets/location/walls.png")
const DOORS := preload("res://assets/location/doors.png")
const COLUMNS := preload("res://assets/location/columns.png")
const TORCHES := preload("res://assets/location/torchs.png")
const BRAZIERS := preload("res://assets/location/big_torchs.png")
const CLOSED_BARREL := preload("res://assets/location/barrel_closed.png")
const OPEN_BARREL := preload("res://assets/location/barrel_opened.png")

const FLOOR := Rect2(16, 36, 288, 128)
const EXIT_CENTERS := [68, 252]
const BRICK_TILES := [
	Rect2(25, 16, 118, 121),
	Rect2(175, 18, 112, 123),
	Rect2(322, 17, 112, 124),
]
const MOSS_TILES := [
	Rect2(761, 11, 119, 131),
	Rect2(911, 15, 114, 125),
	Rect2(1059, 14, 110, 126),
]
const COBBLE_TILES := [
	Rect2(11, 10, 119, 129),
	Rect2(157, 10, 120, 129),
]
const FLOOR_EMBLEM := Rect2(1197, 13, 138, 131)
const WALL_FACE := Rect2(35, 68, 71, 74)
const DOOR_CLOSED := Rect2(12, 10, 218, 226)
const DOOR_OPEN := Rect2(231, 12, 215, 225)
const COLUMN := Rect2(10, 11, 101, 178)
const TORCH := Rect2(19, 10, 96, 180)
const BRAZIER := Rect2(10, 0, 126, 171)
const TORCH_FLAME_HEIGHT := 76.0
const BRAZIER_FLAME_HEIGHT := 60.0
const CLOSED_BARREL_RECT := Rect2(22, 43, 11, 13)
const OPEN_BARREL_RECT := Rect2(287, 44, 11, 12)
const BARREL_SLOTS := [
	Vector2(25, 69), Vector2(284, 70), Vector2(32, 122), Vector2(277, 122),
	Vector2(100, 111), Vector2(209, 110), Vector2(146, 51), Vector2(172, 51),
]

var cleared := false
var route := 0
var floor_seed := 821
var barrel_layout: Array[Rect2] = [CLOSED_BARREL_RECT, OPEN_BARREL_RECT]
var braziers: Array[Vector2] = [Vector2(27, 144), Vector2(293, 144)]
var intact_barrels: Array[Rect2] = [CLOSED_BARREL_RECT, OPEN_BARREL_RECT]
var flame_time := 0.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	flame_time = fposmod(flame_time + delta, TAU)
	queue_redraw()


func get_obstacle_bounds() -> Array[Rect2]:
	var bounds := intact_barrels.duplicate()
	for center in braziers:
		# Only the stone base blocks movement.
		bounds.append(Rect2(center + Vector2(-5, 4), Vector2(10, 6)))
	return bounds


func break_barrel(barrel: Rect2) -> void:
	intact_barrels.erase(barrel)
	queue_redraw()


func generate_furnishings(random: RandomNumberGenerator, right: bool) -> void:
	route = 2 if right else 1
	floor_seed = random.randi()
	braziers.assign([Vector2(96, 53), Vector2(232, 143)] if right else [Vector2(224, 53), Vector2(88, 143)])
	var slots := BARREL_SLOTS.duplicate()
	barrel_layout.clear()
	for index in range(random.randi_range(3, 5)):
		var slot: Vector2 = slots.pop_at(random.randi_range(0, slots.size() - 1))
		var size := CLOSED_BARREL_RECT.size if index % 2 == 0 else OPEN_BARREL_RECT.size
		barrel_layout.append(Rect2(slot, size))
	intact_barrels.assign(barrel_layout)


func draw_floor() -> void:
	draw_rect(FLOOR, Color("#27283a"))
	var random := RandomNumberGenerator.new()
	random.seed = floor_seed
	# Stone patches are clustered; the seeded layout stays put when doors open.
	var left_patch := Vector2(4, 3 + route % 2)
	var right_patch := Vector2(13, 5 - route % 2)
	for row in range(8):
		for col in range(18):
			var cell := Vector2(col, row)
			var edge := row == 0 or row == 7 or col == 0 or col == 17
			var texture := FLOORS
			var pick := random.randf()
			var index := 2 if pick < 0.08 else (1 if pick < 0.35 else 0)
			var region: Rect2 = BRICK_TILES[index]
			if cell == Vector2(8, 3):
				region = FLOOR_EMBLEM
			elif edge and pick < 0.18:
				region = MOSS_TILES[random.randi_range(0, MOSS_TILES.size() - 1)]
			elif minf(cell.distance_to(left_patch), cell.distance_to(right_patch)) < 2.0 + pick * 1.2:
				texture = COBBLES
				region = COBBLE_TILES[random.randi_range(0, COBBLE_TILES.size() - 1)]
			var tint := Color("#727188").lightened(random.randf_range(0.0, 0.045))
			var tile := Rect2(FLOOR.position + cell * 16, Vector2(16, 16))
			draw_texture_rect_region(texture, tile, region, tint)

	draw_rect(Rect2(16, 36, 288, 7), Color("#15112066"))
	draw_rect(Rect2(16, 43, 288, 4), Color("#15112029"))
	draw_rect(Rect2(16, 36, 5, 128), Color("#15112052"))
	draw_rect(Rect2(299, 36, 5, 128), Color("#15112052"))


func draw_walls() -> void:
	var stone_base := Color("#303047")
	var trim := Color("#696982")
	draw_rect(Rect2(8, 18, 304, 18), stone_base)
	draw_rect(Rect2(8, 35, 8, 130), stone_base)
	draw_rect(Rect2(304, 35, 8, 130), stone_base)
	draw_rect(Rect2(8, 164, 304, 8), stone_base)

	for col in range(19):
		var x := 8 + col * 16
		draw_texture_rect_region(WALLS, Rect2(x, 21, 16, 14), WALL_FACE, Color("#9693a7"))
		draw_line(Vector2(x + 7, 165), Vector2(x + 7, 172), Color("#1d1c2a"))
	for y in range(42, 164, 14):
		draw_line(Vector2(8, y), Vector2(15, y), Color("#1d1c2a"))
		draw_line(Vector2(305, y), Vector2(312, y), Color("#1d1c2a"))

	draw_line(Vector2(8, 19), Vector2(312, 19), trim)
	draw_line(Vector2(15, 36), Vector2(15, 164), trim)
	draw_line(Vector2(304, 36), Vector2(304, 164), trim)
	draw_line(Vector2(8, 164), Vector2(312, 164), trim)
	for x in [9, 114, 198, 299]:
		draw_texture_rect_region(COLUMNS, Rect2(x, 17, 12, 21), COLUMN, Color("#b7b2c3"))


func draw_glow(center: Vector2, radius: float, opacity: float) -> void:
	var glow := Color(1.0, 0.59, 0.27, opacity)
	var edge := Color(1.0, 0.59, 0.27, 0.0)
	for segment in range(20):
		var a := center + Vector2.from_angle(TAU * segment / 20.0) * radius
		var b := center + Vector2.from_angle(TAU * (segment + 1) / 20.0) * radius
		draw_primitive(PackedVector2Array([center, a, b]), PackedColorArray([glow, edge, edge]), PackedVector2Array())


func draw_flickering_flame(texture: Texture2D, bounds: Rect2, region: Rect2, flame_height: float, phase: float, tint: Color = Color.WHITE) -> void:
	var height := bounds.size.y * flame_height / region.size.y
	var base_src := Rect2(region.position + Vector2(0, flame_height), Vector2(region.size.x, region.size.y - flame_height))
	var base_dst := Rect2(bounds.position + Vector2(0, height), Vector2(bounds.size.x, bounds.size.y - height))
	draw_texture_rect_region(texture, base_dst, base_src, tint)

	# Stretch the flame from its lower edge so the mount stays still.
	var flicker := 0.75 * sin(flame_time * 13.0 + phase) + 0.35 * sin(flame_time * 21.0 + phase)
	var flame_src := Rect2(region.position, Vector2(region.size.x, flame_height))
	var flame_dst := Rect2(bounds.position - Vector2(0, flicker), Vector2(bounds.size.x, height + flicker))
	draw_texture_rect_region(texture, flame_dst, flame_src, tint)


func draw_exits() -> void:
	for x in EXIT_CENTERS:
		for side in [-1, 1]:
			var torch_x: int = x + side * 21
			var phase := float(torch_x) * 0.13
			draw_glow(Vector2(torch_x, 28), 20.0, 0.25)
			draw_flickering_flame(TORCHES, Rect2(torch_x - 3, 22, 6, 12), TORCH, TORCH_FLAME_HEIGHT, phase)
		var frame := DOOR_OPEN if cleared else DOOR_CLOSED
		draw_texture_rect_region(DOORS, Rect2(x - 13, 13, 26, 28), frame)


func draw_barrel(texture: Texture2D, bounds: Rect2) -> void:
	if intact_barrels.has(bounds):
		draw_texture_rect(texture, bounds, false, Color("#baadbd"))
		return
	var center := bounds.get_center() + Vector2(0, 3)
	draw_line(center + Vector2(-4, 0), center + Vector2(-1, -2), Color("#80504d"), 2)
	draw_line(center + Vector2(1, -1), center + Vector2(4, 1), Color("#80504d"), 2)


func draw_perimeter_props() -> void:
	for index in range(barrel_layout.size()):
		var texture := CLOSED_BARREL if index % 2 == 0 else OPEN_BARREL
		draw_barrel(texture, barrel_layout[index])
	for center in braziers:
		draw_glow(center, 21.0, 0.21)
		draw_flickering_flame(BRAZIERS, Rect2(center - Vector2(6, 6), Vector2(12, 16)), BRAZIER, BRAZIER_FLAME_HEIGHT, center.x * 0.13, Color("#e0c9be"))


func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 180), Color("#13121c"))
	draw_floor()
	draw_walls()
	draw_exits()
	draw_perimeter_props()
