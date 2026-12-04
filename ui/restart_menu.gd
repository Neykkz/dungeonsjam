extends CanvasLayer

@onready var _confirmation: ConfirmationDialog = $Confirmation

var _was_paused := false


func _ready() -> void:
	_confirmation.canceled.connect(_cancel)
	_confirmation.confirmed.connect(_restart)


func _input(event: InputEvent) -> void:
	if GameState.death_sequence_playing:
		return
	if not event is InputEventKey or not event.pressed or event.echo or not event.ctrl_pressed:
		return
	if event.physical_keycode != KEY_R and event.keycode != KEY_R:
		return
	get_viewport().set_input_as_handled()
	if not _confirmation.visible:
		_ask_to_restart()


func _ask_to_restart() -> void:
	_was_paused = get_tree().paused
	get_tree().paused = true
	_confirmation.popup_centered()
	_confirmation.get_cancel_button().grab_focus()


func _cancel() -> void:
	get_tree().paused = _was_paused


func _restart() -> void:
	var tree := get_tree()
	tree.paused = false
	if GameState.restart_run() != OK:
		tree.paused = _was_paused
		push_error("Не удалось перезапустить игру.")
