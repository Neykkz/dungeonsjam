extends CanvasLayer

const SettingsOverlay := preload("res://ui/settings_overlay.gd")

@onready var _overlay: SettingsOverlay = $SettingsOverlay

var _restart_requested := false


func _ready() -> void:
	$Buttons/Restart.pressed.connect(_ask_to_restart)
	$Buttons/Settings.pressed.connect(_show_settings)
	_overlay.closed.connect(_resume)
	_overlay.action_confirmed.connect(_confirm_action)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or not event.ctrl_pressed:
		return
	if event.physical_keycode != KEY_R and event.keycode != KEY_R:
		return
	if not get_tree().paused:
		get_viewport().set_input_as_handled()
		_ask_to_restart()


func _ask_to_restart() -> void:
	if get_tree().paused:
		return
	_restart_requested = true
	get_tree().paused = true
	_overlay.open_confirmation("Начать заново?\nТекущий забег будет сброшен.", "Перезапуск")


func _show_settings() -> void:
	if get_tree().paused:
		return
	_restart_requested = false
	get_tree().paused = true
	_overlay.open_settings(true)


func _resume() -> void:
	get_tree().paused = false


func _confirm_action() -> void:
	var tree := get_tree()
	if _restart_requested:
		if GameState.restart_run() != OK:
			push_error("Не удалось перезапустить игру.")
		tree.paused = false
	elif tree.change_scene_to_file("res://ui/main_menu.tscn") == OK:
		GameState.reset_progress()
		tree.paused = false
	else:
		_overlay.open_settings(true)
