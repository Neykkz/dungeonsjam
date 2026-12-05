class_name ForkStaffWeapon
extends Weapon

## Вилка-посох: дробовик из трёх закрученных спагетти.
## Снаряды летят веером: центр, -18 градусов и +18 градусов.

@export var spread_degrees: float = 18.0
@export var projectile_count: int = 3


func _update_visual() -> void:
	super._update_visual()
	if _sprite != null:
		# The handle points down-left in the source texture.
		_sprite.rotation += 1.08


func _perform_attack() -> Node:
	if data.projectile_scene == null:
		return null
	var origin := global_position + aim_direction * attack_spawn_offset * _world_scale()
	var offsets: Array[float] = []
	if projectile_count <= 1:
		offsets.append(0.0)
	else:
		offsets.append(0.0)
		for index in range(1, projectile_count):
			var side := -1.0 if index % 2 == 1 else 1.0
			var layer := float(ceili(index / 2.0))
			offsets.append(deg_to_rad(spread_degrees) * side * layer)

	var first_attack: Node = null
	for offset in offsets:
		var direction := aim_direction.rotated(offset)
		var attack_node := _spawn_attack(origin, direction)
		if first_attack == null:
			first_attack = attack_node
	return first_attack
