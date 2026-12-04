class_name DynamiteWeapon
extends Weapon

## Шашка динамита бросается в сторону курсора.
## В headless-режиме и при отсутствии мыши используется обычное прицеливание.

@export var use_mouse_aim: bool = true


func get_launch_direction() -> Vector2:
	if use_mouse_aim and DisplayServer.get_name() != "headless":
		var to_mouse := get_global_mouse_position() - global_position
		if to_mouse.length() > 4.0:
			return to_mouse.normalized()
	return aim_direction
