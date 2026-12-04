class_name BaguetteSpearEffect
extends Node2D

## Выпад багет-копья: вытянутый хитбокс протыкает всех врагов в ряд.
## Каждый враг получает урон один раз, удар не останавливается на первом.

signal finished
signal hit_count_changed(count: int)

@export var length: float = 38.0
@export var width: float = 7.0
@export var duration: float = 0.22
@export var knockback_force: float = 140.0

@onready var hitbox: HitboxComponent = $HitboxComponent

var hit_targets: Array[Node2D] = []
var _elapsed: float = 0.0
var _is_finished: bool = false


func _ready() -> void:
	add_to_group("player_attack")
	hitbox.auto_apply_damage = true
	hitbox.hit_once_per_target = true
	hitbox.max_targets = 0
	hitbox.set_source(self)
	hitbox.target_hit.connect(_on_target_hit)


func launch(origin: Vector2, direction: Vector2, base_damage: float) -> void:
	global_position = origin + direction * 8.0 * _world_scale()
	if direction != Vector2.ZERO:
		rotation = direction.angle()
	hitbox.damage = base_damage
	hitbox.knockback_force = knockback_force
	hitbox.reset_hits()
	hit_targets.clear()
	hit_count_changed.emit(0)
	queue_redraw()


func get_hit_count() -> int:
	return hit_targets.size()


func _process(delta: float) -> void:
	if _is_finished:
		return
	_elapsed += delta
	queue_redraw()
	if _elapsed >= duration:
		_finish()


func _on_target_hit(_hurtbox: Node, target: Node2D, _damage: float) -> void:
	if target == null or target in hit_targets:
		return
	hit_targets.append(target)
	hit_count_changed.emit(hit_targets.size())


func _draw() -> void:
	var progress := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	var alpha := 1.0 - progress * 0.65
	var half_width := width * 0.5
	draw_rect(Rect2(0, -half_width, length, width), Color(0.84, 0.56, 0.22, alpha))
	draw_rect(Rect2(0, -half_width + 1.0, length, 2.0), Color(0.97, 0.79, 0.45, alpha))
	draw_rect(Rect2(0, -half_width, length, width), Color(0.43, 0.25, 0.1, alpha), false, 1.0)
	var tip := PackedVector2Array([
		Vector2(length, -half_width),
		Vector2(length + 6.0, 0),
		Vector2(length, half_width)
	])
	draw_colored_polygon(tip, Color(0.96, 0.8, 0.52, alpha))
	for i in range(3):
		var score_x := 8.0 + i * 9.0
		draw_line(Vector2(score_x, -half_width + 1.0), Vector2(score_x + 2.0, half_width - 1.0), Color(0.58, 0.34, 0.13, alpha), 1.0)


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
