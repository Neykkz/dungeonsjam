extends CanvasLayer

const Hero := preload("res://entities/hero/hero.gd")

var _counter := Label.new()


func _ready() -> void:
	name = "PlayerDeathDebug"
	layer = 8
	_counter.name = "DeathCounter"
	_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter.add_theme_constant_override("outline_size", 4)
	_counter.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_counter)
	_counter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_counter.offset_left = 12
	_counter.offset_right = 200
	_counter.offset_top = -36
	_counter.offset_bottom = -12
	GameState.player_deaths_changed.connect(_update_counter)
	get_tree().scene_changed.connect(_update_visibility)
	_update_counter(GameState.player_deaths)
	_update_visibility()


func _update_visibility() -> void:
	var scene := get_tree().current_scene
	_counter.visible = scene != null and not scene.is_in_group(&"intro_screen")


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


func _update_counter(total_deaths: int) -> void:
	_counter.text = "Смерти: %d" % total_deaths
