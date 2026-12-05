class_name BaguetteSpearEffect
extends Node2D

## Выпад багет-копья: вытянутый хитбокс протыкает всех врагов в ряд.
## Каждый враг получает урон один раз, удар не останавливается на первом.

signal finished
signal hit_count_changed(count: int)

const RANGE_MULTIPLIER := 2.0
const FORWARD_OFFSET := 8.0

@export var length: float = 38.0
@export var width: float = 7.0
@export var duration: float = 0.22
@export var knockback_force: float = 140.0

@onready var hitbox: HitboxComponent = $HitboxComponent
@onready var hit_shape: CollisionShape2D = $HitboxComponent/CollisionShape2D

var trail_in_hand := false
var reach_multiplier := 1.0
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


func launch(origin: Vector2, direction: Vector2, base_damage: float, reach_scale := 1.0) -> void:
	global_position = origin + direction * FORWARD_OFFSET * _world_scale()
	if direction != Vector2.ZERO:
		rotation = direction.angle()
	hitbox.damage = base_damage
	reach_multiplier = reach_scale * RANGE_MULTIPLIER
	var shape := hit_shape.shape as RectangleShape2D
	var reach := (FORWARD_OFFSET + length * reach_scale) * RANGE_MULTIPLIER
	shape.size = Vector2(reach - FORWARD_OFFSET, width)
	hit_shape.position.x = shape.size.x * 0.5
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


func get_progress() -> float:
	return clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)


func _draw() -> void:
	if not trail_in_hand:
		draw_trail(self, length)


func draw_trail(canvas: CanvasItem, reach: float) -> void:
	reach *= reach_multiplier
	var progress := get_progress()
	var strike := smoothstep(0.0, 0.37, progress)
	var alpha := 1.0 - smoothstep(0.15, 0.80, progress)
	var tip := Vector2(reach * lerpf(0.55, 1.0, strike), 0.0)
	var tail := tip - Vector2(reach * lerpf(0.63, 0.27, strike), 0.0)
	canvas.draw_colored_polygon(PackedVector2Array([
		tail,
		tip - Vector2(5.0, 1.7),
		tip,
		tip - Vector2(5.0, -1.7),
	]), Color(0.97, 0.84, 0.58, alpha))
	for side in [-1.0, 1.0]:
		var offset := Vector2(0.0, side * width * 0.21)
		canvas.draw_line(tail + offset, tip * 0.82 + offset, Color(0.95, 0.69, 0.35, alpha * 0.7), 1.0)


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
