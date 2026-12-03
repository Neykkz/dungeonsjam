class_name WeaponPickup
extends Node2D

## Универсальная обёртка над любым WeaponData. Оружие больше не подбирается
## автоматически: игрок должен войти в зону и нажать interact (E).
## Если в руках уже было оружие, оно выбрасывается на землю.

signal collected(weapon: WeaponData)

@export var weapon_data: WeaponData

@onready var sprite: Sprite2D = $Sprite2D
@onready var pickup_area: Area2D = $PickupArea
@onready var prompt: Label = $Prompt

var _player_in_range: Node2D
var _can_pickup: bool = true


func _ready() -> void:
	add_to_group("loot")
	pickup_area.body_entered.connect(_on_body_entered)
	pickup_area.body_exited.connect(_on_body_exited)
	prompt.visible = false
	_refresh_visual()


func setup(data: WeaponData) -> void:
	weapon_data = data
	_refresh_visual()


func start_drop(direction: Vector2 = Vector2.ZERO) -> void:
	if not _can_pickup:
		return
	_can_pickup = false
	prompt.visible = false
	if direction == Vector2.ZERO:
		direction = Vector2(randf_range(-1.0, 1.0), randf_range(0.2, 1.0))
	var target := global_position + direction.normalized() * randf_range(8.0, 14.0)

	var move_tween := create_tween()
	move_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	move_tween.tween_property(self, "global_position", target, 0.28)

	var hop_tween := create_tween()
	hop_tween.set_trans(Tween.TRANS_QUAD)
	hop_tween.tween_property(sprite, "position:y", -5.0, 0.12).set_ease(Tween.EASE_OUT)
	hop_tween.tween_property(sprite, "position:y", 0.0, 0.16).set_ease(Tween.EASE_IN)

	await move_tween.finished
	if not is_inside_tree():
		return
	sprite.position = Vector2.ZERO
	_can_pickup = true
	_update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if _can_pickup and is_instance_valid(_player_in_range) and _player_in_range.get("hp") > 0 and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_pick_up()


func _refresh_visual() -> void:
	if sprite == null:
		return
	if weapon_data == null:
		sprite.texture = null
		return
	sprite.texture = weapon_data.texture
	sprite.scale = weapon_data.texture_scale


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = body
		_update_prompt()


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		_update_prompt()


func _update_prompt() -> void:
	if prompt == null:
		return
	prompt.visible = _can_pickup and _player_in_range != null


func _pick_up() -> void:
	if not _can_pickup or _player_in_range == null or weapon_data == null:
		return
	_can_pickup = false
	prompt.visible = false

	var holder := _player_in_range.get_node_or_null("WeaponHolder") as WeaponHolder
	var previous_data: WeaponData = null
	if holder != null:
		previous_data = holder.get_weapon_data(GameState.equipped_weapon_id)

	var new_id := weapon_data.id
	GameState.unlock_weapon(new_id)
	GameState.equip_weapon(new_id)

	if previous_data != null and previous_data.id != new_id:
		_drop_weapon(previous_data)

	collected.emit(weapon_data)
	queue_free()


func _drop_weapon(previous_data: WeaponData) -> void:
	var pickup_scene := load("res://weapons/weapon_pickup.tscn") as PackedScene
	if pickup_scene == null:
		return
	var dropped := SpawnUtils.spawn(self, pickup_scene, global_position) as WeaponPickup
	if dropped == null:
		return
	dropped.setup(previous_data)
	dropped.start_drop(Vector2(randf_range(-1.0, 1.0), randf_range(0.2, 1.0)))
