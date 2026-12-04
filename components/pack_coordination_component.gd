class_name PackCoordinationComponent
extends Node

@export var ally_group: StringName = &"enemies"
@export var alert_radius: float = 260.0

var _alerted := false


func is_alerted() -> bool:
	return _alerted


func alert_pack(target: Node2D) -> void:
	if _alerted:
		return
	_alerted = true
	var body := get_parent() as Node2D
	for ally in get_tree().get_nodes_in_group(ally_group):
		if ally == body or not ally is Node2D or ally.is_queued_for_deletion():
			continue
		if body.global_position.distance_to(ally.global_position) <= alert_radius and ally.has_method("alert_to_player"):
			ally.alert_to_player(target)
