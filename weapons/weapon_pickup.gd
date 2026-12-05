class_name WeaponPickup
extends Node2D

const GOLD := Color("#ffd36c")
const Hero := preload("res://entities/hero/hero.gd")
const DungeonRoom := preload("res://locations/dungeon_room.gd")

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
var _drop_container: Node


static func spawn_drop(
	context: Node, scene: PackedScene, data: WeaponData, origin: Vector2, direction: Vector2, container: Node = null
) -> WeaponPickup:
	if container == null:
		container = _find_room(context)
	var drop_container := container
	var pickup: WeaponPickup
	if container == null and data.get_rarity() == WeaponData.Rarity.LEGENDARY:
		container = context.get_tree().current_scene
		if container == null:
			return null
	elif container == null:
		container = SpawnUtils.get_container(context)
	if container != null:
		pickup = scene.instantiate() as WeaponPickup
		container.add_child(pickup)
		pickup.global_position = origin
		pickup._drop_container = drop_container
		pickup.setup(data)
		pickup.start_drop(direction)
	return pickup


static func _find_room(context: Node) -> Node2D:
	var node := context
	while node != null:
		if node is DungeonRoom:
			return node
		node = node.get_parent()
	return null


func _ready() -> void:
	add_to_group("loot")
	add_to_group("weapon_pickup")
	pickup_area.body_entered.connect(_on_body_entered)
	pickup_area.body_exited.connect(_on_body_exited)
	prompt.visible = false
	_refresh_visual()


func setup(data: WeaponData) -> void:
	weapon_data = data
	_refresh_visual()


func can_inspect() -> bool:
	return _can_pickup and weapon_data != null


func start_drop(direction: Vector2 = Vector2.ZERO) -> void:
	if not _can_pickup:
		return
	_can_pickup = false
	prompt.visible = false
	if direction == Vector2.ZERO:
		direction = Vector2(randf_range(-1.0, 1.0), randf_range(0.2, 1.0))
	var travel := randf_range(15.0, 20.0) * global_scale.x
	var target := global_position + direction.normalized() * travel
	var hero := get_tree().get_first_node_in_group("dungeon_hero") as Hero
	if hero != null and hero.movement_bounds.has_area():
		var room := hero.get_parent() as Node2D
		if room != null:
			var bounds := hero.movement_bounds.grow(-2.0)
			target = room.to_global(room.to_local(target).clamp(bounds.position, bounds.end))
			# Rebound inward when the nearby wall would immediately stop the drop.
			if target.distance_to(global_position) < travel * 0.65:
				var alternative := global_position + Vector2(-direction.x, -direction.y).normalized() * travel
				alternative = room.to_global(room.to_local(alternative).clamp(bounds.position, bounds.end))
				if alternative.distance_squared_to(global_position) > target.distance_squared_to(global_position):
					target = alternative

	var move_tween := create_tween()
	move_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var drop_parent := get_parent() as Node2D
	var local_target := drop_parent.to_local(target) if drop_parent != null else target
	move_tween.tween_property(self, "position", local_target, 0.28)

	var hop_tween := create_tween()
	hop_tween.set_trans(Tween.TRANS_QUAD)
	hop_tween.tween_property(sprite, "position:y", -5.0, 0.12).set_ease(Tween.EASE_OUT)
	hop_tween.tween_property(sprite, "position:y", 0.0, 0.16).set_ease(Tween.EASE_IN)

	await move_tween.finished
	if not is_inside_tree():
		return
	sprite.position = Vector2.ZERO
	_can_pickup = true
	GameAudio.play_cue(&"loot_land")
	_update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and _can_pickup and is_instance_valid(_player_in_range) \
		and _player_in_range.get("hp") > 0 and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_pick_up()


func _refresh_visual() -> void:
	if sprite == null:
		return
	var legendary := weapon_data != null and weapon_data.get_rarity() == WeaponData.Rarity.LEGENDARY
	prompt.text = "E — %s" % weapon_data.display_name if weapon_data != null else ""
	sprite.self_modulate = GOLD.lightened(0.35) if legendary else Color.WHITE
	queue_redraw()
	if weapon_data == null:
		sprite.texture = null
		return
	sprite.texture = weapon_data.texture
	sprite.scale = weapon_data.texture_scale


func _draw() -> void:
	if weapon_data != null and weapon_data.get_rarity() == WeaponData.Rarity.LEGENDARY:
		draw_rect(Rect2(-11, -6, 2, 2), GOLD)
		draw_rect(Rect2(9, -10, 2, 2), GOLD)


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

	GameAudio.play_cue(&"pickup")
	collected.emit(weapon_data)
	queue_free()


func _drop_weapon(previous_data: WeaponData) -> void:
	var pickup_scene := load("res://weapons/weapon_pickup.tscn") as PackedScene
	if pickup_scene == null:
		return
	spawn_drop(self, pickup_scene, previous_data, global_position, Vector2.DOWN, _drop_container)
