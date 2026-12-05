@tool
extends CharacterBody2D

signal defeated
signal health_changed

const Motion := preload("res://entities/actor_motion.gd")
const SLIME_HP := 3
const SLIME_HURT_FLASH := 0.14
const SLIME_BITE_START_RANGE := 17.0
const SLIME_BITE_HIT_RANGE := 20.0
const SLIME_BITE_WINDUP := 0.38
const SLIME_BITE_ACTIVE := 0.16
const SLIME_BITE_RECOVERY := 0.82
const SLIME_BITE_DURATION := SLIME_BITE_WINDUP + SLIME_BITE_ACTIVE + SLIME_BITE_RECOVERY
const SLIME_SPEED := 12.0
const SLIME_ACCELERATION := 20.0
const SLIME_SLOWDOWN_DISTANCE := 12.0
const SLIME_STOP_DISTANCE := 13.0
const BOSS_HP := 9
const BOSS_SPEED := 17.0
const BOSS_SLAM_WINDUP := 0.65
const BOSS_SLAM_RANGE := 24.0
const BOSS_SLAM_DURATION := 1.55
const SLIME := preload("res://assets/enemies/exec-e83dee09-a02a-4a3d-ac42-df920d34a400.png")
const SLIME_WINDUP_REGION := Rect2(532, 109, 468, 323)
const SLIME_BITE_REGION := Rect2(1044, 109, 468, 323)
const SLIME_IDLE_REGION := Rect2(20, 132, 462, 300)
const SLIME_CRAWL_REGIONS := [
	SLIME_IDLE_REGION,
	Rect2(532, 644, 462, 300),
	Rect2(1044, 644, 462, 300),
	Rect2(532, 644, 462, 300),
]


@export var movement_bounds := Rect2()
@export var is_boss := false

@onready var max_hp := BOSS_HP if is_boss else SLIME_HP
@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent

var hp: float:
	get:
		return health.health

var crawl_velocity := Vector2.ZERO
var knockback_velocity := Vector2.ZERO
var knockback_blocked := false
var ai_paused := false
var facing_x := 1.0
var phase := 0.0
var squash := 0.0
var hurt_flash := 0.0
var bite_time := -1.0
var bite_direction := Vector2.RIGHT


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	health.set_max_health(max_hp)
	if is_boss:
		# The boss sprite is drawn 1.8x larger; keep the hurtbox on the art.
		var hurt_shape := $HurtboxComponent/CollisionShape2D as Node2D
		hurt_shape.scale = Vector2.ONE * 1.8
		hurt_shape.position = Vector2(0, -5.5)
		$HealthBar.queue_free()
		set_meta(&"boss_title", "Король слизней")
		add_to_group(&"boss_hud")
		add_to_group(&"attack_control_immune")
	health.damaged.connect(_on_damage)
	health.died.connect(_on_death)


func take_damage(amount: float) -> void:
	health.take_damage(amount)


func apply_knockback(direction: Vector2, force: float) -> void:
	if hp > 0 and not is_boss:
		knockback_blocked = false
		knockback_velocity = (knockback_velocity + direction * force).limit_length(260.0)


func get_knockback_speed() -> float:
	return knockback_velocity.length()


func is_knockback_blocked() -> bool:
	return is_boss or knockback_blocked


func set_ai_paused(paused: bool) -> void:
	ai_paused = paused
	if paused:
		crawl_velocity = Vector2.ZERO
		bite_time = -1.0
	queue_redraw()


func _on_damage(_amount: float, _health_left: float) -> void:
	hurt_flash = SLIME_HURT_FLASH
	queue_redraw()
	health_changed.emit()


func _on_death() -> void:
	hide()
	hurtbox.set_active(false)
	defeated.emit()
	queue_free()


func update_hit_reaction(delta: float) -> void:
	hurt_flash = maxf(0.0, hurt_flash - delta)
	if knockback_velocity != Vector2.ZERO:
		var motion := knockback_velocity * KnockbackComponent.TRAVEL_MULTIPLIER * delta
		var moved := Motion.move(self, motion, movement_bounds)
		knockback_blocked = moved < motion.length() * 0.15
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 900.0 * delta)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or hp == 0:
		return
	var hero = get_tree().get_first_node_in_group("dungeon_hero")
	if hero == null or hero.hp == 0:
		return
	update_hit_reaction(delta)
	if ai_paused:
		queue_redraw()
		return
	var toward_player := to_local(hero.global_position)
	var windup := BOSS_SLAM_WINDUP if is_boss else SLIME_BITE_WINDUP
	if bite_time >= 0.0:
		var previous_time := bite_time
		bite_time += delta
		if previous_time < windup and bite_time >= windup:
			_hit_bite(hero, toward_player)
		if bite_time >= (BOSS_SLAM_DURATION if is_boss else SLIME_BITE_DURATION):
			bite_time = -1.0
	elif _can_start_bite(toward_player):
		bite_direction = toward_player.normalized()
		if absf(toward_player.x) > 1.5:
			facing_x = signf(toward_player.x)
		crawl_velocity = Vector2.ZERO
		squash = 0.0
		bite_time = 0.0
	else:
		crawl(toward_player, delta)
	queue_redraw()


func _can_start_bite(toward_player: Vector2) -> bool:
	var target := to_global(toward_player.limit_length(SLIME_BITE_START_RANGE))
	var obstacle := _bite_obstacle(target)
	if BreakableFurniture.is_decor_hurtbox(obstacle):
		return obstacle.can_receive_hit()
	return obstacle == null and toward_player.length() <= SLIME_BITE_START_RANGE


func _hit_bite(hero: Node2D, toward_player: Vector2) -> void:
	var reach := BOSS_SLAM_RANGE if is_boss else SLIME_BITE_HIT_RANGE
	var distance := toward_player.length()
	var facing_hero := is_boss or toward_player.dot(bite_direction) >= 0.6 * distance
	var hero_in_reach := distance <= reach and facing_hero
	var target := hero.global_position if hero_in_reach else to_global(bite_direction * reach)
	var obstacle := _bite_obstacle(target)
	var damage := 2 if is_boss else 1
	if BreakableFurniture.is_decor_hurtbox(obstacle):
		obstacle.receive_hit(damage, self)
	elif obstacle == null and hero_in_reach:
		hero.call("take_damage", damage)


func _bite_obstacle(target: Vector2) -> Object:
	var ray := PhysicsRayQueryParameters2D.create(
		global_position, target, collision_mask | BreakableFurniture.DAMAGE_LAYER, [get_rid()]
	)
	ray.collide_with_areas = true
	ray.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(ray).get("collider")


func crawl(toward_player: Vector2, delta: float) -> void:
	if absf(toward_player.x) > 1.5:
		facing_x = signf(toward_player.x)
	var available := maxf(0.0, toward_player.length() - SLIME_STOP_DISTANCE)
	var approach := minf(1.0, available / SLIME_SLOWDOWN_DISTANCE)
	var speed := BOSS_SPEED if is_boss else SLIME_SPEED
	var desired_velocity := toward_player.normalized() * speed * approach
	for other in get_tree().get_nodes_in_group("dungeon_slime"):
		if other == self or other.hp == 0:
			continue
		var offset := -to_local(other.global_position)
		var distance := offset.length()
		if distance > 0.01 and distance < 18.0:
			desired_velocity += offset.normalized() * (18.0 - distance) * 0.7
	crawl_velocity = crawl_velocity.move_toward(desired_velocity, SLIME_ACCELERATION * delta)
	var motion := (crawl_velocity * delta).limit_length(available)
	var moved := Motion.move(self, motion, movement_bounds)
	phase = fposmod(phase + moved * TAU / 20.0, TAU)
	var crawl_amount := minf(1.0, moved / (speed * delta))
	squash = move_toward(squash, sin(phase) * crawl_amount, delta * 2.5)


func get_stun_anchor() -> Vector2:
	return Vector2(0.0, -25.0 if is_boss else -13.0)


func _draw() -> void:
	var ground := Vector2(0, 5)
	var size := Vector2(20.0 + squash * 1.3, 12.0 - squash * 0.85)
	var visual_scale := 1.8 if is_boss else 1.0
	var windup := BOSS_SLAM_WINDUP if is_boss else SLIME_BITE_WINDUP
	if is_boss and bite_time >= 0.0 and bite_time < windup + SLIME_BITE_ACTIVE:
		var charge := minf(bite_time / windup, 1.0)
		draw_circle(Vector2.ZERO, BOSS_SLAM_RANGE, Color(0.95, 0.08, 0.14, 0.12 + charge * 0.16))
		draw_arc(Vector2.ZERO, BOSS_SLAM_RANGE, 0, TAU, 40, Color(1, 0.24, 0.28, 0.82), 0.85, true)
	draw_set_transform(ground, 0.0, Vector2(1.0, 0.34) * visual_scale)
	draw_circle(Vector2(0, -1), 10.0 + squash * 0.5, Color("#16132166"))
	draw_circle(Vector2(0, -2), 7.5 + squash * 0.5, Color("#15112166"))
	draw_set_transform(Vector2.ZERO)
	var offset := Vector2.ZERO
	var region := SLIME_IDLE_REGION
	if crawl_velocity.length_squared() > 1.0:
		var frame := int(phase * SLIME_CRAWL_REGIONS.size() / TAU) % SLIME_CRAWL_REGIONS.size()
		region = SLIME_CRAWL_REGIONS[frame]
	if bite_time >= 0.0 and bite_time < windup + SLIME_BITE_ACTIVE:
		if bite_time < windup:
			region = SLIME_WINDUP_REGION
			size += Vector2(1.0, -1.4) * (bite_time / windup)
		else:
			region = SLIME_BITE_REGION
			if not is_boss:
				var snap := (bite_time - windup) / SLIME_BITE_ACTIVE
				offset = bite_direction * (3.0 * (1.0 - snap))
	if is_boss and bite_time >= 0.0:
		var coil := smoothstep(0.0, windup * 0.72, bite_time) * (1.0 - smoothstep(windup * 0.80, windup, bite_time))
		var rebound := smoothstep(windup - 0.10, windup + 0.03, bite_time) * (1.0 - smoothstep(windup + 0.05, windup + 0.30, bite_time))
		size *= Vector2(1.0 + 0.13 * coil - 0.05 * rebound, 1.0 - 0.12 * coil + 0.13 * rebound)
		offset.y = -rebound * 1.5
	var sprite := Rect2(-Vector2(size.x * 0.55, size.y), size)
	var tint := Color("#b5b4bf")
	if hurt_flash > 0.0:
		tint = tint.lerp(Color("#ffe3cc"), hurt_flash / SLIME_HURT_FLASH)
	draw_set_transform(ground + offset, 0.0, Vector2(facing_x, 1.0) * visual_scale)
	draw_texture_rect_region(SLIME, sprite, region, tint)
	draw_set_transform(Vector2.ZERO)


