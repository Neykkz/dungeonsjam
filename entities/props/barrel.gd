@tool
class_name BreakableBarrel
extends StaticBody2D

const CLOSED := preload("res://assets/location/barrel_closed.png")
const OPEN := preload("res://assets/location/barrel_opened.png")

@export var opened := false:
	set(value):
		opened = value
		queue_redraw()

var broken := false

@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent


func _ready() -> void:
	if not Engine.is_editor_hint():
		health.died.connect(_break)


func take_damage(amount: float) -> void:
	if not broken:
		health.take_damage(amount)


func _break() -> void:
	broken = true
	set_deferred("collision_layer", 0)
	hurtbox.set_active(false)
	queue_redraw()


func _draw() -> void:
	if not broken:
		var size := Vector2(11, 12 if opened else 13)
		draw_texture_rect(OPEN if opened else CLOSED, Rect2(-size * 0.5, size), false, Color("#baadbd"))
		return
	draw_line(Vector2(-4, 3), Vector2(-1, 1), Color("#80504d"), 2)
	draw_line(Vector2(1, 2), Vector2(4, 4), Color("#80504d"), 2)
