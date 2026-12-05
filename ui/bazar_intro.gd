extends Control

const FRAMES: Array[Texture2D] = [
	preload("res://assets/ui/bazar/bazar.png"),
	preload("res://assets/ui/bazar/bazar_scene_2.png"),
	preload("res://assets/ui/bazar/bazar_scene_3.png"),
	preload("res://assets/ui/bazar/bazar_scene_4.png"),
	preload("res://assets/ui/bazar/bazar_scene_5.png"),
	preload("res://assets/ui/bazar/bazar_fallen_5.png"),
]

@onready var _illustration: TextureRect = $Illustration
var _frame := 0


func _ready() -> void:
	_illustration.texture = FRAMES[_frame]


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	match key:
		KEY_LEFT:
			_frame = maxi(0, _frame - 1)
		KEY_RIGHT, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			if _frame == FRAMES.size() - 1:
				get_viewport().set_input_as_handled()
				GameState.return_to_start()
				return
			_frame += 1
		_:
			return
	get_viewport().set_input_as_handled()
	_illustration.texture = FRAMES[_frame]
