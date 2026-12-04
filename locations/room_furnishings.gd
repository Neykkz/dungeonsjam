extends RefCounted

enum Layout { STARTER, STORAGE, RUINS, CHAPEL, DUEL }
enum Decor { CRATES, SHELF, COLUMN, ALTAR, GRATE, RUBBLE, WEB, MOSS, CANDLES, BANNER, DEBRIS }

const ATLAS := preload("res://assets/location/shop_furniture_atlas.png")
const BARREL := preload("res://entities/props/barrel.tscn")
const BRAZIER := preload("res://entities/props/brazier.tscn")

# Source rect, rendered width, and depth of the collision footprint at the base.
const DETAILS := {
	Decor.CRATES: [Rect2(1047, 15, 210, 182), 23.0, 10.0],
	Decor.SHELF: [Rect2(3, 326, 218, 206), 27.0, 9.0],
	Decor.COLUMN: [Rect2(178, 533, 158, 147), 17.0, 8.0],
	Decor.ALTAR: [Rect2(747, 523, 285, 165), 35.0, 10.0],
	Decor.GRATE: [Rect2(702, 707, 156, 116), 22.0, 0.0],
	Decor.RUBBLE: [Rect2(700, 840, 195, 118), 18.0, 0.0],
	Decor.WEB: [Rect2(875, 710, 144, 115), 19.0, 0.0],
	Decor.MOSS: [Rect2(432, 843, 123, 107), 17.0, 0.0],
	Decor.CANDLES: [Rect2(1266, 516, 166, 166), 12.0, 0.0],
	Decor.BANNER: [Rect2(30, 683, 147, 156), 18.0, 0.0],
	Decor.DEBRIS: [Rect2(309, 966, 117, 115), 14.0, 0.0],
}

const DECOR := {
	Layout.STARTER: [
		[Decor.SHELF, Vector2(111, 69)], [Decor.CRATES, Vector2(213, 72)],
		[Decor.BANNER, Vector2(197, 57)], [Decor.GRATE, Vector2(145, 117)],
		[Decor.CANDLES, Vector2(118, 121)], [Decor.WEB, Vector2(56, 63)],
		[Decor.RUBBLE, Vector2(236, 137)],
	],
	Layout.STORAGE: [
		[Decor.SHELF, Vector2(215, 66)], [Decor.CRATES, Vector2(146, 100)],
		[Decor.CRATES, Vector2(170, 104)], [Decor.DEBRIS, Vector2(126, 113)],
		[Decor.GRATE, Vector2(189, 119)], [Decor.WEB, Vector2(257, 68)],
		[Decor.DEBRIS, Vector2(67, 124)], [Decor.MOSS, Vector2(224, 129)],
	],
	Layout.RUINS: [
		[Decor.COLUMN, Vector2(105, 102)], [Decor.COLUMN, Vector2(201, 91)],
		[Decor.COLUMN, Vector2(229, 120)], [Decor.RUBBLE, Vector2(113, 111)],
		[Decor.RUBBLE, Vector2(193, 76)], [Decor.MOSS, Vector2(214, 105)],
		[Decor.WEB, Vector2(54, 63)], [Decor.RUBBLE, Vector2(78, 139)],
	],
	Layout.CHAPEL: [
		[Decor.ALTAR, Vector2(160, 100)], [Decor.COLUMN, Vector2(214, 72)],
		[Decor.BANNER, Vector2(114, 57)], [Decor.BANNER, Vector2(202, 57)],
		[Decor.CANDLES, Vector2(135, 107)], [Decor.CANDLES, Vector2(186, 107)],
		[Decor.GRATE, Vector2(160, 126)], [Decor.MOSS, Vector2(236, 136)],
	],
	Layout.DUEL: [
		[Decor.BANNER, Vector2(109, 58)], [Decor.BANNER, Vector2(211, 58)],
		[Decor.CANDLES, Vector2(74, 100)], [Decor.CANDLES, Vector2(246, 100)],
		[Decor.RUBBLE, Vector2(65, 132)], [Decor.RUBBLE, Vector2(254, 73)],
	],
}

const BARREL_POSITIONS := {
	Layout.STARTER: [Vector2(73, 72), Vector2(88, 75), Vector2(242, 73), Vector2(257, 78), Vector2(69, 112), Vector2(252, 111)],
	Layout.STORAGE: [Vector2(73, 69), Vector2(88, 69), Vector2(74, 85), Vector2(89, 85), Vector2(238, 123), Vector2(253, 122), Vector2(66, 120)],
	Layout.RUINS: [Vector2(70, 114), Vector2(85, 121), Vector2(240, 73), Vector2(255, 76), Vector2(251, 125), Vector2(74, 71), Vector2(257, 111)],
	Layout.CHAPEL: [Vector2(73, 70), Vector2(86, 75), Vector2(244, 121), Vector2(260, 126), Vector2(243, 71), Vector2(84, 121), Vector2(62, 126)],
	Layout.DUEL: [],
}

const FIRES := {
	Layout.STARTER: [Vector2(77, 126), Vector2(240, 127)],
	Layout.STORAGE: [Vector2(111, 68), Vector2(244, 86)],
	Layout.RUINS: [Vector2(104, 69), Vector2(216, 131)],
	Layout.CHAPEL: [Vector2(114, 115), Vector2(205, 116)],
	Layout.DUEL: [Vector2(98, 64), Vector2(222, 130)],
}


static func populate(parent: Node2D, floor_rect: Rect2, layout: Layout, mirrored: bool, random: RandomNumberGenerator, reserved: Array[Rect2]) -> void:
	var center_x := floor_rect.get_center().x
	for entry in DECOR[layout]:
		var details: Array = DETAILS[entry[0]]
		var spot := _mirror(entry[1], center_x, mirrored)
		var width: float = details[1]
		var depth: float = details[2]
		var footprint := Rect2(spot - Vector2(width * 0.40, depth), Vector2(width * 0.80, depth))
		if depth > 0.0 and not _claim(footprint, reserved):
			continue
		_add_decor(parent, spot, details[0], width, depth, footprint.size)

	for fire_position in FIRES[layout]:
		var spot := _mirror(fire_position, center_x, mirrored)
		if _claim(Rect2(spot - Vector2(5, 3), Vector2(10, 6)), reserved):
			var brazier := BRAZIER.instantiate() as Node2D
			brazier.position = spot - Vector2(0, 7)
			_add_solid(parent, brazier)

	var remaining := 4 if layout == Layout.STARTER else random.randi_range(3, 5)
	for barrel_position in BARREL_POSITIONS[layout]:
		if remaining <= 0:
			break
		var spot := _mirror(barrel_position, center_x, mirrored)
		if not _claim(Rect2(spot - Vector2(5.5, 6.5), Vector2(11, 13)), reserved):
			continue
		var barrel := BARREL.instantiate() as BreakableBarrel
		barrel.position = spot
		barrel.opened = random.randf() < 0.35
		_add_solid(parent, barrel)
		remaining -= 1


static func _add_decor(parent: Node2D, spot: Vector2, region: Rect2, width: float, depth: float, footprint: Vector2) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = ATLAS
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.region_filter_clip_enabled = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.modulate = Color("#c4b7ca")
	sprite.scale = Vector2.ONE * (width / region.size.x)
	sprite.position = Vector2(0, -region.size.y * sprite.scale.y * 0.45)
	if depth <= 0.0:
		sprite.position += spot
		parent.add_child(sprite)
		return

	var body := StaticBody2D.new()
	body.position = spot
	body.collision_layer = 16
	body.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = footprint
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position.y = -depth * 0.5
	body.add_child(collider)
	body.add_child(sprite)
	_add_solid(parent, body)


static func _add_solid(parent: Node2D, item: Node2D) -> void:
	item.z_as_relative = false
	parent.add_child(item)


static func _claim(footprint: Rect2, reserved: Array[Rect2]) -> bool:
	for occupied in reserved:
		if footprint.grow(1.0).intersects(occupied):
			return false
	reserved.append(footprint)
	return true


static func _mirror(spot: Vector2, center_x: float, mirrored: bool) -> Vector2:
	return Vector2(2.0 * center_x - spot.x, spot.y) if mirrored else spot
