extends Node

## Чит: K — мгновенная смерть героя (для проверки смертей и концовок).

const Hero := preload("res://entities/hero/hero.gd")


func _ready() -> void:
	name = "PlayerDeathDebug"


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode != KEY_K:
		return
	var hero := get_tree().get_first_node_in_group(&"dungeon_hero") as Hero
	if hero == null or hero.hp <= 0:
		return
	get_viewport().set_input_as_handled()
	hero.take_damage(hero.hp)
