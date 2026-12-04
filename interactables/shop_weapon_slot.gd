class_name ShopWeaponSlot
extends Area2D

const PICKUP_SCENE := preload("res://weapons/weapon_pickup.tscn")

@export var weapon_data: WeaponData
@export_range(0, 999) var price: int = 5

@onready var icon: Sprite2D = $Weapon
@onready var table: Sprite2D = $Table
@onready var tag: Label = $Price
@onready var prompt: Label = $Prompt
@onready var receipt: Label = $Receipt
@onready var rarity: Label = $Rarity

var sold := false
var _player: Node2D
var _tag_position: Vector2
var _feedback: Tween


func _ready() -> void:
	_tag_position = tag.position
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh()


func setup(data: WeaponData, cost: int) -> void:
	weapon_data = data
	price = maxi(cost, 0)
	if is_node_ready():
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if sold or weapon_data == null or not is_instance_valid(_player):
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_buy()


func _buy() -> void:
	if sold or weapon_data == null or not is_instance_valid(_player):
		return
	var holder := _player.get_node_or_null("WeaponHolder") as WeaponHolder
	if _player.get("hp") <= 0 or holder == null or holder.get_weapon_data(weapon_data.id) == null:
		return
	if GameState.equipped_weapon_id == weapon_data.id:
		prompt.text = "Уже в руках"
		return

	sold = true
	if not GameState.try_spend_coins(price):
		sold = false
		_show_insufficient_funds()
		return

	var previous := holder.get_weapon_data(GameState.equipped_weapon_id)
	GameState.unlock_weapon(weapon_data.id)
	GameState.equip_weapon(weapon_data.id)
	if previous != null:
		WeaponPickup.spawn_drop(self, PICKUP_SCENE, previous, to_global(Vector2(0, 16)), Vector2.DOWN)

	_reset_feedback()
	_refresh()
	icon.modulate = Color(1.6, 1.35, 0.75, 1)
	receipt.text = "-%d" % price
	receipt.position.y = -28.0
	receipt.modulate.a = 1.0
	receipt.show()
	_feedback = create_tween().set_parallel()
	_feedback.tween_property(icon, "position:y", -26.0, 0.3).set_ease(Tween.EASE_OUT)
	_feedback.tween_property(icon, "modulate:a", 0.0, 0.3)
	_feedback.tween_property(receipt, "position:y", -41.0, 0.65)
	_feedback.tween_property(receipt, "modulate:a", 0.0, 0.65).set_ease(Tween.EASE_IN)


func _show_insufficient_funds() -> void:
	_reset_feedback()
	tag.modulate = Color("#ff6868")
	_feedback = create_tween()
	_feedback.tween_property(tag, "position:x", _tag_position.x - 2.0, 0.045)
	_feedback.tween_property(tag, "position:x", _tag_position.x + 2.0, 0.065)
	_feedback.tween_property(tag, "position:x", _tag_position.x, 0.045)
	_feedback.parallel().tween_property(tag, "modulate", Color.WHITE, 0.24)
	EventBus.shop_purchase_denied.emit()


func _reset_feedback() -> void:
	if _feedback != null:
		_feedback.kill()
	tag.position = _tag_position
	tag.modulate = Color.WHITE


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player = body
		_refresh()


func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		_refresh()


func _refresh() -> void:
	var legendary := weapon_data != null and weapon_data.is_legendary
	rarity.visible = legendary and not sold
	queue_redraw()
	if not sold:
		icon.texture = weapon_data.texture if weapon_data != null else null
		icon.self_modulate = WeaponPickup.GOLD.lightened(0.35) if legendary else Color.WHITE
		if icon.texture != null:
			var size := icon.texture.get_size()
			icon.scale = Vector2.ONE * (22.0 / maxf(size.x, size.y))
			var table_width := maxf(icon.scale.x * size.x + 5.0, 20.0)
			table.scale = Vector2.ONE * (table_width / table.texture.get_width())
	tag.text = "ПРОДАНО" if sold else "%d" % price
	tag.visible = weapon_data != null
	prompt.visible = not sold and weapon_data != null and is_instance_valid(_player)
	if prompt.visible:
		prompt.text = "%s · %d монет [E]" % [weapon_data.display_name, price]


func _draw() -> void:
	if weapon_data != null and weapon_data.is_legendary and not sold:
		var table_width := table.scale.x * table.texture.get_width()
		draw_rect(Rect2(-table_width * 0.4, 13, table_width * 0.8, 2), Color(WeaponPickup.GOLD, 0.6))
