extends "res://locations/room_prototype/merchant_sales.gd"

const RoomMap := preload("res://locations/room_prototype/room_map.gd")

@export var merchant: Merchant
@export var room_map: RoomMap

var _ejecting := false
var _abandoned := false
var _arrival_position: Vector2


func _ready() -> void:
	super._ready()
	_arrival_position = hero.position
	EventBus.shop_purchase_denied.connect(_on_purchase_denied)


func _input(event: InputEvent) -> void:
	if _ejecting and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()


func _on_purchase_denied() -> void:
	if _ejecting or _abandoned or not is_visible_in_tree():
		return

	_ejecting = true
	hero.set_physics_process(false)
	hero.set_process_unhandled_key_input(false)
	hero.place_at(hero.position)
	hero.facing = Vector2.RIGHT
	merchant.warn_customer()

	var destination := merchant.position + Vector2(-33, 7)
	var approach := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	approach.tween_property(hero, "position", destination, 0.55)
	approach.tween_interval(0.75)
	await approach.finished
	await merchant.hide_warning()
	await merchant.swing_at_customer()

	var previous_z := hero.z_index
	hero.z_index = 4
	var launch := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	launch.tween_property(hero, "position", Vector2(-45, hero.position.y - 22), 0.4)
	launch.parallel().tween_property(hero, "rotation", -TAU * 1.5, 0.4)
	await launch.finished
	hero.rotation = 0.0
	hero.z_index = previous_z

	_abandoned = true
	merchant.queue_free()
	for slot: ShopWeaponSlot in stands.get_children():
		slot.setup(null, 0)
	for drop in drops.get_children():
		drop.queue_free()
	room_map.show_room(RoomMap.START_CELL)
	await hero.play_shop_landing(Vector2(-45, _arrival_position.y - 22), _arrival_position)
	_ejecting = false
