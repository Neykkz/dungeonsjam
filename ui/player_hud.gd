@tool
extends Node2D

const READABLE_FONT := preload("res://ui/readable_font.tres")
const Hero := preload("res://entities/hero/hero.gd")
const RESTART_MENU := preload("res://ui/restart_menu.tscn")
const PORTRAIT_SOURCE := Rect2(89, 66, 76, 76)
const PORTRAIT_CENTER := Vector2(27, 18)
const PORTRAIT_RADIUS := 12.5
const COIN_ICON := preload("res://assets/items/coin.png")
const CHARGE_TRACK := Rect2(46, 23, 73, 6)

@export var hero: Hero

var heart_shape := PackedVector2Array([
	Vector2(0, -3), Vector2(2, -5), Vector2(4, -5), Vector2(6, -3),
	Vector2(6, 0), Vector2(4, 3), Vector2(0, 6), Vector2(-4, 3),
	Vector2(-6, 0), Vector2(-6, -3), Vector2(-4, -5), Vector2(-2, -5),
])
var charge_frame := PackedVector2Array([
	Vector2(46, 21), Vector2(119, 21), Vector2(122, 24), Vector2(122, 28),
	Vector2(119, 31), Vector2(46, 31), Vector2(43, 28), Vector2(43, 24),
])
var displayed_hp := -1
var displayed_charge := -1.0
var displayed_coins := 0
var displayed_weapon := ""
var potion_text := ""


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_child(RESTART_MENU.instantiate())
	EventBus.coins_changed.connect(_on_coins_changed)
	GameState.weapon_changed.connect(_on_weapon_changed)
	GameState.potions_changed.connect(_on_potions_changed)
	hero.health_changed.connect(_on_hero_health_changed)
	_on_potions_changed()
	_on_coins_changed(GameState.coins)
	_on_weapon_changed(GameState.equipped_weapon_id)


func _on_coins_changed(total: int) -> void:
	displayed_coins = total
	queue_redraw()


func _on_weapon_changed(weapon_id: StringName) -> void:
	var weapon := hero.weapon_holder.get_weapon_data(weapon_id)
	displayed_weapon = weapon.display_name if weapon != null else "—"
	queue_redraw()


func _on_hero_health_changed(_hp: int) -> void:
	_on_potions_changed()


func _on_potions_changed() -> void:
	var next := GameState.get_usable_potion()
	if next != null:
		potion_text = "[Q] %s · %d" % [next.display_name, GameState.potions.size()]
	elif not GameState.potions.is_empty():
		potion_text = "Зелье лечения · %d" % GameState.potions.size()
	else:
		potion_text = ""
	queue_redraw()


func _process(_delta: float) -> void:
	if not is_instance_valid(hero):
		return
	var charge := hero.get_attack_charge()
	if displayed_hp != hero.hp or not is_equal_approx(displayed_charge, charge):
		displayed_hp = hero.hp
		displayed_charge = charge
		queue_redraw()


func _draw() -> void:
	draw_portrait()
	for index in range(Hero.PLAYER_MAX_HP):
		draw_heart(Vector2(49 + index * 13, 12), index < displayed_hp)
	draw_charge()
	if not Engine.is_editor_hint():
		draw_texture_rect(COIN_ICON, Rect2(13, 36, 7, 7), false)
		var font := READABLE_FONT
		var text := "%d   |   %s" % [displayed_coins, displayed_weapon]
		draw_string_outline(font, Vector2(24, 43), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color("#17111d"))
		draw_string(font, Vector2(24, 43), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#ffe3a8"))
		if not potion_text.is_empty():
			draw_string_outline(font, Vector2(13, 55), potion_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color("#17111d"))
			draw_string(font, Vector2(13, 55), potion_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#b4e1cd"))


func draw_portrait() -> void:
	draw_circle(PORTRAIT_CENTER + Vector2(0, 1), 15.5, Color("#100c16"), true, -1.0, true)
	draw_circle(PORTRAIT_CENTER, 14.5, Color("#9c5f3d"), true, -1.0, true)
	draw_circle(PORTRAIT_CENTER, 13.5, Color("#e7b775"), true, -1.0, true)
	draw_circle(PORTRAIT_CENTER, PORTRAIT_RADIUS, Color("#352940"), true, -1.0, true)

	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray([Color.WHITE])
	var texture_size := Hero.HERO_FRONT.get_size()
	for index in range(32):
		var edge := Vector2.from_angle(TAU * index / 32)
		vertices.append(PORTRAIT_CENTER + edge * PORTRAIT_RADIUS)
		uvs.append((PORTRAIT_SOURCE.get_center() + edge * PORTRAIT_SOURCE.size / 2) / texture_size)
	draw_polygon(vertices, colors, uvs, Hero.HERO_FRONT)
	draw_arc(PORTRAIT_CENTER, 14.0, PI * 1.05, PI * 1.75, 20, Color("#ffe4ad"), 0.75, true)


func draw_heart(center: Vector2, filled: bool) -> void:
	var outline := Color("#dd7356") if filled else Color("#754a42")
	var inside := Color("#aa292e") if filled else Color("#231c29")
	draw_set_transform(center + Vector2(0, 0.8))
	draw_colored_polygon(heart_shape, Color("#120d16"))
	draw_set_transform(center)
	draw_colored_polygon(heart_shape, outline)
	draw_set_transform(center, 0.0, Vector2(0.78, 0.78))
	draw_colored_polygon(heart_shape, inside)
	if filled:
		draw_rect(Rect2(-3.5, -2.8, 2, 1.3), Color("#ffcca1"))
		draw_rect(Rect2(-4.4, -1.5, 1.2, 1.2), Color("#ef8e69"))
	draw_set_transform(Vector2.ZERO)


func draw_charge() -> void:
	draw_colored_polygon(charge_frame, Color("#bc8654"))
	draw_line(Vector2(46, 21.5), Vector2(119, 21.5), Color("#f5cd91"))
	draw_rect(CHARGE_TRACK, Color("#151b30"))
	if displayed_charge > 0.0:
		var fill := Rect2(CHARGE_TRACK.position, Vector2(CHARGE_TRACK.size.x * displayed_charge, CHARGE_TRACK.size.y))
		draw_rect(fill, Color("#356fc2"))
		draw_rect(Rect2(fill.position, Vector2(fill.size.x, 2)), Color("#69baf5"))
