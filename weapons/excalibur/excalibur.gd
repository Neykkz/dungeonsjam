class_name Excalibur
extends Weapon

const Combat := preload("res://weapons/excalibur/excalibur_combat.gd")
const Slash := preload("res://weapons/excalibur/excalibur_slash.gd")

@export var attack_cooldown := 0.42
@export var melee_damage := 1.5
@export var wave_damage := 1.2
@export var holy_wave_damage := 2.5
@export var radius := 76.0
@export var knockback_force := 480.0

var combo_step := 0


func _ready() -> void:
	super._ready()
	var glow := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	glow.tween_property(_sprite, "self_modulate", Color(1.5, 1.25, 0.72, 1), 0.55)
	glow.tween_property(_sprite, "self_modulate", Color(1.0, 0.92, 0.67, 1), 0.55)


func _update_visual() -> void:
	super._update_visual()
	if _sprite != null:
		_sprite.rotation += PI * 0.5


func _get_attack_cooldown() -> float:
	return attack_cooldown


func _perform_attack() -> Node:
	var container := SpawnUtils.get_container(self) as Node2D
	if container == null or data.projectile_scene == null:
		return null

	combo_step = combo_step % 3 + 1
	var holy := combo_step == 3
	var direction := get_launch_direction()
	var origin := global_position
	if get_parent() is Node2D and get_parent().get_parent() is Node2D:
		origin = get_parent().get_parent().global_position

	var slash := Slash.new()
	slash.radius = radius
	slash.holy = holy
	container.add_child(slash)
	slash.global_transform = Transform2D(direction.angle(), origin)
	slash.clear_projectiles()
	_strike(slash, origin, direction)

	var wave := data.projectile_scene.instantiate() as ExcaliburWave
	container.add_child(wave)
	wave.launch(origin, direction, get_attack_damage(holy_wave_damage if holy else wave_damage), holy)
	if holy:
		$ScreenShakeComponent.shake(1.7, 0.15)
	return wave


func _strike(slash: Node2D, origin: Vector2, direction: Vector2) -> void:
	var space := get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = radius
	var hit_targets: Array[Node2D] = []
	for hurtbox in Combat.hurtboxes(space, shape, Transform2D(0.0, origin)):
		var target := hurtbox.get_actor()
		if target in hit_targets or not _in_front(target.global_position - origin, direction):
			continue
		var wall := Combat.wall_hit(space, origin, target.global_position)
		if not wall.is_empty() and wall.get("collider") != target:
			continue
		hit_targets.append(target)
		hurtbox.receive_hit(get_attack_damage(melee_damage), slash, direction, knockback_force, origin, false)


func _in_front(offset: Vector2, direction: Vector2) -> bool:
	return offset.is_zero_approx() or offset.normalized().dot(direction) >= cos(deg_to_rad(72.0))
