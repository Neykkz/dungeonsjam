@tool
extends Control

const MAX_HEALTH := preload("res://autoload/game_state.gd").MAX_HEALTH
const KnightEyes := preload("res://entities/hero/knight_eyes.gd")
const PORTRAIT := preload("res://assets/hero/Hero0.png")
const PORTRAIT_SOURCE := Rect2(89, 66, 76, 76)
const PORTRAIT_CENTER := Vector2(27, 18)
const PORTRAIT_RADIUS := 12.5
const PORTRAIT_SCALE := Vector2.ONE * (PORTRAIT_RADIUS * 2.0) / PORTRAIT_SOURCE.size
const PORTRAIT_HELMET := Rect2(
	PORTRAIT_CENTER - Vector2.ONE * PORTRAIT_RADIUS
		+ (KnightEyes.FRONT_HELMET_SOURCE.position - PORTRAIT_SOURCE.position) * PORTRAIT_SCALE,
	KnightEyes.FRONT_HELMET_SOURCE.size * PORTRAIT_SCALE
)

var health := MAX_HEALTH:
	set(value):
		health = value
		queue_redraw()

var red_eyes := 0:
	set(value):
		red_eyes = value
		queue_redraw()

var _portrait_vertices := PackedVector2Array()
var _portrait_uvs := PackedVector2Array()
var _heart_shape := PackedVector2Array([
	Vector2(0, -3), Vector2(2, -5), Vector2(4, -5), Vector2(6, -3),
	Vector2(6, 0), Vector2(4, 3), Vector2(0, 6), Vector2(-4, 3),
	Vector2(-6, 0), Vector2(-6, -3), Vector2(-4, -5), Vector2(-2, -5),
])
var _charge_frame := PackedVector2Array([
	Vector2(46, 21), Vector2(119, 21), Vector2(122, 24), Vector2(122, 28),
	Vector2(119, 31), Vector2(46, 31), Vector2(43, 28), Vector2(43, 24),
])


func _ready() -> void:
	var texture_size := PORTRAIT.get_size()
	for index in range(32):
		var edge := Vector2.from_angle(TAU * index / 32)
		_portrait_vertices.append(PORTRAIT_CENTER + edge * PORTRAIT_RADIUS)
		_portrait_uvs.append((PORTRAIT_SOURCE.get_center() + edge * PORTRAIT_SOURCE.size / 2) / texture_size)


func _draw() -> void:
	_draw_portrait()
	for index in range(MAX_HEALTH):
		_draw_heart(Vector2(49 + index * 13, 12), index < health)
	draw_colored_polygon(_charge_frame, Color("#bc8654"))
	draw_line(Vector2(46, 21.5), Vector2(119, 21.5), Color("#f5cd91"))


func _draw_portrait() -> void:
	draw_circle(PORTRAIT_CENTER + Vector2(0, 1), 15.5, Color("#100c16"), true, -1.0, true)
	draw_circle(PORTRAIT_CENTER, 14.5, Color("#9c5f3d"), true, -1.0, true)
	draw_circle(PORTRAIT_CENTER, 13.5, Color("#e7b775"), true, -1.0, true)
	draw_circle(PORTRAIT_CENTER, PORTRAIT_RADIUS, Color("#352940"), true, -1.0, true)

	draw_polygon(_portrait_vertices, PackedColorArray([Color.WHITE]), _portrait_uvs, PORTRAIT)
	KnightEyes.draw_front(self, PORTRAIT_HELMET, red_eyes, 1.0)
	draw_arc(PORTRAIT_CENTER, 14.0, PI * 1.05, PI * 1.75, 20, Color("#ffe4ad"), 0.75, true)


func _draw_heart(center: Vector2, filled: bool) -> void:
	var outline := Color("#dd7356") if filled else Color("#754a42")
	var inside := Color("#aa292e") if filled else Color("#231c29")
	draw_set_transform(center + Vector2(0, 0.8))
	draw_colored_polygon(_heart_shape, Color("#120d16"))
	draw_set_transform(center)
	draw_colored_polygon(_heart_shape, outline)
	draw_set_transform(center, 0.0, Vector2(0.78, 0.78))
	draw_colored_polygon(_heart_shape, inside)
	if filled:
		draw_rect(Rect2(-3.5, -2.8, 2, 1.3), Color("#ffcca1"))
		draw_rect(Rect2(-4.4, -1.5, 1.2, 1.2), Color("#ef8e69"))
	draw_set_transform(Vector2.ZERO)
