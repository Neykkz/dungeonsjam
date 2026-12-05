extends Node
class_name MerchantEjection

signal hero_ejected

const MerchantSales := preload("res://interactables/merchant_sales.gd")
const ABANDONED_NOTE := preload("res://interactables/abandoned_shop_note.tscn")
const REACTION_FONT := preload("res://ui/pixel_effect_font.tres")
const LAUNCH_X := -45.0
const LAUNCH_RISE := 22.0

@export var merchant: Merchant

@onready var sales := get_parent() as MerchantSales
@onready var hero := sales.hero

var _ejecting := false
var _arrival_position: Vector2


func _ready() -> void:
	_arrival_position = hero.position


func intercept_exit() -> bool:
	if _ejecting:
		return true
	if not is_instance_valid(merchant) or not sales.is_visible_in_tree() or sales.has_purchase() or sales.can_afford_item():
		return false
	_ejecting = true
	_eject_hero.call_deferred()
	return true


func _input(event: InputEvent) -> void:
	if _ejecting and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()


func _eject_hero() -> void:
	await _play_confrontation()
	await _launch_hero()
	_abandon_market()
	hero_ejected.emit()
	var landing_start := Vector2(LAUNCH_X, _arrival_position.y - LAUNCH_RISE)
	await hero.play_shop_landing(landing_start, _arrival_position)
	_ejecting = false


func _abandon_market() -> void:
	var note := ABANDONED_NOTE.instantiate() as Node2D
	note.position = merchant.position + Vector2(0, 12)
	merchant.get_parent().add_child(note)
	merchant.hide()
	merchant.queue_free()
	for slot: ShopWeaponSlot in sales.stands.get_children():
		slot.setup(null, 0)


func _play_confrontation() -> void:
	hero.set_physics_process(false)
	hero.set_process_unhandled_key_input(false)
	hero.place_at(hero.position)
	hero.facing = Vector2.RIGHT
	merchant.warn_customer("Ты ничего не купил? Это очень странно.")

	var destination := merchant.position + Vector2(-33, 7)
	var approach := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	approach.tween_property(hero, "position", destination, 0.85)
	approach.tween_interval(1.55)
	await approach.finished
	merchant.warn_customer("А, у тебя нет денег.")
	await get_tree().create_timer(1.65).timeout
	await _show_hero_reaction()
	await merchant.hide_warning()
	await merchant.swing_at_customer("ФУ, НИЩИЙ!", true)


func _show_hero_reaction() -> void:
	var reaction := Label.new()
	reaction.text = "?!"
	reaction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reaction.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reaction.position = Vector2(-12, -21)
	reaction.size.x = 24
	reaction.z_index = 6
	reaction.add_theme_font_override("font", REACTION_FONT)
	reaction.add_theme_font_size_override("font_size", 10)
	reaction.add_theme_color_override("font_outline_color", Color("#211526"))
	reaction.add_theme_constant_override("outline_size", 3)
	hero.add_child(reaction)
	var rise := reaction.create_tween().set_trans(Tween.TRANS_SINE)
	rise.tween_property(reaction, "position:y", -31.0, 0.35)
	rise.tween_interval(0.65)
	await rise.finished
	reaction.queue_free()


func _launch_hero() -> void:
	var previous_z := hero.z_index
	hero.z_index = 4
	var launch := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var launch_end := Vector2(LAUNCH_X, hero.position.y - LAUNCH_RISE)
	launch.tween_property(hero, "position", launch_end, 0.55)
	launch.parallel().tween_property(hero, "rotation", -TAU * 1.5, 0.55)
	await launch.finished
	hero.rotation = 0.0
	hero.z_index = previous_z
