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

@export_file("*.tscn") var boss_scene_path: String

@onready var room: DungeonRoom = $DungeonRoom
@onready var hero: Hero = $Hero
@onready var door_hint: Label = $DoorHint


func _ready() -> void:
	hero.movement_bounds = DungeonRoom.FLOOR.grow(-4.0)
	room.cleared = true
	room.set_exit_direction(Vector2i.UP, DungeonRoom.ExitKind.BOSS_GATE)
	_stock_shop()


func get_play_bounds() -> Rect2:
	var floor := DungeonRoom.FLOOR
	return Rect2(to_global(floor.position), to_global(floor.end) - to_global(floor.position))


func _stock_shop() -> void:
	var catalog := hero.weapon_holder.weapons
	var equipped := GameState.equipped_weapon_id
	for index in range(PRICE_TIERS.size()):
		var stock: Array[WeaponData] = []
		for data in catalog:
			if data != null and data.id != equipped and data.id in PRICE_TIERS[index]:
				stock.append(data)
		var slot := $Stands.get_child(index) as ShopWeaponSlot
		slot.visible = not stock.is_empty()
		if not stock.is_empty():
			slot.setup(stock.pick_random(), PRICES[index])


func _physics_process(_delta: float) -> void:
	door_hint.visible = room.get_exit_trigger().has_point(hero.position)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not room.get_exit_trigger().has_point(hero.position):
		return
	get_viewport().set_input_as_handled()
	if boss_scene_path.is_empty() or not ResourceLoader.exists(boss_scene_path, "PackedScene"):
		door_hint.text = "Путь к боссу пока закрыт"
		return
	var error := get_tree().change_scene_to_file(boss_scene_path)
	if error != OK:
		door_hint.text = "Не удалось открыть вход к боссу"
