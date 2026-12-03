extends Node2D

const Hero := preload("res://entities/hero.gd")
const SLIME_SCENE := preload("res://entities/slime.tscn")
const WALK_BOUNDS := Rect2(20, 38, 280, 122)
const LEFT_DOOR := Rect2(56, 34, 24, 10)
const RIGHT_DOOR := Rect2(240, 34, 24, 10)
const HEALTH_FRAME := preload("res://assets/ui/dungeon-health-frame.png")
const PLAYER_SPAWN := Vector2(160, 138)
const LEFT_SPAWNS := [Vector2(56, 79), Vector2(112, 91), Vector2(73, 117), Vector2(125, 58)]
const RIGHT_SPAWNS := [Vector2(264, 79), Vector2(208, 91), Vector2(247, 117), Vector2(195, 58)]



@onready var status: Label = $Status
@onready var dungeon_room = $DungeonRoom
@onready var hero: Hero = $Hero
@onready var enemies: Node2D = $Enemies

var random := RandomNumberGenerator.new()
var depth := 1
var living_enemies := 0


func _ready() -> void:
	random.randomize()
	hero.health_changed.connect(_on_hero_health_changed)
	for slime in get_tree().get_nodes_in_group("dungeon_slime"):
		if is_ancestor_of(slime):
			register_slime(slime)
	update_status()


func _physics_process(_delta: float) -> void:
	if hero.hp == 0 or living_enemies > 0:
		return
	if LEFT_DOOR.has_point(hero.position):
		enter_room(false)
	elif RIGHT_DOOR.has_point(hero.position):
		enter_room(true)


func register_slime(slime: CharacterBody2D) -> void:
	slime.movement_bounds = WALK_BOUNDS
	slime.defeated.connect(_on_slime_defeated)
	living_enemies += 1


func _on_slime_defeated() -> void:
	living_enemies -= 1
	update_status()


func _on_hero_health_changed(_hp: int) -> void:
	update_status()


func enter_room(right: bool) -> void:
	depth += 1
	hero.place_at(PLAYER_SPAWN)
	dungeon_room.generate_furnishings(random, right)
	var near_side: Array = (RIGHT_SPAWNS if right else LEFT_SPAWNS).duplicate()
	var far_side: Array = (LEFT_SPAWNS if right else RIGHT_SPAWNS).duplicate()
	var count := 2 if depth == 2 else random.randi_range(2, mini(depth, 4))
	for index in range(count):
		var points := near_side if index % 2 == 0 else far_side
		var spawn_index := random.randi_range(0, points.size() - 1)
		var slime := SLIME_SCENE.instantiate() as CharacterBody2D
		slime.position = points.pop_at(spawn_index)
		register_slime(slime)
		enemies.add_child(slime)
	update_status()


func update_status() -> void:
	dungeon_room.cleared = living_enemies == 0
	dungeon_room.queue_redraw()
	var instruction := "Arrows: move   Space: attack" if depth == 1 else "Slimes left: %d" % living_enemies
	if living_enemies == 0:
		instruction = "Cleared   Choose a door: left or right"
	if hero.hp == 0:
		instruction = "Defeated   R: restart"
	status.text = "Room %d    |    %s" % [depth, instruction]
	queue_redraw()


func _draw() -> void:
	draw_health_bar(Rect2(244, 2, 59, 12), hero.hp, Hero.PLAYER_MAX_HP, Color("#b35460"))
	draw_string(ThemeDB.fallback_font, Vector2(224, 11), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#f0dac2"))


func draw_health_bar(bounds: Rect2, hp: int, max_hp: int, color: Color) -> void:
	var inner := Rect2(bounds.position + bounds.size * Vector2(0.125, 0.3), bounds.size * Vector2(0.75, 0.4))
	draw_rect(inner.grow(0.2), Color("#211a28"))
	var segment := inner.size.x / max_hp
	for index in range(hp):
		var cell := Rect2(inner.position + Vector2(index * segment, 0), Vector2(segment - 0.45, inner.size.y))
		draw_rect(cell, color)
		draw_rect(Rect2(cell.position, Vector2(cell.size.x, 0.65)), color.lightened(0.25))
	draw_texture_rect(HEALTH_FRAME, bounds, false)
