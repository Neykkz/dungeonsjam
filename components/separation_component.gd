class_name SeparationComponent
extends Node

@export var ally_group: StringName = &"enemies"
@export var radius: float = 42.0


func get_steering(body: Node2D) -> Vector2:
	var steering := Vector2.ZERO
	for ally in get_tree().get_nodes_in_group(ally_group):
		if ally == body or not ally is Node2D or not ally.is_visible_in_tree() or ally.is_queued_for_deletion():
			continue
		var offset: Vector2 = body.global_position - ally.global_position
		var distance := offset.length()
		if distance > 0.01 and distance < radius:
			steering += offset / distance * (1.0 - distance / radius)
		elif distance <= 0.01:
			steering += Vector2.RIGHT if body.get_instance_id() > ally.get_instance_id() else Vector2.LEFT
	return steering.limit_length()
