extends Area2D

var _collected := false
var _lift := 0.0:
	set(value):
		_lift = value
		queue_redraw()

var _heart := PackedVector2Array([
	Vector2(-5, -3), Vector2(-2, -4), Vector2(0, -2), Vector2(2, -4),
	Vector2(5, -3), Vector2(5, 0), Vector2(0, 5), Vector2(-5, 0),
])


func _ready() -> void:
	body_entered.connect(_collect)


func start_drop(_direction: Vector2 = Vector2.ZERO) -> void:
	var hop := create_tween().set_trans(Tween.TRANS_QUAD)
	hop.tween_property(self, "_lift", 8.0, 0.13).set_ease(Tween.EASE_OUT)
	hop.tween_property(self, "_lift", 0.0, 0.17).set_ease(Tween.EASE_IN)


func _collect(body: Node2D) -> void:
	if _collected or not body.is_in_group("player") or not body.has_method("heal"):
		return
	if body.call("heal", 1):
		_collected = true
		GameAudio.play_cue(&"pickup")
		queue_free()


func _draw() -> void:
	draw_set_transform(Vector2(0, 3), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 5.0, Color("#16102599"))
	draw_set_transform(Vector2(0, -3.0 - _lift))
	draw_colored_polygon(_heart, Color("#69273c"))
	draw_set_transform(Vector2(0, -3.0 - _lift), 0.0, Vector2(0.76, 0.76))
	draw_colored_polygon(_heart, Color("#dc5260"))
	draw_rect(Rect2(-3, -2.5, 2, 1), Color("#ffd2ad"))
	draw_set_transform(Vector2.ZERO)
