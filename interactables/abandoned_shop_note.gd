extends Area2D

@onready var floating: Node2D = $Float
@onready var _hover_y := floating.position.y
@onready var message: PanelContainer = $Float/Message
@onready var prompt: Label = $Float/Prompt

var _phase := 0.0
var _reader: Node2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_reader = body
		prompt.show()


func _on_body_exited(body: Node2D) -> void:
	if body == _reader:
		_reader = null
		prompt.hide()
		message.hide()


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_reader) or _reader.get("hp") <= 0 or not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	message.visible = not message.visible
	prompt.visible = not message.visible


func _process(delta: float) -> void:
	_phase = fposmod(_phase + delta * 2.3, TAU)
	floating.position.y = _hover_y + sin(_phase) * 2.2
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 3), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 10.0, Color("#21132265"), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	var center := floating.position
	var pulse := 0.5 + 0.5 * sin(_phase)
	for layer in range(4):
		var radius := 14.0 + layer * 3.2 + pulse * 2.0
		draw_circle(center, radius, Color(1.0, 0.72, 0.29, 0.065 - layer * 0.012), true, -1.0, true)
	for index in range(5):
		var angle := _phase + TAU * index / 5.0
		var spark := center + Vector2(cos(angle) * 22.0, sin(angle) * 11.0)
		var tint := Color(1.0, 0.89, 0.57, 0.55 + 0.35 * sin(angle))
		draw_rect(Rect2(spark.round(), Vector2(1, 1)), tint)
		draw_rect(Rect2(spark.round() + Vector2(-1, 0), Vector2(3, 1)), Color(tint, tint.a * 0.5))
