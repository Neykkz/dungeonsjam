class_name WormWhipEffect
extends Node2D

## Хлыст червя: дуговой удар перед игроком.
## Сам эффект не знает о конкретной локации и работает с любым мобом.

signal finished

const STUN_DURATION := 0.25
const CRACK_PROGRESS := 0.43

@export var radius: float = 24.0
@export var duration: float = 0.24
@export var knockback_force: float = 90.0

@onready var splash: AreaSplashComponent = $AreaSplashComponent

var _elapsed: float = 0.0
var _is_finished: bool = false
var _aim := Vector2.RIGHT
var _damage := 0.0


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
	_aim = aim
	_damage = base_damage
	splash.set_source(self)
	splash.radius = radius
	splash.knockback_force = knockback_force
	queue_redraw()


func _process(delta: float) -> void:
	if _is_finished:
		return
	var crack_time := duration * CRACK_PROGRESS
	var crossed_crack := _elapsed < crack_time and _elapsed + delta >= crack_time
	_elapsed += delta
	if crossed_crack:
		splash.explode(global_position, _damage, _aim)
	queue_redraw()
	if _elapsed >= duration:
		_finish()


func _draw() -> void:
	var progress := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	var cast := smoothstep(0.0, CRACK_PROGRESS, progress)
	var retract := smoothstep(CRACK_PROGRESS, 1.0, progress)
	var alpha := 1.0 - smoothstep(0.65, 1.0, progress)
	var length := radius * lerpf(0.40, 1.0, cast) * lerpf(1.0, 0.38, retract)
	var wave_position := lerpf(0.0, 1.0, cast)
	var sweep := lerpf(-0.85, 0.0, cast) + 0.85 * retract
	var points := PackedVector2Array()
	for i in range(21):
		var t := float(i) / 20.0
		var wave := sin((t - wave_position) * TAU) * exp(-pow((t - wave_position) * 4.0, 2.0))
		var curl := sin(t * PI * 1.3) * (1.0 - cast + retract)
		var y := (wave * 0.16 * (1.0 - retract) + curl * 0.22) * radius * t
		points.append(Vector2(lerpf(2.0, length, t), y).rotated(sweep * t))
	draw_polyline(points, Color(0.39, 0.16, 0.17, alpha), 4.0, true)
	draw_polyline(points, Color(0.91, 0.54, 0.56, alpha), 2.4, true)
	var tip := points[points.size() - 1]
	draw_circle(tip, 1.8, Color(1.0, 0.71, 0.67, alpha), true, -1.0, true)
	var flash := 1.0 - smoothstep(0.0, 0.16, absf(progress - CRACK_PROGRESS))
	if flash > 0.0:
		draw_arc(tip - Vector2(3.0, 0.0), 4.0, -0.85, 0.85, 12,
			Color(1.0, 0.86, 0.72, flash), 1.1, true)


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()
