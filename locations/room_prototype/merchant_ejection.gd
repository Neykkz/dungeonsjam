extends Node

signal hero_ejected

const MerchantSales := preload("res://interactables/merchant_sales.gd")
const ABANDONED_NOTE := preload("res://interactables/abandoned_shop_note.tscn")
const LAUNCH_X := -45.0
const LAUNCH_RISE := 22.0

@export var merchant: Merchant

@onready var sales := get_parent() as MerchantSales
@onready var hero := sales.hero
@onready var weapon_table := sales.get_node("Stands/Weapon/Table") as Sprite2D

var _ejecting := false
var _abandoned := false
var _arrival_position: Vector2


func _ready() -> void:
	_arrival_position = hero.position
	EventBus.shop_purchase_denied.connect(_on_purchase_denied)


func _input(event: InputEvent) -> void:
	if _ejecting and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()


func _on_purchase_denied() -> void:
	if _ejecting or _abandoned or not sales.is_visible_in_tree():
		return

	_ejecting = true
	await _play_confrontation()
	await _launch_hero()

	_abandoned = true
	merchant.queue_free()
	sales.clear_stock()
	var note := ABANDONED_NOTE.instantiate() as Node2D
	note.position = sales.to_local(weapon_table.global_position) + Vector2(0, -7)
	sales.add_child(note)
	hero_ejected.emit()
	var landing_start := Vector2(LAUNCH_X, _arrival_position.y - LAUNCH_RISE)
	await hero.play_shop_landing(landing_start, _arrival_position)
	_ejecting = false


func _play_confrontation() -> void:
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


func _launch_hero() -> void:
	var previous_z := hero.z_index
	hero.z_index = 4
	var launch := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var launch_end := Vector2(LAUNCH_X, hero.position.y - LAUNCH_RISE)
	launch.tween_property(hero, "position", launch_end, 0.4)
	launch.parallel().tween_property(hero, "rotation", -TAU * 1.5, 0.4)
	await launch.finished
	hero.rotation = 0.0
	hero.z_index = previous_z
