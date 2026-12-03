class_name TreasureChest
extends Area2D

# Списки сцен лута для каждого уровня редкости (заполняются в инспекторе)
@export_group("Loot Tables")
@export var common_loot: Array[PackedScene] = []     # Бросок 1–7
@export var rare_loot: Array[PackedScene] = []       # Бросок 8–14
@export var epic_loot: Array[PackedScene] = []       # Бросок 15–19
@export var legendary_loot: Array[PackedScene] = []  # Бросок 20 (критический успех)

@export_group("Weapon Loot")
## Пул оружия, из которого при открытии выпадает один случайный предмет.
@export var weapon_loot: Array[PackedScene] = []
@export_range(0.0, 1.0, 0.01) var weapon_drop_chance: float = 1.0
## Небольшая задержка, чтобы оружие подбиралось последним.
@export var weapon_drop_delay: float = 0.35

@onready var chest_sprite: AnimatedSprite2D = $ChestSprite
@onready var dice_visual: Node2D = $DiceVisual
@onready var dice_sprite: Node2D = $DiceVisual/DiceSprite
@onready var roll_label: Label = $DiceVisual/RollLabel
@onready var spawn_point: Marker2D = $LootSpawnPoint

var player_in_range: bool = false
var is_opened: bool = false
var _roll_generation: int = 0

func _ready() -> void:
	dice_visual.visible = false
	chest_sprite.play("closed")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _unhandled_input(event: InputEvent) -> void:
	if player_in_range and not is_opened and event.is_action_pressed("interact"):
		open_chest()

func open_chest() -> void:
	if is_opened:
		return
	is_opened = true
	_roll_generation += 1
	var generation := _roll_generation
	chest_sprite.play("open")

	# Запускаем бросок кубика и ждём его завершения
	var roll_result: int = await _roll_d20()

	# Сундук мог сброситься при переходе в другую комнату.
	if generation != _roll_generation or not is_opened:
		return

	# Определяем качество и спавним предмет
	_spawn_loot_by_roll(roll_result)

	# Одно случайное оружие из пула — чуть позже обычного лута.
	if not weapon_loot.is_empty() and randf() < weapon_drop_chance:
		if weapon_drop_delay > 0.0:
			await get_tree().create_timer(weapon_drop_delay).timeout
			if generation != _roll_generation or not is_opened:
				return
		_spawn_loot_scene(weapon_loot.pick_random(), Vector2(randf_range(-4.0, 4.0), 0.0))

func reset_chest() -> void:
	_roll_generation += 1
	is_opened = false
	player_in_range = false
	chest_sprite.play("closed")
	dice_visual.visible = false
	dice_visual.scale = Vector2.ONE
	dice_visual.position = Vector2(0, -6)
	dice_visual.modulate = Color.WHITE
	dice_sprite.position = Vector2.ZERO
	dice_sprite.scale = Vector2.ONE
	dice_sprite.rotation = 0.0
	roll_label.modulate = Color.WHITE

func _roll_d20() -> int:
	dice_visual.visible = true
	dice_visual.modulate = Color.WHITE
	dice_visual.scale = Vector2.ZERO
	dice_visual.position = Vector2(0, -8)
	dice_sprite.position = Vector2.ZERO
	dice_sprite.scale = Vector2.ONE
	dice_sprite.rotation = 0.0
	roll_label.modulate = Color.WHITE

	# 1. Появление с отскоком и squash & stretch.
	var pop_tween := create_tween()
	pop_tween.tween_property(dice_visual, "scale", Vector2(1.12, 1.12), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_tween.tween_property(dice_visual, "scale", Vector2(0.94, 1.06), 0.06)
	pop_tween.tween_property(dice_visual, "scale", Vector2.ONE, 0.08)
	var arc_tween := create_tween()
	arc_tween.tween_property(dice_visual, "position:y", -28.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	arc_tween.tween_property(dice_visual, "position:y", -22.0, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await pop_tween.finished

	# 2. Покачивание по дуге вместо линейного вращения: пиксели не мылятся.
	var sway_tween := create_tween().set_loops(4)
	sway_tween.tween_property(dice_sprite, "rotation", 0.16, 0.09).set_trans(Tween.TRANS_SINE)
	sway_tween.tween_property(dice_sprite, "rotation", -0.14, 0.11).set_trans(Tween.TRANS_SINE)
	sway_tween.tween_property(dice_sprite, "rotation", 0.0, 0.08).set_trans(Tween.TRANS_SINE)

	# 3. Перебор чисел с замедлением и тряской на каждом тике.
	var ticks := 16
	var roll := 1
	for i in range(ticks):
		roll = randi_range(1, 20)
		roll_label.text = str(roll)
		_tick_shake()
		var delay := lerpf(0.045, 0.19, pow(float(i) / float(ticks), 1.6))
		await get_tree().create_timer(delay).timeout

	sway_tween.kill()
	dice_sprite.rotation = 0.0
	dice_sprite.position = Vector2.ZERO
	dice_sprite.scale = Vector2.ONE
	dice_visual.position = Vector2(0, -22)

	# 4. Финальное число и акцентированный импульс 1.4x -> 1.0x.
	var final_roll := randi_range(1, 20)
	roll_label.text = str(final_roll)
	roll_label.modulate = _get_rarity_color(final_roll)

	var punch_tween := create_tween()
	punch_tween.tween_property(dice_visual, "scale", Vector2(1.4, 1.4), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	punch_tween.tween_property(dice_visual, "scale", Vector2(1.16, 0.9), 0.07)
	punch_tween.tween_property(dice_visual, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_SINE)
	await punch_tween.finished

	# 5. Провал на 1: красная тряска.
	if final_roll == 1:
		var shake := create_tween()
		for offset in [2.0, -2.0, 2.0, -1.0, 0.0]:
			shake.tween_property(dice_visual, "position:x", offset, 0.05)
		await shake.finished
		dice_visual.position.x = 0.0

	# 6. Пауза для читаемости результата.
	await get_tree().create_timer(0.7).timeout

	# 7. Плавное исчезновение перед вылетом награды.
	var hide_tween := create_tween().set_parallel(true)
	hide_tween.tween_property(dice_visual, "scale", Vector2(0.2, 0.2), 0.22).set_trans(Tween.TRANS_SINE)
	hide_tween.tween_property(dice_visual, "modulate:a", 0.0, 0.22)
	await hide_tween.finished
	dice_visual.visible = false
	dice_visual.modulate = Color.WHITE
	dice_visual.scale = Vector2.ONE
	dice_visual.position = Vector2(0, -6)

	return final_roll

func _tick_shake() -> void:
	dice_sprite.position = Vector2(randi_range(-1, 1), randi_range(-1, 0))
	dice_sprite.scale = Vector2(1.1, 0.9)
	var shake_tween := create_tween().set_parallel(true)
	shake_tween.tween_property(dice_sprite, "position", Vector2.ZERO, 0.06)
	shake_tween.tween_property(dice_sprite, "scale", Vector2.ONE, 0.06)

func _get_rarity_color(roll: int) -> Color:
	if roll == 20:
		return Color("#ffaa00") # Легендарный (золотой)
	elif roll >= 15:
		return Color("#b347ff") # Эпический (фиолетовый)
	elif roll >= 8:
		return Color("#3399ff") # Редкий (синий)
	elif roll == 1:
		return Color("#ff3333") # Критический провал (красный)
	return Color.WHITE          # Обычный (белый)

func _spawn_loot_by_roll(roll: int) -> void:
	var selected_pool: Array[PackedScene] = common_loot

	if roll == 20 and not legendary_loot.is_empty():
		selected_pool = legendary_loot
	elif roll >= 15 and not epic_loot.is_empty():
		selected_pool = epic_loot
	elif roll >= 8 and not rare_loot.is_empty():
		selected_pool = rare_loot

	if selected_pool.is_empty():
		return

	_spawn_loot_scene(selected_pool.pick_random())


func _spawn_loot_scene(item_scene: PackedScene, offset: Vector2 = Vector2.ZERO) -> void:
	if item_scene == null:
		return
	var item_instance := item_scene.instantiate()
	var container := get_tree().current_scene
	if container == null:
		container = get_parent()
	container.add_child(item_instance)
	item_instance.global_position = spawn_point.global_position + offset

	# Вылет из сундука, затем автопритягивание к игроку.
	var drop_direction := Vector2(randf_range(-1.0, 1.0), randf_range(0.2, 1.0)).normalized()
	if item_instance.has_method("start_drop"):
		item_instance.start_drop(drop_direction)
	else:
		var drop_tween := create_tween()
		drop_tween.tween_property(item_instance, "global_position", spawn_point.global_position + offset + drop_direction * 20.0, 0.28)
		drop_tween.tween_callback(item_instance.queue_free)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
