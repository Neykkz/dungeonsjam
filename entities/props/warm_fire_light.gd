extends PointLight2D


@export var flicker_speed := 1.0

@onready var _base_energy := energy
@onready var _phase := global_position.dot(Vector2(0.037, 0.053))
var _elapsed := 0.0


func _process(delta: float) -> void:
	_elapsed += delta * flicker_speed
	energy = _base_energy * (1.0 + 0.09 * sin(_elapsed * 8.0 + _phase) + 0.04 * sin(_elapsed * 13.0))
