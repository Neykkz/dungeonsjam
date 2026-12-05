extends Control

const ScreenFade := preload("res://ui/screen_fade.gd")

@export var frames: Array[Texture2D] = [
	preload("res://assets/ui/bazar/bazar.png"),
	preload("res://assets/ui/bazar/bazar_scene_2.png"),
	preload("res://assets/ui/bazar/bazar_scene_3.png"),
	preload("res://assets/ui/bazar/bazar_scene_4.png"),
	preload("res://assets/ui/bazar/bazar_scene_5.png"),
	preload("res://assets/ui/bazar/bazar_fallen_5.png"),
]
@export var restart_after_comic := false

@onready var _illustration: TextureRect = $Illustration
@onready var _controls: Label = $Controls
@onready var _navigation_hint := _controls.text
var _frame := 0
var _transitioning := false


func _ready() -> void:
	_show_frame()
	if not restart_after_comic:
		_transitioning = true
		await ScreenFade.from_black(self)
		_transitioning = false


func _input(event: InputEvent) -> void:
	if _transitioning:
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	match key:
		KEY_LEFT:
			_frame = maxi(0, _frame - 1)
		KEY_RIGHT, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			if _frame == frames.size() - 1:
				get_viewport().set_input_as_handled()
				if restart_after_comic:
					GameState.restart_run()
				else:
					_leave_prologue()
				return
			_frame += 1
		_:
			return
	get_viewport().set_input_as_handled()
	_show_frame()


func _leave_prologue() -> void:
	_transitioning = true
	var curtain := await ScreenFade.to_black(self)
	if GameState.return_to_start() != OK:
		curtain.queue_free()
		_transitioning = false


func _show_frame() -> void:
	_illustration.texture = frames[_frame]
	_controls.text = (
		"← Назад     ·     Пробел / Enter / → Новая игра"
		if restart_after_comic and _frame == frames.size() - 1 else _navigation_hint
	)
