extends Node2D

var _rim := PackedVector2Array([
	Vector2(-10, 1), Vector2(-6, -3), Vector2(1, -4), Vector2(7, -2),
	Vector2(11, 2), Vector2(6, 6), Vector2(-3, 7), Vector2(-9, 4),
])
var _hollow := PackedVector2Array([
	Vector2(-7, 1), Vector2(-4, -1), Vector2(2, -2), Vector2(7, 1),
	Vector2(7, 3), Vector2(1, 5), Vector2(-5, 4),
])


func _ready() -> void:
	z_index = -1


func _draw() -> void:
	var crack := Color("#312643")
	draw_polyline(PackedVector2Array([Vector2(-6, 1), Vector2(-11, -1), Vector2(-14, 0), Vector2(-18, -2)]), crack)
	draw_polyline(PackedVector2Array([Vector2(5, -1), Vector2(10, -4), Vector2(11, -7), Vector2(15, -8)]), crack)
	draw_polyline(PackedVector2Array([Vector2(6, 4), Vector2(10, 6), Vector2(13, 5), Vector2(16, 7)]), crack)
	draw_polyline(PackedVector2Array([Vector2(-4, 5), Vector2(-8, 8), Vector2(-7, 10)]), crack)
	draw_colored_polygon(_rim, Color("#756589"))
	draw_colored_polygon(_hollow, Color("#272139"))
	draw_line(Vector2(-8, 4), Vector2(-2, 6), Color("#8a7899"))
	draw_line(Vector2(2, 5), Vector2(7, 3), Color("#8a7899"))
	draw_rect(Rect2(11, 1, 2, 1), Color("#9a85a5"))
	draw_rect(Rect2(-12, 4, 2, 1), Color("#9a85a5"))
