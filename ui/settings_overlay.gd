extends Control

signal closed
signal action_confirmed

@onready var _settings: VBoxContainer = %Settings
@onready var _confirmation: VBoxContainer = %Confirmation
@onready var _music: CheckButton = %Music
@onready var _effects: CheckButton = %Effects

var _return_to_settings := false


func _ready() -> void:
	%Close.pressed.connect(_close)
	%Minimize.pressed.connect(_close)
	%Continue.pressed.connect(_close)
	%ExitRun.pressed.connect(_confirm_exit)
	%Confirm.pressed.connect(_confirm)
	%Cancel.pressed.connect(_cancel_confirmation)
	_music.toggled.connect(_set_music)
	_effects.toggled.connect(_set_effects)


func open_settings(in_game: bool) -> void:
	%ExitRun.visible = in_game
	%Continue.text = "Продолжить" if in_game else "Назад"
	_music.set_pressed_no_signal(GameAudio.is_audio_enabled(GameAudio.MUSIC_BUS))
	_effects.set_pressed_no_signal(GameAudio.is_audio_enabled(GameAudio.SFX_BUS))
	_show_settings()


func open_confirmation(message: String, confirm_text: String, back_to_settings: bool = false) -> void:
	_return_to_settings = back_to_settings
	%Message.text = message
	%Confirm.text = confirm_text
	_settings.hide()
	_confirmation.show()
	show()
	%Cancel.grab_focus()


func _show_settings() -> void:
	_confirmation.hide()
	_settings.show()
	show()
	_music.grab_focus()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _confirmation.visible:
		_cancel_confirmation()
	else:
		_close()


func _close() -> void:
	hide()
	closed.emit()


func _confirm() -> void:
	hide()
	action_confirmed.emit()


func _cancel_confirmation() -> void:
	if _return_to_settings:
		_show_settings()
		%ExitRun.grab_focus()
	else:
		_close()


func _confirm_exit() -> void:
	open_confirmation("Выйти на главный экран?\nТекущий забег будет сброшен.", "Выйти", true)


func _set_music(enabled: bool) -> void:
	GameAudio.set_audio_enabled(GameAudio.MUSIC_BUS, enabled)


func _set_effects(enabled: bool) -> void:
	GameAudio.set_audio_enabled(GameAudio.SFX_BUS, enabled)
