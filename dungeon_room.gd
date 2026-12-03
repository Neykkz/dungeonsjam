@tool
extends Node2D

const STONE := preload("res://assets/location/Изображение ChatGPT 3 дек. 2026 г., 14_14_27-1.png")
const PROPS := preload("res://assets/location/Изображение ChatGPT 3 дек. 2026 г., 14_14_58-2.png")
const GATES := preload("res://assets/location/Изображение ChatGPT 3 дек. 2026 г., 14_15_33-3.png")

var cleared := false
var route := 0

# Source rectangles are measured on a 400 x 300 reference of each sheet.
func stamp(sheet: Texture2D, region: Rect2, destination: Rect2) -> void:
	var ratio := sheet.get_size() / Vector2(400, 300)
	draw_texture_rect_region(sheet, destination, Rect2(region.position * ratio, region.size * ratio))

func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 180), Color("#16121c"))
	var tiles := [Rect2(16, 10, 29, 31), Rect2(58, 11, 27, 29), Rect2(139, 10, 26, 29), Rect2(180, 10, 27, 29)]
	for row in range(9):
		for col in range(18):
			var variation := (col * 13 + row * 7 + col * row + route) % 11
			var tile: Rect2 = tiles[variation] if variation < 4 else tiles[0]
			stamp(STONE, tile, Rect2(16 + col * 16, 22 + row * 16, 16, 16))
	for col in range(18):
		stamp(STONE, Rect2(15, 85, 30, 34), Rect2(16 + col * 16, 15, 16, 20))
		stamp(STONE, Rect2(15, 54, 32, 22), Rect2(16 + col * 16, 164, 16, 9))
	for row in range(9):
		for x in [8, 303]:
			stamp(STONE, Rect2(17, 129, 19, 32), Rect2(x, 23 + row * 16, 9, 16))
	for x in [68, 252]:
		var gate := Rect2(68, 9, 53, 52) if cleared else Rect2(126, 9, 52, 52)
		stamp(GATES, gate, Rect2(x - 14, 13, 28, 25))
		for offset in [-20, 16]:
			stamp(GATES, Rect2(16, 71, 15, 36), Rect2(x + offset, 19, 6, 14))
		if cleared:
			draw_line(Vector2(x - 7, 38), Vector2(x + 7, 38), Color("#edbf73"), 1)
	stamp(PROPS, Rect2(12, 11, 30, 37), Rect2(13, 19, 12, 15))
	stamp(PROPS, Rect2(175, 13, 25, 32), Rect2(289, 21, 12, 13))
	stamp(STONE, Rect2(341, 9, 32, 32), Rect2(150, 85, 20, 20))
