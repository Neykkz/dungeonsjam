class_name Mimic
extends CharacterBody2D

## Сундук-мимик: красная вспышка, тряска, быстрый выпад и укус ровно на 1 HP.
## Сцена автономна и не знает, в какой комнате она появилась.
## Перемещение идёт через velocity + move_and_slide(), поэтому стены комнаты
## остаются непреодолимыми и для выпада, и для отступления.

enum State { IDLE, LUNGE, WAIT, RETREAT, DONE }

## Желаемое время выпада/отступления и страховочный предел скорости,
## чтобы тело не проскакивало тонкие стены за один физический кадр.
@export var lunge_duration: float = 0.18
@export var max_lunge_speed: float = 1800.0
@export var retreat_duration: float = 0.22
@export var max_retreat_speed: float = 1600.0
@export var bite_wait: float = 0.28

@onready var screen_shake: ScreenShakeComponent = $ScreenShakeComponent

var _home: Vector2
var _jaw := 0.0
var _state: State = State.IDLE
var _state_time: float = 0.0
var _state_duration: float = 0.0
var _move_speed: float = 0.0
var _target: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("encounter")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_home = global_position
	_capture_home.call_deferred()
	set_physics_process(false)
	modulate = Color(1, 0.35, 0.35)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.22)
	screen_shake.shake(2.0, 0.2)
	_attack.call_deferred()


## Страховка для спавнеров, которые выставляют позицию сразу после add_child().
func _capture_home() -> void:
	if is_inside_tree():
		_home = global_position


func _attack() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		queue_free()
		return

	create_tween().tween_property(self, "_jaw", 1.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.14).timeout
	if not is_inside_tree():
		return

	_target = player.global_position + Vector2(0, -6)
	var lunge_distance := global_position.distance_to(_target)
	var lunge_speed := minf(max_lunge_speed, lunge_distance / maxf(lunge_duration, 0.001))
	lunge_speed = maxf(lunge_speed, 1.0)
	_begin_state(State.LUNGE, lunge_distance / lunge_speed, lunge_speed)
	while is_inside_tree() and _state == State.LUNGE:
		await get_tree().physics_frame
	if not is_inside_tree():
		return

	create_tween().tween_property(self, "_jaw", 0.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bite(player)
	screen_shake.shake(3.0, 0.18)
	await get_tree().create_timer(bite_wait).timeout
	if not is_inside_tree():
		return

	var retreat_distance := global_position.distance_to(_home)
	var retreat_speed := minf(max_retreat_speed, retreat_distance / maxf(retreat_duration, 0.001))
	retreat_speed = maxf(retreat_speed, 1.0)
	var retreat_time := retreat_distance / retreat_speed
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, retreat_time)
	_begin_state(State.RETREAT, retreat_time, retreat_speed)
	while is_inside_tree() and _state == State.RETREAT:
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	queue_free()


func _physics_process(delta: float) -> void:
	match _state:
		State.LUNGE:
			_state_time += delta
			_move_toward_position(_target, _move_speed, delta)
			if _state_time >= _state_duration:
				_stop_state(State.WAIT)
		State.RETREAT:
			_state_time += delta
			_move_toward_position(_home, _move_speed, delta)
			if _state_time >= _state_duration:
				_stop_state(State.DONE)


func _begin_state(next_state: State, duration: float, speed: float) -> void:
	_state = next_state
	_state_time = 0.0
	_state_duration = maxf(duration, 0.0)
	_move_speed = maxf(speed, 1.0)
	velocity = Vector2.ZERO
	set_physics_process(true)


func _stop_state(next_state: State) -> void:
	_state = next_state
	velocity = Vector2.ZERO
	set_physics_process(false)


func _move_toward_position(target: Vector2, speed: float, delta: float) -> void:
	var offset := target - global_position
	var distance := offset.length()
	if distance <= 0.5:
		velocity = Vector2.ZERO
		return
	if is_on_wall():
		velocity = Vector2.ZERO
		return
	var step := minf(speed, distance / maxf(delta, 0.0001))
	velocity = offset / distance * step
	move_and_slide()


func _bite(player: Node2D) -> void:
	if is_instance_valid(player) and to_local(player.global_position).length() <= 15.0 and player.has_method("take_damage"):
		player.call("take_damage", 1)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2(0, 9), 10.0, Color(0.0, 0.0, 0.0, 0.25))
	var hinge := -roundf(_jaw * 6.0)
	draw_rect(Rect2(-11, hinge, 22, 9.0 - hinge), Color("#2a1710"))
	draw_rect(Rect2(-10, 3, 20, 5), Color("#8a4a1f"))
	draw_rect(Rect2(-9, hinge + 1.0, 18, 3.0 - hinge), Color("#1a0808"))
	draw_rect(Rect2(-6, 1, 5, 2), Color("#c9504a"))
	for index in range(4):
		var tooth_x := -7.0 + index * 4.0
		draw_rect(Rect2(tooth_x, hinge + 1.0, 2, 2), Color("#f4ead7"))
		draw_rect(Rect2(tooth_x + 1.0, 2, 2, 2), Color("#f4ead7"))
	draw_set_transform(Vector2(0.0, hinge))
	draw_rect(Rect2(-11, -9, 22, 10), Color("#2a1710"))
	draw_rect(Rect2(-10, -8, 20, 8), Color("#8a4a1f"))
	draw_rect(Rect2(-9, -7, 18, 3), Color("#b76a2b"))
	draw_rect(Rect2(-7, -6, 3, 3), Color("#ff3b30"))
	draw_rect(Rect2(4, -6, 3, 3), Color("#ff3b30"))
	draw_set_transform(Vector2.ZERO)
