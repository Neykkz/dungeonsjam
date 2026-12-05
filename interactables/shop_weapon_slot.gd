class_name ShopWeaponSlot
extends Area2D

const PICKUP_SCENE := preload("res://weapons/weapon_pickup.tscn")
const TABLE_COLLISION_MARGIN := Vector2(2.0, 2.0)

@export var weapon_data: WeaponData:
	set(value):
		weapon_data = null if value != null and value.story_only else value
@export var potion_data: PotionData
@export_range(0, 999) var price: int = 5

@onready var icon: Sprite2D = $Weapon
@onready var table: Sprite2D = $Table
@onready var _table_shape: RectangleShape2D = $Table/Body/CollisionShape2D.shape
@onready var tag: Label = $Price
@onready var prompt: Label = $Prompt
@onready var receipt: Label = $Receipt

var sold := false
var drop_container: Node2D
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
	potion_data = null
	price = maxi(cost, 0)
	if is_node_ready():
		_refresh()


func setup_potion(potion: PotionData, cost: int = -1) -> void:
	weapon_data = null
	potion_data = potion
	price = potion.price if cost < 0 else cost
	if is_node_ready():
		_refresh()


func _has_offer() -> bool:
	return weapon_data != null or potion_data != null


func can_afford(balance: int) -> bool:
	return not sold and _has_offer() and balance >= price and (
		weapon_data == null or weapon_data.id != GameState.equipped_weapon_id
	)


func _unhandled_input(event: InputEvent) -> void:
	if sold or not _has_offer() or not is_instance_valid(_player):
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_buy()


func _buy() -> void:
	if sold or not _has_offer() or not is_instance_valid(_player):
		return
	if _player.get("hp") <= 0:
		return
	var holder := _player.get_node_or_null("WeaponHolder") as WeaponHolder
	if weapon_data != null:
		if holder == null or holder.get_weapon_data(weapon_data.id) == null:
			return
		if GameState.equipped_weapon_id == weapon_data.id:
			prompt.text = "Уже в руках"
			return

	sold = true
	if not GameState.try_spend_coins(price):
		sold = false
		_show_insufficient_funds()
		return

	if potion_data != null:
		GameState.add_potion(potion_data)
	else:
		var previous := holder.get_weapon_data(GameState.equipped_weapon_id)
		GameState.unlock_weapon(weapon_data.id)
		GameState.equip_weapon(weapon_data.id)
		if previous != null:
			WeaponPickup.spawn_drop(self, PICKUP_SCENE, previous, to_global(Vector2(0, 16)), Vector2.DOWN, drop_container)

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
	var legendary := weapon_data != null and weapon_data.get_rarity() == WeaponData.Rarity.LEGENDARY
	if not sold:
		icon.texture = potion_data.texture if potion_data != null else (weapon_data.texture if weapon_data != null else null)
		icon.self_modulate = WeaponPickup.GOLD.lightened(0.35) if legendary else Color.WHITE
		if icon.texture != null:
			var size := icon.texture.get_size()
			icon.scale = Vector2.ONE * (22.0 / maxf(size.x, size.y))
			var table_width := maxf(icon.scale.x * size.x + 5.0, 20.0)
			table.scale = Vector2.ONE * (table_width / table.texture.get_width())
			_table_shape.set_deferred("size", table.texture.get_size() + TABLE_COLLISION_MARGIN / table.scale)
	tag.text = "%d" % price if not sold else ""
	tag.visible = not sold and _has_offer()
	prompt.visible = not sold and _has_offer() and is_instance_valid(_player)
	if prompt.visible:
		if potion_data != null:
			prompt.text = KeyBindings.format_hint("%s · %d монет [E]\n%s" % [potion_data.display_name, price, potion_data.description])
		else:
			prompt.text = KeyBindings.format_hint("%s · %d монет [E]" % [weapon_data.display_name, price])
