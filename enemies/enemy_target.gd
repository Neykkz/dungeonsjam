class_name EnemyTarget
extends Area2D

signal died(world_position: Vector2)
signal damaged(amount: float, health_left: float)

@export var max_health: float = 100.0
@export var body_size: Vector2 = Vector2(10, 10)

@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var health: float = 100.0
var _active := true


func _ready() -> void:
	add_to_group("enemies")
	health = max_health


func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO, _source: Node = null) -> void:
	if not _active:
		return
	health = maxf(0.0, health - amount)
	if knockback != Vector2.ZERO:
		position += knockback
	damaged.emit(amount, health)
	queue_redraw()
	if health <= 0.0:
		_die()


func reset_target(local_position: Vector2) -> void:
	position = local_position
	health = max_health
	_active = true
	visible = true
	set_deferred("monitorable", true)
	collision_shape.set_deferred("disabled", false)
	queue_redraw()


func _die() -> void:
	if not _active:
		return
	_active = false
	visible = false
	set_deferred("monitorable", false)
	collision_shape.set_deferred("disabled", true)
	died.emit(global_position)


func _draw() -> void:
	var half := body_size * 0.5
	draw_rect(Rect2(-half, body_size), Color("#f06b75"))
	draw_rect(Rect2(-half, body_size), Color("#7a2630"), false, 1.0)
