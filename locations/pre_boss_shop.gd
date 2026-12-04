extends Node2D

const DungeonRoom := preload("res://locations/dungeon_room.gd")
const Hero := preload("res://entities/hero/hero.gd")
const ABANDONED_NOTE := preload("res://interactables/abandoned_shop_note.tscn")
const PRICE_TIERS := [
	[&"wooden_sword", &"shield", &"worm_whip", &"violin"],
	[&"pizza", &"frying_pan", &"baguette_spear"],
	[&"dynamite", &"fork_staff", &"guitar"],
]
const PRICES := [5, 8, 12]
const BOSS_GATE_APPROACH := Rect2(DungeonRoom.CENTER_X - 15.0, DungeonRoom.FLOOR_TOP, 30.0, 15.0)

@export_file("*.tscn") var boss_scene_path: String

@onready var room: DungeonRoom = $DungeonRoom
@onready var hero: Hero = $Hero
@onready var door_hint: Label = $DoorHint
@onready var merchant: Merchant = $Merchant
@onready var stands: Node2D = $Stands
@onready var reaction: Label = $Hero/Reaction
@onready var _left_aisle_x: float = ($Stands/Potion.position.x + $Stands/Weapon.position.x) * 0.5

var _ejecting := false


func _ready() -> void:
	hero.movement_bounds = DungeonRoom.FLOOR.grow(-4.0)
	_fit_wall_colliders()
	room.cleared = true
	room.floor_seed = randi()
	$Status.text = "Комната %d/%d · Магазин" % [GameState.SHOP_ROOM, GameState.ROOM_COUNT]
	room.set_exit_direction(Vector2i.UP, DungeonRoom.ExitKind.BOSS_GATE)
	if GameState.shop_abandoned:
		_empty_shop()
		return
	_stock_shop()
	EventBus.coins_changed.connect(_on_coins_changed)
	_check_affordability.call_deferred()


func _fit_wall_colliders() -> void:
	var floor := DungeonRoom.FLOOR
	var walls := $Walls as StaticBody2D
	var wall_depth := Vector2(DungeonRoom.SIDE_WALL_DEPTH, DungeonRoom.HORIZONTAL_WALL_DEPTH)
	var outer := Rect2(floor.position - wall_depth, floor.size + wall_depth * 2.0)
	var bounds := [
		Rect2(outer.position, Vector2(outer.size.x, wall_depth.y)),
		Rect2(outer.position.x, floor.end.y, outer.size.x, wall_depth.y),
		Rect2(outer.position.x, floor.position.y, wall_depth.x, floor.size.y),
		Rect2(floor.end.x, floor.position.y, wall_depth.x, floor.size.y),
	]
	for wall: Rect2 in bounds:
		var shape := RectangleShape2D.new()
		shape.size = wall.size
		var collider := CollisionShape2D.new()
		collider.position = wall.get_center()
		collider.shape = shape
		walls.add_child(collider)


func get_play_bounds() -> Rect2:
	var floor := DungeonRoom.FLOOR
	return Rect2(to_global(floor.position), to_global(floor.end) - to_global(floor.position))


func _stock_shop() -> void:
	var regular: Array[WeaponData] = []
	for item in hero.weapon_holder.weapons:
		if item != null and item.id not in [GameState.equipped_weapon_id, &"excalibur"]:
			regular.append(item)
	regular.shuffle()

	# Цена отсчитывается от суммы до трат, в том числе до подношения.
	var price_floor := GameState.get_shop_price_floor()
	var offering_price := GameState.get_queen_shop_price()
	var potion_slot := $Stands/Potion as ShopWeaponSlot
	var potion: PotionData = GameState.POTIONS.pick_random()
	var potion_price := offering_price if offering_price >= 0 else maxi(potion.price, price_floor)
	potion_slot.setup_potion(potion, potion_price)
	var weapon_slot := $Stands/Weapon as ShopWeaponSlot
	if not regular.is_empty():
		var weapon: WeaponData = regular.pop_back()
		weapon_slot.setup(weapon, maxi(_weapon_price(weapon.id), price_floor))
	var other_slot := $Stands/Alternate as ShopWeaponSlot
	if not regular.is_empty():
		var alternate: WeaponData = regular.pop_back()
		other_slot.setup(alternate, maxi(_weapon_price(alternate.id), price_floor))


func _weapon_price(id: StringName) -> int:
	for index in range(PRICE_TIERS.size()):
		if id in PRICE_TIERS[index]:
			return PRICES[index]
	return PRICES[0]


func _physics_process(_delta: float) -> void:
	door_hint.visible = not _ejecting and BOSS_GATE_APPROACH.has_point(hero.position)


func _on_coins_changed(_balance: int) -> void:
	_check_affordability.call_deferred()


func _check_affordability() -> void:
	if _ejecting or GameState.shop_abandoned or not is_inside_tree() or hero.hp <= 0:
		return
	for slot: ShopWeaponSlot in stands.get_children():
		if slot.sold or slot.can_afford(GameState.coins):
			return
	_eject_customer()


func _empty_shop() -> void:
	merchant.hide()
	merchant.queue_free()
	for slot: ShopWeaponSlot in stands.get_children():
		slot.setup(null, 0)
	var note := ABANDONED_NOTE.instantiate() as Node2D
	var table := $Stands/Weapon/Table as Sprite2D
	note.position = to_local(table.global_position) + Vector2(0, -7)
	add_child(note)


func _input(event: InputEvent) -> void:
	if _ejecting and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()


func _eject_customer() -> void:
	_ejecting = true
	hero.set_physics_process(false)
	hero.set_process_unhandled_key_input(false)
	hero.place_at(hero.position)
	hero.facing = Vector2.RIGHT
	merchant.warn_customer()

	var destination := merchant.position + Vector2(-33, 7)
	var approach := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	approach.tween_property(hero, "position:x", _left_aisle_x, 0.18)
	approach.tween_property(hero, "position:y", destination.y, 0.40)
	approach.tween_property(hero, "position:x", destination.x, 0.18)
	approach.tween_interval(1.35)
	await approach.finished
	await merchant.hide_warning()
	await _show_surprise()
	await merchant.swing_at_customer()

	hero.z_index = 4
	var launch_start := hero.position
	var launch_end := Vector2(-45, launch_start.y - 22)
	var launch := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	launch.tween_method(_follow_launch_arc.bind(launch_start, launch_end), 0.0, 1.0, 0.4)
	launch.tween_property(hero, "rotation", -TAU * 1.5, 0.4)
	await launch.finished

	var pause := create_tween()
	pause.tween_interval(0.8)
	await pause.finished

	if GameState.return_from_shop() != OK:
		hero.z_index = 0
		hero.rotation = 0.0
		hero.place_at(Vector2(DungeonRoom.CENTER_X, DungeonRoom.FLOOR_BOTTOM - 13))
		hero.set_physics_process(true)
		hero.set_process_unhandled_key_input(true)
		_ejecting = false
		push_error("Не удалось вернуться в первую комнату.")


func _show_surprise() -> void:
	reaction.modulate.a = 0.0
	reaction.scale = Vector2.ONE * 0.35
	reaction.show()
	var appear := create_tween().set_trans(Tween.TRANS_SINE)
	appear.tween_property(reaction, "scale", Vector2.ONE * 0.6, 0.22).set_ease(Tween.EASE_OUT)
	appear.parallel().tween_property(reaction, "modulate:a", 1.0, 0.16)
	appear.tween_interval(0.8)
	appear.tween_property(reaction, "modulate:a", 0.0, 0.22)
	await appear.finished
	reaction.hide()


func _follow_launch_arc(progress: float, start: Vector2, destination: Vector2) -> void:
	hero.position = start.lerp(destination, progress) + Vector2.UP * sin(PI * progress) * 17.0


func _unhandled_input(event: InputEvent) -> void:
	if _ejecting or not event.is_action_pressed("interact") or not BOSS_GATE_APPROACH.has_point(hero.position):
		return
	get_viewport().set_input_as_handled()
	if boss_scene_path.is_empty() or not ResourceLoader.exists(boss_scene_path, "PackedScene"):
		door_hint.text = "Путь к боссу пока закрыт"
		return
	var error := get_tree().change_scene_to_file(boss_scene_path)
	if error != OK:
		door_hint.text = "Не удалось открыть вход к боссу"
