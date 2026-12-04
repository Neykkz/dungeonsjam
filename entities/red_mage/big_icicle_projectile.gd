class_name BigIcicleProjectile
extends EnemyProjectile


func fire(origin: Vector2, aim: Vector2, wall_mask: int) -> void:
	global_position = origin
	_start_flight(aim, wall_mask)
	rotation = direction.angle()


func _hit_player(player: Node2D) -> void:
	if player.has_method("receive_frost_hit"):
		player.call("receive_frost_hit", damage)
