class_name DynamiteProjectile
extends Node2D

## Шашка динамита: летит к точке броска, падает, горит ровно 1.5 секунды
## и взрывается по круговой области с высоким уроном и отбрасыванием.

signal finished

const DEFAULT_BLAST_RADIUS := 24.0
const SELF_DAMAGE := 1

@export var fuse_time: float = 1.5
@export var flight_time: float = 0.35
@export var throw_distance: float = 64.0
@export var radius: float = DEFAULT_BLAST_RADIUS
@export var knockback_force: float = 320.0
@export var spin_speed: float = 9.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var splash: AreaSplashComponent = $AreaSplashComponent
@onready var shake: ScreenShakeComponent = $ScreenShakeComponent

var _start_position: Vector2 = Vector2.ZERO
var _land_position: Vector2 = Vector2.ZERO
var _damage: float = 100.0
var _elapsed: float = 0.0
var _explosion_elapsed: float = 0.0
var _landed: bool = false
var _exploded: bool = false
var _is_finished: bool = false


func _ready() -> void:
	add_to_group("player_attack")
	splash.set_source(self)


static func get_landing_position(context: Node, origin: Vector2, direction: Vector2, distance: float) -> Vector2:
	var offset := direction.normalized() * distance
	var room := context.get_tree().current_scene
	if room == null or not room.has_method("get_play_bounds"):
		room = context.get_tree().get_first_node_in_group("play_bounds")
	if room == null or not room.has_method("get_play_bounds"):
		return origin + offset

	var bounds: Rect2 = room.get_play_bounds()
	if not bounds.has_area():
		return origin + offset
	origin = origin.clamp(bounds.position, bounds.end)
	var travel := 1.0
	for axis in range(2):
		if not is_zero_approx(offset[axis]):
			var edge := bounds.end[axis] if offset[axis] > 0.0 else bounds.position[axis]
			travel = minf(travel, (edge - origin[axis]) / offset[axis])
	return origin + offset * travel


func launch(origin: Vector2, direction: Vector2, base_damage: float) -> void:
	var aim := direction if not direction.is_zero_approx() else Vector2.RIGHT
	launch_at(origin, get_landing_position(self, origin, aim, throw_distance * _world_scale()), base_damage)


func launch_at(origin: Vector2, landing: Vector2, base_damage: float) -> void:
	global_position = origin
	_start_position = origin
	_land_position = landing
	_damage = base_damage
	_elapsed = 0.0
	_explosion_elapsed = 0.0
	_landed = false
	_exploded = false
	_is_finished = false
	sprite.visible = true
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _is_finished:
		return
	if _exploded:
		_explosion_elapsed += delta
		queue_redraw()
		if _explosion_elapsed >= 0.3:
			_finish()
		return

	_elapsed += delta
	if not _landed:
		var progress := clampf(_elapsed / maxf(flight_time, 0.001), 0.0, 1.0)
		global_position = _start_position.lerp(_land_position, progress)
		sprite.position.y = -sin(progress * PI) * 14.0
		sprite.rotation += spin_speed * delta
		if progress >= 1.0:
			_landed = true
			sprite.position = Vector2.ZERO
			sprite.rotation = 0.0
			queue_redraw()

	if _elapsed >= fuse_time:
		_explode()
	queue_redraw()


func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	_explosion_elapsed = 0.0
	sprite.visible = false
	splash.radius = radius
	splash.knockback_force = knockback_force
	splash.explode(global_position, _damage)
	var hero := get_tree().get_first_node_in_group("player") as Node2D
	var blast_radius := radius * _world_scale()
	if hero != null and global_position.distance_squared_to(hero.global_position) <= blast_radius * blast_radius:
		hero.take_damage(SELF_DAMAGE)
	shake.shake(4.0, 0.25)
	queue_redraw()


func _draw() -> void:
	if _exploded:
		var progress := clampf(_explosion_elapsed / 0.3, 0.0, 1.0)
		var alpha := 1.0 - progress
		var ring_radius := radius * (0.25 + progress * 1.1)
		draw_circle(Vector2.ZERO, ring_radius, Color(1.0, 0.48, 0.12, alpha * 0.25))
		draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 28, Color(1.0, 0.85, 0.35, alpha), 3.0)
		return

	var shadow_position := to_local(_land_position)
	draw_circle(shadow_position + Vector2(0, 2), 5.0, Color(0.0, 0.0, 0.0, 0.28))
	if _landed:
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.43, 0.19, 0.1))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1.0, 0.59, 0.27, 0.75), 1.0)
		var flicker := 0.6 + 0.4 * sin(_elapsed * 36.0)
		draw_line(Vector2(2, -8), Vector2(4, -12), Color(0.4, 0.25, 0.1, 0.9), 1.0)
		draw_circle(Vector2(4, -12), 2.0, Color(1.0, 0.85, 0.2, flicker))
		draw_circle(Vector2(4, -12), 1.0, Color(1.0, 1.0, 0.7, flicker))


func _finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	finished.emit()
	queue_free()


func _world_scale() -> float:
	var scale_value := absf(get_global_transform().get_scale().x)
	return scale_value if scale_value > 0.0001 else 1.0
