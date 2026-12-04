@tool
class_name BreakableBarrel
extends StaticBody2D

const CLOSED := preload("res://assets/location/barrel_closed.png")
const OPEN := preload("res://assets/location/barrel_opened.png")
const WRECK := preload("res://assets/location/shop_furniture_atlas.png")
const WRECK_REGION := Rect2(438, 19, 177, 179)
const COIN := preload("res://items/coin.tscn")
const HEART := preload("res://items/heart_pickup.tscn")

@export_range(0.0, 1.0, 0.01) var coin_chance := 0.30
@export_range(0.0, 1.0, 0.01) var heart_chance := 0.10

@export var opened := false:
	set(value):
		opened = value
		queue_redraw()

var broken := false

@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent


func _ready() -> void:
	if not Engine.is_editor_hint():
		health.died.connect(_break)


func take_damage(amount: float) -> void:
	if not broken:
		health.take_damage(amount)


func _break() -> void:
	if broken:
		return
	broken = true
	set_deferred("collision_layer", 0)
	hurtbox.set_active(false)
	queue_redraw()
	var roll := randf()
	if roll < heart_chance:
		_drop_loot.call_deferred(HEART)
	elif roll < heart_chance + coin_chance:
		_drop_loot.call_deferred(COIN)


func _drop_loot(loot_scene: PackedScene) -> void:
	if not is_inside_tree():
		return
	var loot := SpawnUtils.spawn(self, loot_scene, global_position)
	if loot != null:
		var level := get_tree().current_scene
		var direction := Vector2.DOWN
		if level != null and level.has_method("get_play_bounds"):
			var bounds: Rect2 = level.call("get_play_bounds")
			direction = global_position.direction_to(bounds.get_center())
		loot.call("start_drop", direction)


func _draw() -> void:
	if not broken:
		var size := Vector2(11, 12 if opened else 13)
		draw_texture_rect(OPEN if opened else CLOSED, Rect2(-size * 0.5, size), false, Color("#baadbd"))
		return
	draw_texture_rect_region(WRECK, Rect2(-8, -5, 16, 11), WRECK_REGION, Color("#8f829e"))
