class_name BreakableFurniture
extends StaticBody2D

const DAMAGE_LAYER := 1 << 5
const WEAPON_HURTBOX_LAYER := 1 << 2
const DEBRIS := preload("res://assets/location/shop_furniture_atlas.png")
const DEBRIS_REGION := Rect2(309, 966, 117, 115)

var broken := false
var _hurtbox: HurtboxComponent
var _sprite: Sprite2D
var _debris_rect: Rect2


func _ready() -> void:
	var health := HealthComponent.new()
	health.max_health = 0.01
	health.died.connect(_break)
	add_child(health)

	_hurtbox = HurtboxComponent.new()
	_hurtbox.hurtbox_layer = WEAPON_HURTBOX_LAYER | DAMAGE_LAYER
	_hurtbox.health_component = health
	_hurtbox.auto_find_components = false
	var footprint := Rect2()
	for child in get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var size: Vector2 = child.shape.size
			var rect: Rect2 = child.transform * Rect2(-size * 0.5, size)
			footprint = footprint.merge(rect) if footprint.has_area() else rect
		elif child is Sprite2D:
			_sprite = child
	var hit_rect := footprint.grow_individual(footprint.size.x * 0.25, footprint.size.y * 0.25,
		footprint.size.x * 0.25, footprint.size.y * 0.25)
	if _sprite != null:
		hit_rect = hit_rect.merge(_sprite.transform * _sprite.get_rect())

	var shape := RectangleShape2D.new()
	shape.size = hit_rect.size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = hit_rect.get_center()
	_hurtbox.add_child(collider)
	add_child(_hurtbox)
	var width := maxf(footprint.size.x, 11.0)
	_debris_rect = Rect2(Vector2(-width * 0.5, -6.0), Vector2(width, 9.0))


static func is_decor_hurtbox(collider: Object) -> bool:
	return collider is HurtboxComponent and (collider.collision_layer & DAMAGE_LAYER) != 0


func _break() -> void:
	broken = true
	set_deferred("collision_layer", 0)
	_hurtbox.set_active(false)
	if _sprite != null:
		_sprite.hide()
	queue_redraw()


func _draw() -> void:
	if broken:
		draw_texture_rect_region(DEBRIS, _debris_rect, DEBRIS_REGION, Color("#b8afbe"))
