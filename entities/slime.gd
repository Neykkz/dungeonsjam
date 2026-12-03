@tool
extends CharacterBody2D

signal defeated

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

var hp := SLIME_HP
var crawl_velocity := Vector2.ZERO
var facing_x := 1.0
var phase := 0.0
var squash := 0.0
var hurt_flash := 0.0
var bite_time := -1.0
var bite_direction := Vector2.RIGHT


func take_damage(amount: int) -> void:
	if hp == 0 or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	hurt_flash = SLIME_HURT_FLASH
	queue_redraw()
	if hp == 0:
		defeated.emit()
		queue_free()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or hp == 0:
		return
	var hero = get_tree().get_first_node_in_group("dungeon_hero")
	if hero == null or hero.hp == 0:
		return
	hurt_flash = maxf(0.0, hurt_flash - delta)
	var toward_player := to_local(hero.global_position)
	if bite_time >= 0.0:
		var previous_time := bite_time
		bite_time += delta
		if previous_time < SLIME_BITE_WINDUP and bite_time >= SLIME_BITE_WINDUP:
			var distance := toward_player.length()
			if distance <= SLIME_BITE_HIT_RANGE and toward_player.dot(bite_direction) >= 0.6 * distance and bite_path_is_clear(hero.global_position):
				hero.take_damage(1)
		if bite_time >= SLIME_BITE_DURATION:
			bite_time = -1.0
	elif toward_player.length() <= SLIME_BITE_START_RANGE and bite_path_is_clear(hero.global_position):
		bite_direction = toward_player.normalized()
		if absf(toward_player.x) > 1.5:
			facing_x = signf(toward_player.x)
		crawl_velocity = Vector2.ZERO
		squash = 0.0
		bite_time = 0.0
	else:
		crawl(toward_player, delta)
	queue_redraw()


func bite_path_is_clear(target: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(global_position, target, collision_mask)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func crawl(toward_player: Vector2, delta: float) -> void:
	if absf(toward_player.x) > 1.5:
		facing_x = signf(toward_player.x)
	var available := maxf(0.0, toward_player.length() - SLIME_STOP_DISTANCE)
	var approach := minf(1.0, available / SLIME_SLOWDOWN_DISTANCE)
	var desired_velocity := toward_player.normalized() * SLIME_SPEED * approach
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
	var crawl_amount := minf(1.0, moved / (SLIME_SPEED * delta))
	squash = move_toward(squash, sin(phase) * crawl_amount, delta * 2.5)


func _draw() -> void:
	var ground := Vector2(0, 5)
	var size := Vector2(20.0 + squash * 1.3, 12.0 - squash * 0.85)
	draw_set_transform(ground, 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2(0, -1), 10.0 + squash * 0.5, Color("#16132166"))
	draw_circle(Vector2(0, -2), 7.5 + squash * 0.5, Color("#15112166"))
	draw_set_transform(Vector2.ZERO)
	var offset := Vector2.ZERO
	var region := SLIME_IDLE_REGION
	if crawl_velocity.length_squared() > 1.0:
		var frame := int(phase * SLIME_CRAWL_REGIONS.size() / TAU) % SLIME_CRAWL_REGIONS.size()
		region = SLIME_CRAWL_REGIONS[frame]
	if bite_time >= 0.0 and bite_time < SLIME_BITE_WINDUP + SLIME_BITE_ACTIVE:
		if bite_time < SLIME_BITE_WINDUP:
			region = SLIME_WINDUP_REGION
			var windup := bite_time / SLIME_BITE_WINDUP
			size += Vector2(1.0, -1.4) * windup
		else:
			region = SLIME_BITE_REGION
			var snap := (bite_time - SLIME_BITE_WINDUP) / SLIME_BITE_ACTIVE
			offset = bite_direction * (3.0 * (1.0 - snap))
	var sprite := Rect2(-Vector2(size.x * 0.55, size.y), size)
	var tint := Color("#b5b4bf")
	if hurt_flash > 0.0:
		tint = tint.lerp(Color("#ffe3cc"), hurt_flash / SLIME_HURT_FLASH)
	draw_set_transform(ground + offset, 0.0, Vector2(facing_x, 1.0))
	draw_texture_rect_region(SLIME, sprite, region, tint)
	draw_set_transform(Vector2.ZERO)


