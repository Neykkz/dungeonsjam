class_name ScreenShakeComponent
extends Node

## Тряска текущей сцены без камеры и без жёстких путей к уровню.
## Можно добавить к любому эффекту и вызвать shake().

@export var default_strength: float = 2.0
@export var default_duration: float = 0.2
@export var steps: int = 6

var _target: Node2D
var _base_position: Vector2
var _tween: Tween


func shake(strength: float = -1.0, duration: float = -1.0) -> void:
	var shake_strength := default_strength if strength < 0.0 else strength
	var shake_duration := default_duration if duration < 0.0 else duration
	if _target == null or not is_instance_valid(_target):
		_target = get_tree().current_scene as Node2D
		if _target == null:
			return
		_base_position = _target.position
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_target.position = _base_position

	var step_time := maxf(shake_duration / float(maxi(steps, 1) + 1), 0.01)
	_tween = _target.create_tween()
	for i in range(steps):
		var offset := Vector2(
			randf_range(-shake_strength, shake_strength),
			randf_range(-shake_strength, shake_strength)
		)
		_tween.tween_property(_target, "position", _base_position + offset, step_time)
	_tween.tween_property(_target, "position", _base_position, step_time)


func _exit_tree() -> void:
	if _target != null and is_instance_valid(_target):
		_target.position = _base_position
