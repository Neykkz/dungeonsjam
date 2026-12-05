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
const BODY_GROUND_Y := 3.0
const FRAME_FOOT_ROWS := [210.0, 189.0, 190.0, 200.0, 193.0]
const ENTRANCE_TIME := 0.78
const LANDING_TIME := 0.28
const CLAW_RADIUS := 42.0
const ATTACK_DAMAGE := 2
const CLAW_WINDUP := 0.65
const BREATH_WINDUP := 0.95
const STRIKE_TIME := 0.28
const RECOVERY_TIME := 0.85
const DEFEAT_TIME := 0.55
const BREATH_ZONE: Array[Vector2] = [Vector2(23, -5), Vector2(111, -31),
	Vector2(111, 31), Vector2(23, 5)]

@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var shake: ScreenShakeComponent = $ScreenShakeComponent
@onready var fire_light: PointLight2D = $FireLight

var _phase := Phase.APPROACH
var _attack := Attack.CLAWS
var _elapsed := 0.0
var _facing := -1.0
var _hit_flash := 0.0
var _strike_zone := PackedVector2Array()
var _breathing := 0.0
var _gait := 0.0
var _gait_amount := 0.0
var _last_texture: Texture2D = IDLE
var _entrance_age := 0.0


func _ready() -> void:
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_defeated)


func take_damage(amount: float, _impulse := Vector2.ZERO, source: Node = null) -> void:
	hurtbox.receive_hit(amount, source)


func set_ai_paused(value: bool) -> void:
	set_physics_process(not value)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _entrance_age < ENTRANCE_TIME:
		var previous_age := _entrance_age
		_entrance_age = minf(_entrance_age + delta, ENTRANCE_TIME)
		if previous_age < LANDING_TIME and _entrance_age >= LANDING_TIME and _phase != Phase.DEFEATED:
			GameAudio.play_cue(&"hit", -3.0)
			shake.shake(3.2, 0.23)
	_breathing = fposmod(_breathing + delta * 4.2, TAU)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	var previous_position := position
	var hero := get_tree().get_first_node_in_group(&"dungeon_hero") as Hero
	match _phase:
		Phase.APPROACH:
			if is_instance_valid(hero) and hero.hp > 0:
				_approach(hero, delta)
		Phase.WINDUP:
			if _elapsed >= _windup_time():
				_enter_phase(Phase.STRIKE)
				_strike(hero)
		Phase.STRIKE:
			if _elapsed >= STRIKE_TIME:
				_enter_phase(Phase.RECOVERY)
		Phase.RECOVERY:
			if _elapsed >= RECOVERY_TIME:
				_attack = Attack.BREATH if _attack == Attack.CLAWS else Attack.CLAWS
				_enter_phase(Phase.APPROACH)
		Phase.DEFEATED:
			if _elapsed >= DEFEAT_TIME:
				queue_free()
	var travel := previous_position.distance_to(position)
	_gait = fposmod(_gait + travel * 0.45, TAU)
	_gait_amount = move_toward(_gait_amount, 1.0 if travel > 0.01 else 0.0, delta * 8.0)
	_update_fire_light()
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
	if _attack == Attack.CLAWS:
		shake.shake(3.4, 0.20)
	else:
		shake.shake(2.6, 0.26)
	_hit_decor()
	if not is_instance_valid(hero):
		return
	var target := to_local(hero.global_position)
	var hit := target.length_squared() <= CLAW_RADIUS * CLAW_RADIUS if _attack == Attack.CLAWS \
		else Geometry2D.is_point_in_polygon(target, _strike_zone)
	if hit:
		hero.take_damage(ATTACK_DAMAGE)


func _hit_decor() -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	query.transform = global_transform
	query.collision_mask = BreakableFurniture.DAMAGE_LAYER
	query.collide_with_areas = true
	query.collide_with_bodies = false
	if _attack == Attack.CLAWS:
		var claws := CircleShape2D.new()
		claws.radius = CLAW_RADIUS
		query.shape = claws
	else:
		var breath := ConvexPolygonShape2D.new()
		breath.points = _strike_zone
		query.shape = breath
	for result in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var hurtbox_hit := result.get("collider") as HurtboxComponent
		if hurtbox_hit != null:
			hurtbox_hit.receive_hit(ATTACK_DAMAGE, self)


func _enter_phase(next: Phase) -> void:
	_last_texture = _pose_texture()
	_phase = next
	_elapsed = 0.0


func _windup_time() -> float:
	return CLAW_WINDUP if _attack == Attack.CLAWS else BREATH_WINDUP


func _pose_texture() -> Texture2D:
	match _phase:
		Phase.WINDUP:
			return WINDUPS[_attack]
		Phase.STRIKE:
			return STRIKES[_attack]
	return IDLE


func _on_damaged(_amount: float, _remaining: float) -> void:
	_hit_flash = 0.12


func _on_defeated() -> void:
	hurtbox.set_active(false)
	_enter_phase(Phase.DEFEATED)


func _draw() -> void:
	_draw_landing_effect()
	if _phase == Phase.WINDUP or _phase == Phase.STRIKE:
		var strike := _phase == Phase.STRIKE
		var fill := Color("#fc921e") if _attack == Attack.BREATH else Color("#fb5447")
		var charge := clampf(_elapsed / _windup_time(), 0.0, 1.0)
		fill.a = (1.0 - clampf(_elapsed / STRIKE_TIME, 0.0, 1.0)) * 0.68 if strike else 0.16 + charge * 0.24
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

	_draw_body()
	if _attack == Attack.BREATH and _phase == Phase.WINDUP:
		_draw_breath_charge()
	elif _phase == Phase.STRIKE:
		_draw_strike_effect()
	elif _attack == Attack.BREATH and _phase == Phase.RECOVERY:
		_draw_breath_smoke()


func _draw_body() -> void:
	var breath := sin(_breathing)
	var step := sin(_gait) * _gait_amount
	var offset := Vector2(0.0, (breath * 0.75 - absf(step) * 2.0))
	var stretch := Vector2(1.0 - breath * 0.012, 1.0 + breath * 0.021)
	var tilt := step * 0.024
	var arrival := 1.0 - smoothstep(0.0, LANDING_TIME, _entrance_age)
	var landing_squash := smoothstep(0.17, LANDING_TIME, _entrance_age) * (1.0 - smoothstep(LANDING_TIME, 0.52, _entrance_age))
	offset.y -= 23.0 * arrival
	stretch *= Vector2(1.0 + landing_squash * 0.10, 1.0 - landing_squash * 0.12)
	match _phase:
		Phase.WINDUP:
			var pullback := smoothstep(0.0, _windup_time(), _elapsed)
			offset += Vector2(-_facing * 6.0, 4.0) * pullback
			var tremor := sin(_elapsed * 56.0) * pullback
			offset.x += tremor * (1.8 if _attack == Attack.BREATH else 0.7)
			stretch *= Vector2(1.0 + pullback * 0.065, 1.0 - pullback * 0.09)
			tilt -= _facing * pullback * 0.085
		Phase.STRIKE:
			var lunge := 1.0 - smoothstep(0.0, STRIKE_TIME, _elapsed)
			offset += Vector2(_facing * 10.0, -4.0) * lunge
			tilt += _facing * lunge * 0.10
		Phase.RECOVERY:
			offset.y += 2.5 * (1.0 - smoothstep(0.0, RECOVERY_TIME, _elapsed))
		Phase.DEFEATED:
			var fall := smoothstep(0.0, DEFEAT_TIME, _elapsed)
			offset.y += fall * 11.0
			tilt += _facing * fall * 0.16

	var tint := Color.WHITE.lerp(Color("#ff826e"), _hit_flash / 0.12)
	tint = tint.lerp(Color("#d69477"), arrival * 0.65)
	if _phase == Phase.DEFEATED:
		tint.a = 1.0 - clampf(_elapsed / DEFEAT_TIME, 0.0, 1.0)
	draw_set_transform(Vector2(0, 7), 0.0, Vector2(1, 0.32))
	draw_circle(Vector2.ZERO, 39.0, Color(0.12, 0.07, 0.14, tint.a * 0.37))
	draw_set_transform(offset, tilt, stretch * Vector2(-_facing, 1.0))
	var texture := _pose_texture()
	if texture != _last_texture and _elapsed < 0.09:
		var blend := smoothstep(0.0, 0.09, _elapsed)
		var previous_tint := tint
		previous_tint.a *= 1.0 - blend
		draw_texture_rect(_last_texture, _grounded_frame(_last_texture), false, previous_tint)
		tint.a *= blend
	draw_texture_rect(texture, _grounded_frame(texture), false, tint)
	draw_set_transform(Vector2.ZERO)


func _grounded_frame(texture: Texture2D) -> Rect2:
	var index := WINDUPS.find(texture)
	if index >= 0:
		index += 1
	else:
		index = STRIKES.find(texture)
		index = index + 3 if index >= 0 else 0
	var rect := SPRITE_RECT
	rect.position.y = BODY_GROUND_Y - FRAME_FOOT_ROWS[index] * rect.size.y / texture.get_height()
	return rect


func _flame_mouth() -> Vector2:
	return Vector2(_facing * (32.0 if _phase == Phase.STRIKE else 26.0), -23.0)


func _update_fire_light() -> void:
	fire_light.position = Vector2(0, -7)
	fire_light.energy = 0.12 + sin(_breathing) * 0.035
	if _phase == Phase.DEFEATED:
		fire_light.energy *= 1.0 - smoothstep(0.0, DEFEAT_TIME, _elapsed)
	elif _attack == Attack.BREATH and _phase == Phase.WINDUP:
		fire_light.position = _flame_mouth()
		fire_light.energy += smoothstep(0.12, BREATH_WINDUP, _elapsed) * 0.9
	elif _attack == Attack.BREATH and _phase == Phase.STRIKE:
		var reach := _strike_zone[1].lerp(_strike_zone[2], 0.5)
		fire_light.position = _flame_mouth().lerp(reach, 0.36)
		fire_light.energy += (1.0 - smoothstep(0.0, STRIKE_TIME, _elapsed)) * 1.65


func _draw_landing_effect() -> void:
	if _entrance_age < LANDING_TIME or _entrance_age >= ENTRANCE_TIME:
		return
	var age := inverse_lerp(LANDING_TIME, ENTRANCE_TIME, _entrance_age)
	draw_set_transform(Vector2(0, 7), 0.0, Vector2(1.0, 0.33))
	draw_arc(Vector2.ZERO, lerpf(20.0, 67.0, age), 0.0, TAU, 48, Color(1, 0.56, 0.29, (1.0 - age) * 0.65), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	for index in 20:
		var angle := TAU * index / 20.0
		var direction := Vector2.from_angle(angle) * Vector2(1.0, 0.37)
		var point := direction * lerpf(19.0, 62.0 + index % 3 * 8.0, age)
		point.y += 7.0 - sin(age * PI) * (10.0 + index % 4 * 3.0)
		draw_circle(point, 1.0 + float(index % 3) * 0.7, Color(1, 0.55, 0.24, (1.0 - age) * 0.75))


func _draw_breath_charge() -> void:
	var amount := smoothstep(0.12, BREATH_WINDUP, _elapsed)
	if amount <= 0.0:
		return
	var mouth := _flame_mouth()
	var pulse := 0.9 + 0.1 * sin(_elapsed * 38.0)
	draw_circle(mouth, (6.0 + 7.0 * amount) * pulse, Color(1, 0.36, 0.12, amount * 0.18), true, -1.0, true)
	draw_circle(mouth, (2.0 + 3.2 * amount) * pulse, Color(1, 0.79, 0.39, amount * 0.85), true, -1.0, true)
	for index in 10:
		var angle := _elapsed * 8.0 + index * TAU / 10.0
		var distance := 9.0 + fposmod(index * 0.37 - _elapsed * 1.4, 1.0) * 16.0
		var position_in_flame := mouth + Vector2.from_angle(angle) * distance
		draw_line(position_in_flame, position_in_flame.lerp(mouth, 0.24), Color(1, 0.57, 0.25, amount * 0.67), 1.1, true)


func _draw_breath_smoke() -> void:
	var age := clampf(_elapsed / 0.58, 0.0, 1.0)
	var mouth := _flame_mouth()
	for index in 9:
		var spread := float(index) / 8.0
		var drift := Vector2(_facing * (10.0 + spread * 32.0 + age * 19.0), -spread * 12.0 - age * 16.0)
		draw_circle(mouth + drift, 3.0 + age * 6.0, Color(0.40, 0.24, 0.29, (1.0 - age) * 0.35), true, -1.0, true)


func _draw_strike_effect() -> void:
	var progress := clampf(_elapsed / STRIKE_TIME, 0.0, 1.0)
	if _attack == Attack.CLAWS:
		var heading := 0.0 if _facing > 0.0 else PI
		for index in 3:
			var radius := lerpf(18.0, CLAW_RADIUS - 2.0, progress) - index * 5.0
			var angle := heading + (_facing * (progress - 0.5) * 0.8)
			var alpha := (1.0 - progress) * (0.86 - index * 0.14)
			draw_arc(Vector2.ZERO, radius, angle - 0.95, angle + 0.95, 24, Color(1.0, 0.34, 0.17, alpha * 0.45), 6.0, true)
			draw_arc(Vector2.ZERO, radius, angle - 0.95, angle + 0.95, 24, Color(1.0, 0.9, 0.67, alpha), 2.0 - index * 0.4, true)
		for index in 12:
			var angle := heading + ((float(index) / 11.0) - 0.5) * 1.9
			var tip := Vector2.from_angle(angle) * lerpf(16.0, 38.0, progress)
			draw_line(tip * 0.85, tip, Color(1, 0.62, 0.32, (1.0 - progress) * 0.7), 1.2, true)
		return
	var mouth := _flame_mouth()
	var end_top := _strike_zone[1]
	var end_bottom := _strike_zone[2]
	var glow := 1.0 - smoothstep(0.12, 1.0, progress)
	var reach := smoothstep(0.0, 0.28, progress)
	for index in 7:
		var across := lerpf(0.04, 0.96, float(index) / 6.0)
		var end := end_top.lerp(end_bottom, across)
		var tip := mouth.lerp(end, 0.42 + reach * 0.58)
		var mid := mouth.lerp(tip, 0.53) + Vector2(0, sin(progress * 16.0 + index) * 4.5)
		var flame := PackedVector2Array([mouth, mid, tip])
		var heat := 1.0 - absf(across * 2.0 - 1.0)
		draw_polyline(flame, Color(1, 0.29, 0.10, glow * 0.34), 7.0 + heat * 5.0, true)
		draw_polyline(flame, Color(1, 0.78, 0.34, glow * (0.32 + heat * 0.45)), 1.6 + heat * 3.0, true)
	# Embers over the floor follow the attack's damage wedge.
	for index in 29:
		var along := fposmod(progress * 1.65 + index * 0.137, 1.0) * reach
		var across := fposmod(index * 0.618, 1.0)
		var top := _strike_zone[0].lerp(_strike_zone[1], along)
		var bottom := _strike_zone[3].lerp(_strike_zone[2], along)
		var color := Color("#ffd080").lerp(Color("#f45c33"), along)
		color.a = (1.0 - progress) * (0.9 - along * 0.4)
		draw_circle(top.lerp(bottom, across), 1.2 + along * 2.1, color, true, -1.0, true)
