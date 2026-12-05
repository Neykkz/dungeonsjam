class_name WormWhipEffect
extends Node2D

## Хлыст червя: дуговой удар перед игроком.
## Сам эффект не знает о конкретной локации и работает с любым мобом.

signal finished

const STUN_DURATION := 0.25

@export var radius: float = 24.0
@export var duration: float = 0.24
@export var knockback_force: float = 90.0

@onready var splash: AreaSplashComponent = $AreaSplashComponent

var _elapsed: float = 0.0
var _is_finished: bool = false


func _ready() -> void:
	add_to_group("player_attack")
	splash.target_hit.connect(_stun_enemy)


func _stun_enemy(target: Node2D, _damage: float) -> void:
	if not target.is_in_group(&"enemies") or target.is_queued_for_deletion():
		return
	var stun := target.get_node_or_null("PainStunComponent") as PainStunComponent
	if stun == null:
		stun = PainStunComponent.new()
		stun.name = "PainStunComponent"
		target.add_child(stun)
	if stun.get_time_left() < STUN_DURATION:
		stun.apply_pain(STUN_DURATION, self, true, true)


func launch(origin: Vector2, direction: Vector2, base_damage: float) -> void:
	var aim := direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
	global_position = origin
	global_rotation = aim.angle()
	splash.set_source(self)
	splash.radius = radius
	splash.knockback_force = knockback_force
	splash.explode(global_position, base_damage, aim)
	queue_redraw()


func _process(delta: float) -> void:
	if _is_finished:
		return
	_elapsed += delta
	queue_redraw()
	if _elapsed >= duration:
		_finish()


func _draw() -> void:
	var progress := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	var alpha := 1.0 - smoothstep(0.30, 1.0, progress)
	var extension := smoothstep(0.0, 0.55, progress)
	var points := PackedVector2Array()
	for i in range(16):
		var t := float(i) / 15.0
		var x := lerpf(2.0, radius * lerpf(0.54, 1.0, extension), t)
		var curl := lerpf(-1.0, 0.64, extension)
		var y := sin(t * PI * 1.4) * radius * 0.30 * curl * (1.0 - t * 0.35)
		points.append(Vector2(x, y))
	draw_polyline(points, Color(0.72, 0.43, 0.18, alpha), 3.0)
	draw_polyline(points, Color(0.95, 0.78, 0.42, alpha * 0.7), 1.0)
	var tip := points[points.size() - 1]
	draw_circle(tip, 2.5, Color(0.91, 0.42, 0.54, alpha))


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()
