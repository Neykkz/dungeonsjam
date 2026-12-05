class_name CoinDropComponent
extends Node

## Переиспользуемый дроп монет: слушает HealthComponent.died и создаёт
## монеты в текущей комнате. Не зависит от конкретного врага.

@export var coin_scene: PackedScene
@export var health_component: HealthComponent
@export_range(0, 20) var coin_count := 1
## Небольшой разброс, чтобы монета не появлялась ровно в центре трупа.
@export var drop_direction: Vector2 = Vector2.ZERO

func _ready() -> void:
	if health_component == null:
		health_component = _find_health_component()
	if health_component != null:
		health_component.died.connect(_on_died)


func _on_died() -> void:
	if coin_scene == null or not is_inside_tree():
		return

	var owner_node := get_parent() as Node2D
	var spawn_position := owner_node.global_position if owner_node != null else Vector2.ZERO
	var container := SpawnUtils.get_container(self)
	for index in coin_count:
		var direction := drop_direction
		if direction == Vector2.ZERO:
			direction = Vector2(randf_range(-1.0, 1.0), randf_range(0.4, 1.0))
		CoinDropComponent._spawn_coin.call_deferred(container, coin_scene, spawn_position, direction)


static func _spawn_coin(container: Node, scene: PackedScene, spawn_position: Vector2, direction: Vector2) -> void:
	if not is_instance_valid(container) or not container.is_inside_tree() or container.is_queued_for_deletion():
		return
	var coin := scene.instantiate()
	if coin is Node2D and container is Node2D:
		coin.position = container.to_local(spawn_position)
	container.add_child(coin)
	if coin is Node2D and not container is Node2D:
		coin.global_position = spawn_position
	if coin.has_method("start_drop"):
		coin.call("start_drop", direction)


func _find_health_component() -> HealthComponent:
	var owner_node := get_parent()
	if owner_node == null:
		return null
	var direct := owner_node.get_node_or_null("HealthComponent")
	if direct is HealthComponent:
		return direct as HealthComponent
	for child in owner_node.get_children():
		if child is HealthComponent:
			return child as HealthComponent
	return null
