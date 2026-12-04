class_name SpawnUtils
extends RefCounted

## Кросс-локационный спавн. Сначала ищет контейнер в группе "world_entities",
## иначе использует текущую сцену. Без жёстких путей к конкретному уровню.

const WORLD_GROUP := &"world_entities"


static func get_container(context: Node) -> Node:
	if context == null:
		return null
	var tree := context.get_tree()
	if tree == null:
		return null
	var grouped := tree.get_first_node_in_group(WORLD_GROUP)
	if grouped != null:
		return grouped
	if tree.current_scene != null:
		return tree.current_scene
	return context.get_parent()


static func spawn(
	context: Node, scene: PackedScene, global_position: Vector2 = Vector2.ZERO, container: Node = null
) -> Node:
	if scene == null:
		return null
	var instance := scene.instantiate()
	if container == null:
		container = get_container(context)
	if container == null:
		instance.free()
		return null
	container.add_child(instance)
	if instance is Node2D:
		(instance as Node2D).global_position = global_position
	return instance
