class_name EnemyTarget
extends Node2D

signal died(world_position: Vector2)
signal damaged(amount: float, health_left: float)

@export var max_health: float = 100.0
@export var body_size: Vector2 = Vector2(10, 10)

@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var knockback: KnockbackComponent = $KnockbackComponent

var _active: bool = true


func _ready() -> void:
	add_to_group("enemies")
	health.max_health = max_health
	health.reset()
	health.damaged.connect(_on_health_damaged)
	health.died.connect(_on_health_died)
	queue_redraw()


## Совместимый вход для старых вызовов. Новые атаки используют HurtboxComponent.
func take_damage(amount: float, knockback_vector: Vector2 = Vector2.ZERO, source: Node = null) -> void:
	if not _active:
		return
	hurtbox.receive_hit(amount, source, knockback_vector.normalized(), knockback_vector.length() * 20.0)


func reset_target(local_position: Vector2) -> void:
	position = local_position
	health.reset()
	knockback.reset()
	hurtbox.set_active(true)
	_active = true
	visible = true
	queue_redraw()


func _on_health_damaged(amount: float, health_left: float) -> void:
	damaged.emit(amount, health_left)
	queue_redraw()


func _on_health_died() -> void:
	if not _active:
		return
	_active = false
	visible = false
	hurtbox.set_active(false)
	died.emit(global_position)


func _draw() -> void:
	var half := body_size * 0.5
	draw_rect(Rect2(-half, body_size), Color("#f06b75"))
	draw_rect(Rect2(-half, body_size), Color("#7a2630"), false, 1.0)
