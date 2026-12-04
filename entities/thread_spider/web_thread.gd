class_name WebThread
extends Area2D

@onready var _line: Line2D = $Line2D
@onready var _reach: CollisionShape2D = $CollisionShape2D

var _slow_duration: float


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func stretch(endpoint: Vector2, slow_duration: float) -> void:
	var offset := to_local(endpoint)
	_slow_duration = slow_duration
	_line.points = PackedVector2Array([Vector2.ZERO, offset])
	var shape := RectangleShape2D.new()
	shape.size = Vector2(offset.length(), 3.0)
	_reach.shape = shape
	_reach.position = offset * 0.5
	_reach.rotation = offset.angle()


func _on_body_entered(body: Node2D) -> void:
	if not is_queued_for_deletion() and body.is_in_group("player") and body.has_method("apply_web_slow"):
		body.call("apply_web_slow", _slow_duration)
