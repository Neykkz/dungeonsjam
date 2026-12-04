@tool
extends StaticBody2D

const TORCHES := preload("res://assets/location/torchs.png")
const BRAZIERS := preload("res://assets/location/big_torchs.png")
const TORCH := Rect2(19, 10, 96, 180)
const BRAZIER := Rect2(10, 0, 126, 171)
const TORCH_FLAME_HEIGHT := 76.0
const BRAZIER_FLAME_HEIGHT := 60.0

@export var wall_torch := false:
	set(value):
		wall_torch = value
		queue_redraw()

var flame_time := 0.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	flame_time = fposmod(flame_time + delta, TAU)
	queue_redraw()


func _draw() -> void:
	var phase := position.x * 0.13
	if wall_torch:
		draw_glow(Vector2(0, -2), 24.0, 0.31)
		draw_flickering_flame(TORCHES, Rect2(-3, -6, 6, 12), TORCH, TORCH_FLAME_HEIGHT, phase)
	else:
		draw_glow(Vector2(0, -2), 25.0, 0.27)
		draw_flickering_flame(BRAZIERS, Rect2(-6, -6, 12, 16), BRAZIER, BRAZIER_FLAME_HEIGHT, phase, Color("#e0c9be"))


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
	draw_texture_rect_region(texture, flame_dst, flame_src, tint.lerp(Color("#fff3d2"), 0.42))
