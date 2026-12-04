extends Node2D

const DungeonRoom := preload("res://locations/dungeon_room.gd")
const Hero := preload("res://entities/hero/hero.gd")
const PRICE_TIERS := [
	[&"wooden_sword", &"shield", &"worm_whip", &"violin"],
	[&"pizza", &"frying_pan", &"baguette_spear"],
	[&"dynamite", &"fork_staff", &"guitar"],
	[&"excalibur"],
]
const PRICES := [5, 8, 12, 25]
const BOSS_GATE_APPROACH := Rect2(DungeonRoom.CENTER_X - 15.0, DungeonRoom.FLOOR_TOP, 30.0, 15.0)

@export_file("*.tscn") var boss_scene_path: String

@onready var room: DungeonRoom = $DungeonRoom
@onready var hero: Hero = $Hero
@onready var door_hint: Label = $DoorHint


func _ready() -> void:
	hero.movement_bounds = DungeonRoom.FLOOR.grow(-4.0)
	_fit_wall_colliders()
	room.cleared = true
	room.set_exit_direction(Vector2i.UP, DungeonRoom.ExitKind.BOSS_GATE)
	_stock_shop()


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
	var legendary: WeaponData
	for item in hero.weapon_holder.weapons:
		if item == null or item.id == GameState.equipped_weapon_id:
			continue
		if item.id == &"excalibur":
			legendary = item
		else:
			regular.append(item)
	regular.shuffle()

	var potion_slot := $Stands/Potion as ShopWeaponSlot
	potion_slot.setup_potion(GameState.POTIONS.pick_random())
	var weapon_slot := $Stands/Weapon as ShopWeaponSlot
	if not regular.is_empty():
		var weapon: WeaponData = regular.pop_back()
		weapon_slot.setup(weapon, _weapon_price(weapon.id))
	var other_slot := $Stands/Legendary as ShopWeaponSlot
	if legendary != null:
		other_slot.setup(legendary, _weapon_price(legendary.id))
	elif not regular.is_empty():
		var alternate: WeaponData = regular.pop_back()
		other_slot.setup(alternate, _weapon_price(alternate.id))


func _weapon_price(id: StringName) -> int:
	for index in range(PRICE_TIERS.size()):
		if id in PRICE_TIERS[index]:
			return PRICES[index]
	return PRICES[0]


func _physics_process(_delta: float) -> void:
	door_hint.visible = BOSS_GATE_APPROACH.has_point(hero.position)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not BOSS_GATE_APPROACH.has_point(hero.position):
		return
	get_viewport().set_input_as_handled()
	if boss_scene_path.is_empty() or not ResourceLoader.exists(boss_scene_path, "PackedScene"):
		door_hint.text = "Путь к боссу пока закрыт"
		return
	var error := get_tree().change_scene_to_file(boss_scene_path)
	if error != OK:
		door_hint.text = "Не удалось открыть вход к боссу"
