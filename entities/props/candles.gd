extends Node2D

const FLAME_TIPS := [Vector2(-3.8, -1.3), Vector2(0, -5.1), Vector2(3.0, -2.2)]

@onready var _phase := global_position.x * 0.071
var _elapsed := 0.0


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	for index in FLAME_TIPS.size():
		var flutter := sin(_elapsed * (9.0 + index * 1.7) + _phase + index)
		var tip: Vector2 = FLAME_TIPS[index]
		var glow := Color(1.0, 0.77, 0.39, 0.36 + flutter * 0.14)
		draw_circle(tip, 0.7 + flutter * 0.18, glow)
