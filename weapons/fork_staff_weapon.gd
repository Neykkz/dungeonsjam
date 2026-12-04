class_name ForkStaffWeapon
extends Weapon

## Вилка-посох: дробовик из трёх закрученных спагетти.
## Снаряды летят веером: центр, -18 градусов и +18 градусов.

@export var spread_degrees: float = 18.0
@export var projectile_count: int = 3


func attack() -> bool:
	if data == null or data.projectile_scene == null:
		return false
	if _cooldown_left > 0.0 or _active_attack != null:
		return false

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
		var attack := SpawnUtils.spawn(self, data.projectile_scene, origin)
		if attack == null:
			continue
		if attack.has_method("launch"):
			attack.call("launch", global_position, direction, data.damage)
		if first_attack == null:
			first_attack = attack

	if first_attack == null:
		return false
	_track_active_attack(first_attack)
	attack_fired.emit(first_attack)
	return true


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
