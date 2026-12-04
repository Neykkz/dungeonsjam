class_name WaveDirector
extends Node

@export var spawn_pool: Array[EnemySpawnConfig] = []


func spawn_wave(container: Node2D, points: Array[Vector2], budget: int) -> Array[Node2D]:
	var candidates: Array[EnemySpawnConfig] = []
	for config in spawn_pool:
		if config != null and config.enemy_scene != null and config.cost > 0:
			candidates.append(config)

	var spawned: Array[Node2D] = []
	for point in points:
		var affordable := candidates.filter(func(config: EnemySpawnConfig) -> bool:
			return config.cost <= budget
		)
		if affordable.is_empty():
			break
		var chosen: EnemySpawnConfig = affordable.pick_random()
		var enemy := chosen.enemy_scene.instantiate() as Node2D
		enemy.position = container.to_local(point)
		container.add_child(enemy)
		spawned.append(enemy)
		budget -= chosen.cost
	return spawned
