class_name MagnetPickupComponent
extends Area2D

## Притягивает родительский подбираемый объект к игроку и сообщает о подборе.
## Подключайте signal picked_up к логике конкретного пикапа.

signal picked_up(collector: Node2D)

@export var player_group: StringName = &"player"
@export var auto_start: bool = true
@export var homing_speed: float = 520.0
@export var homing_acceleration: float = 1400.0
@export var pickup_distance: float = 10.0
@export var drop_duration: float = 0.28
@export var drop_distance: Vector2 = Vector2(16.0, 26.0)
@export var pickup_radius: float = 8.0
## Физический слой игрока.
@export_flags_2d_physics var player_layer: int = 1

var _dropping: bool = false
var _homing: bool = false
var _collected: bool = false
var _current_speed: float = 0.0


func _ready() -> void:
	monitoring = true
	monitorable = false
	collision_mask = player_layer
	if get_node_or_null("CollisionShape2D") == null:
		var collision := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = pickup_radius
		collision.shape = shape
		add_child(collision)
	body_entered.connect(_on_body_entered)
	call_deferred("_auto_activate")


func start_drop(direction: Vector2 = Vector2.ZERO) -> void:
	if _dropping or _homing or _collected:
		return
	var pickup := get_parent() as Node2D
	if pickup == null:
		_begin_homing()
		return
	_dropping = true
	if direction == Vector2.ZERO:
		direction = Vector2(randf_range(-1.0, 1.0), randf_range(0.4, 1.0)).normalized()
	var distance := randf_range(drop_distance.x, drop_distance.y)
	var target := pickup.global_position + direction.normalized() * distance
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(pickup, "global_position", target, drop_duration)
	tween.tween_callback(_begin_homing)


func _physics_process(delta: float) -> void:
	if not _homing or _collected:
		return
	var player := _find_player()
	var pickup := get_parent() as Node2D
	if player == null or pickup == null:
		return
	var to_player := player.global_position - pickup.global_position
	if to_player.length() <= pickup_distance:
		_collect(player)
		return
	_current_speed = minf(_current_speed + homing_acceleration * delta, homing_speed)
	pickup.global_position += to_player.normalized() * _current_speed * delta


func _auto_activate() -> void:
	if not auto_start or _dropping or _homing or _collected:
		return
	_begin_homing()


func _begin_homing() -> void:
	_dropping = false
	_homing = true
	_current_speed = homing_speed * 0.35


func _find_player() -> Node2D:
	var node := get_tree().get_first_node_in_group(player_group)
	return node as Node2D


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if body.is_in_group(player_group):
		_collect(body)


func _collect(collector: Node2D) -> void:
	if _collected or collector == null:
		return
	_collected = true
	_homing = false
	_dropping = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	picked_up.emit(collector)
