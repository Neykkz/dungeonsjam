class_name LayerPierceComponent
extends Node

## Пробитие целей насквозь со снижением урона по слоям: 100 -> 70 -> 49...
## Помнит уже задетые цели, чтобы не наносить урон дважды.

signal target_pierced(target: Node2D, layer: int, damage: float)
signal pierce_finished

@export var base_damage: float = 100.0
@export var falloff: float = 0.7
## 0 — пробивать без ограничения.
@export var max_targets: int = 6

var _targets: Array[Node2D] = []
var _finished: bool = false


func reset(damage: float = -1.0) -> void:
	if damage >= 0.0:
		base_damage = damage
	_targets.clear()
	_finished = false


func get_next_damage() -> float:
	return base_damage * pow(falloff, float(_targets.size()))


func register_hit(target: Node2D) -> float:
	if _finished or target == null or target in _targets:
		return 0.0
	var layer := _targets.size()
	var current_damage := base_damage * pow(falloff, float(layer))
	_targets.append(target)
	target_pierced.emit(target, layer, current_damage)
	if max_targets > 0 and _targets.size() >= max_targets:
		_finished = true
		pierce_finished.emit()
	return current_damage


func has_hit(target: Node2D) -> bool:
	return target in _targets


func is_finished() -> bool:
	return _finished


func get_hit_count() -> int:
	return _targets.size()
