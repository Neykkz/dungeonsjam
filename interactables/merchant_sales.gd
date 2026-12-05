extends Node2D

const Hero := preload("res://entities/hero/hero.gd")
const ShopStock := preload("res://interactables/shop_stock.gd")

@export var hero: Hero
@export var queen_offering_id: StringName

@onready var stands: Node2D = $Stands
@onready var drops: Node2D = $Drops

var _stocked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	for slot: ShopWeaponSlot in stands.get_children():
		slot.drop_container = drops
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		process_mode = Node.PROCESS_MODE_DISABLED
		drops.remove_from_group(SpawnUtils.WORLD_GROUP)
		return

	process_mode = Node.PROCESS_MODE_INHERIT
	drops.add_to_group(SpawnUtils.WORLD_GROUP)
	if not _stocked:
		_stocked = true
		var price_floor := GameState.coins + 1 if _has_queen_offering() else 0
		var potion_price := price_floor if price_floor > 0 else -1
		ShopStock.fill(stands, hero.weapon_holder.weapons, price_floor, potion_price)


func _has_queen_offering() -> bool:
	return queen_offering_id != &"" and GameState.has_queen_offering(queen_offering_id)


func has_purchase() -> bool:
	for slot: ShopWeaponSlot in stands.get_children():
		if slot.sold:
			return true
	return false


func can_afford_item() -> bool:
	for slot: ShopWeaponSlot in stands.get_children():
		if slot.can_afford(GameState.coins):
			return true
	return false
