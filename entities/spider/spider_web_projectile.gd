class_name SpiderWebProjectile
extends EnemyProjectile


func launch(origin: Vector2, aim: Vector2, web_damage: int, walls: int) -> void:
	global_position = origin
	damage = web_damage
	_start_flight(aim, walls)
	rotation = direction.angle()


func on_reflected(aim: Vector2) -> void:
	super.on_reflected(aim)
	_remaining = lifetime


func _draw() -> void:
	var pale := Color("#e1d8ef")
	draw_rect(Rect2(-5, -1, 10, 2), Color("#b6a8cc"))
	draw_rect(Rect2(-3, -2, 7, 4), pale)
	draw_rect(Rect2(-1, -3, 3, 6), pale)
	draw_rect(Rect2(0, -1, 2, 2), Color("#fff4ff"))
