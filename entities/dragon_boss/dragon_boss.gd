extends Node2D

enum Phase { APPROACH, WINDUP, STRIKE, RECOVERY, DEFEATED }
enum Attack { CLAWS, BREATH }

const DungeonRoom := preload("res://locations/dungeon_room.gd")
const Hero := preload("res://entities/hero/hero.gd")
const IDLE := preload("res://assets/enemies/dragon_boss/Dragon2.png")
const WINDUPS: Array[Texture2D] = [
	preload("res://assets/enemies/dragon_boss/Dragon2Ready.png"),
	preload("res://assets/enemies/dragon_boss/Dragon2Ready2.png"),
]
const STRIKES: Array[Texture2D] = [
	preload("res://assets/enemies/dragon_boss/Dragon2attack1.png"),
	preload("res://assets/enemies/dragon_boss/Dragon2attack2.png"),
]
const SPRITE_RECT := Rect2(-50.8, -81, 101.6, 96)
const HEALTH_BAR := Rect2(-27, -61, 54, 4)
const CLAW_RADIUS := 42.0
const BREATH_ZONE: Array[Vector2] = [Vector2(23, -5), Vector2(111, -31),
	Vector2(111, 31), Vector2(23, 5)]

@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var shake: ScreenShakeComponent = $ScreenShakeComponent

var _phase := Phase.APPROACH
var _attack := Attack.CLAWS
var _elapsed := 0.0
var _facing := -1.0
var _hit_flash := 0.0
var _strike_zone := PackedVector2Array()


func _ready() -> void:
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_defeated)


func take_damage(amount: float, _impulse := Vector2.ZERO, source: Node = null) -> void:
	hurtbox.receive_hit(amount, source)


func set_ai_paused(value: bool) -> void:
	set_physics_process(not value)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_hit_flash = maxf(0.0, _hit_flash - delta)
	var hero := get_tree().get_first_node_in_group(&"dungeon_hero") as Hero
	match _phase:
		Phase.APPROACH:
			if is_instance_valid(hero) and hero.hp > 0:
				_approach(hero, delta)
		Phase.WINDUP:
			var windup := 0.65 if _attack == Attack.CLAWS else 0.95
			if _elapsed >= windup:
				_enter_phase(Phase.STRIKE)
				_strike(hero)
		Phase.STRIKE:
			if _elapsed >= 0.28:
				_enter_phase(Phase.RECOVERY)
		Phase.RECOVERY:
			if _elapsed >= 0.85:
				_attack = Attack.BREATH if _attack == Attack.CLAWS else Attack.CLAWS
				_enter_phase(Phase.APPROACH)
		Phase.DEFEATED:
			if _elapsed >= 0.55:
				queue_free()
	queue_redraw()


func _approach(hero: Hero, delta: float) -> void:
	var parent := get_parent() as Node2D
	var hero_position := parent.to_local(hero.global_position)
	var offset := hero_position - position
	if absf(offset.x) > 4.0:
		_facing = signf(offset.x)
	var floor_bounds := DungeonRoom.FLOOR.grow(-10.0)
	if _attack == Attack.CLAWS:
		if offset.length_squared() <= CLAW_RADIUS * CLAW_RADIUS:
			_enter_phase(Phase.WINDUP)
		else:
			var target := hero_position.clamp(floor_bounds.position, floor_bounds.end)
			position = position.move_toward(target, 42.0 * delta)
		return

	if absf(offset.x) >= 24.0 and absf(offset.x) <= 100.0 and absf(offset.y) <= 13.0:
		_strike_zone = _make_breath_zone()
		_enter_phase(Phase.WINDUP)
		return

	var desired_x := hero_position.x - _facing * 76.0
	# Back away toward the room interior if the wall leaves no space for a windup.
	if absf(offset.x) < 24.0 and (desired_x < floor_bounds.position.x or desired_x > floor_bounds.end.x):
		desired_x = hero_position.x + _facing * 39.0
	var target := Vector2(desired_x, hero_position.y)
	target = target.clamp(floor_bounds.position, floor_bounds.end)
	position = position.move_toward(target, 42.0 * delta)


func _make_breath_zone() -> PackedVector2Array:
	var zone := PackedVector2Array()
	var floor_bounds := DungeonRoom.FLOOR
	for point in BREATH_ZONE:
		point.x *= _facing
		zone.append((position + point).clamp(floor_bounds.position, floor_bounds.end) - position)
	return zone


func _strike(hero: Hero) -> void:
	GameAudio.play_cue(&"swing")
	shake.shake(2.0, 0.16)
	if not is_instance_valid(hero):
		return
	var target := to_local(hero.global_position)
	var hit := target.length_squared() <= CLAW_RADIUS * CLAW_RADIUS if _attack == Attack.CLAWS \
		else Geometry2D.is_point_in_polygon(target, _strike_zone)
	if hit:
		hero.take_damage(2)


func _enter_phase(next: Phase) -> void:
	_phase = next
	_elapsed = 0.0


func _on_damaged(_amount: float, _remaining: float) -> void:
	_hit_flash = 0.12


func _on_defeated() -> void:
	hurtbox.set_active(false)
	_enter_phase(Phase.DEFEATED)


func _draw() -> void:
	if _phase == Phase.WINDUP or _phase == Phase.STRIKE:
		var strike := _phase == Phase.STRIKE
		var fill := Color("#fc921e") if _attack == Attack.BREATH else Color("#fb5447")
		fill.a = (1.0 - _elapsed / 0.28) * 0.85 if strike else 0.32
		var outline_color := Color("#ffc673")
		if _attack == Attack.CLAWS:
			draw_circle(Vector2.ZERO, CLAW_RADIUS, fill, true, -1.0, true)
			if not strike:
				draw_arc(Vector2.ZERO, CLAW_RADIUS, 0.0, TAU, 64, outline_color, 1.2, true)
		else:
			draw_colored_polygon(_strike_zone, fill)
			if not strike:
				var outline := _strike_zone.duplicate()
				outline.append(outline[0])
				draw_polyline(outline, outline_color, 1.2, true)

	var texture := IDLE
	if _phase == Phase.WINDUP:
		texture = WINDUPS[_attack]
	elif _phase == Phase.STRIKE:
		texture = STRIKES[_attack]
	var tint := Color.WHITE.lerp(Color("#ff826e"), _hit_flash / 0.12)
	if _phase == Phase.DEFEATED:
		tint.a = 1.0 - clampf(_elapsed / 0.55, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(-_facing, 1.0))
	draw_texture_rect(texture, SPRITE_RECT, false, tint)
	draw_set_transform(Vector2.ZERO)
	if _phase != Phase.DEFEATED:
		draw_rect(HEALTH_BAR.grow(1.0), Color("#18111a"))
		draw_rect(HEALTH_BAR, Color("#542434"))
		var fill_bar := HEALTH_BAR
		fill_bar.size.x *= health.get_health_ratio()
		draw_rect(fill_bar, Color("#f55458"))
