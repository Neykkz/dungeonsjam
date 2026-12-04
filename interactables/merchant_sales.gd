extends Node2D

const Hero := preload("res://entities/hero/hero.gd")
const ShopStock := preload("res://interactables/shop_stock.gd")

@export var hero: Hero

@onready var stands: Node2D = $Stands
@onready var balance_label: Label = $Balance
@onready var drops: Node2D = $Drops

var _stocked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	visibility_changed.connect(_on_visibility_changed)
	EventBus.coins_changed.connect(_show_balance)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		process_mode = Node.PROCESS_MODE_DISABLED
		drops.remove_from_group(SpawnUtils.WORLD_GROUP)
		return

	process_mode = Node.PROCESS_MODE_INHERIT
	drops.add_to_group(SpawnUtils.WORLD_GROUP)
	if not _stocked:
		_stocked = true
		ShopStock.fill(stands, hero.weapon_holder.weapons)
	_show_balance(GameState.coins)


func clear_stock() -> void:
	for slot: ShopWeaponSlot in stands.get_children():
		slot.setup(null, 0)
	for drop in drops.get_children():
		drop.queue_free()


func _show_balance(balance: int) -> void:
	balance_label.text = "Монеты: %d" % balance
