class_name MageFireball
extends Area2D

const FIREBALL := preload("res://assets/enemies/mage_fireball.png")
const FIREBALL_REGION := Rect2(61, 35, 124, 153)
const SPEED := 92.0
const LIFETIME := 3.0

@onready var reflection: ReflectableProjectileComponent = $ReflectableProjectileComponent

var direction := Vector2.RIGHT
var elapsed := 0.0
var time_to_target := 0.0
var spent := false
var arena: Node


func _ready() -> void:
	arena = get_tree().get_first_node_in_group("play_bounds")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func launch(target: Vector2, facing: float) -> void:
	var offset := target - global_position
	direction = offset.normalized() if not offset.is_zero_approx() else Vector2(facing, 0)
	var world_speed := SPEED * get_global_transform().x.length()
	time_to_target = offset.length() / world_speed


func on_reflected(_aim: Vector2) -> void:
	# Reflected fire still stops at physical props.
	collision_mask |= 2


func _physics_process(delta: float) -> void:
	if spent:
		return
	elapsed += delta
	position += direction * SPEED * delta
	if elapsed >= LIFETIME:
		finish()
		return
	if is_instance_valid(arena):
		var bounds: Rect2 = arena.call("get_play_bounds")
		if not bounds.has_point(global_position):
			finish()
			return
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if spent:
		return
	if body is BreakableBarrel:
		body.take_damage(2.0)
	elif body.is_in_group("dungeon_hero"):
		if reflection.is_reflected:
			return
		body.call("take_damage", 2)
	finish()


func _on_area_entered(area: Area2D) -> void:
	if spent or not reflection.is_reflected:
		return
	var hurtbox := area as HurtboxComponent
	if hurtbox != null and hurtbox.receive_hit(1.25, self, direction, 65.0, global_position):
		finish()


func finish() -> void:
	spent = true
	queue_free()


func _draw() -> void:
	var progress := minf(elapsed / maxf(time_to_target, 0.001), 1.0)
	var height := lerpf(21.0, 5.0, progress)
	var center := Vector2(0, -height)
	var size := FIREBALL_REGION.size * 0.12
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 5.0, Color("#2c1519a0"))
	draw_set_transform(Vector2.ZERO)
	draw_circle(center, 10.0, Color(1.0, 0.3, 0.04, 0.18))
	draw_texture_rect_region(FIREBALL, Rect2(center - size / 2.0, size), FIREBALL_REGION)
