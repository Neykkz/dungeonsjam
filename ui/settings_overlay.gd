extends Control

signal closed
signal action_confirmed

const HINT_DEFAULT := "Нажмите на клавишу, чтобы переназначить её."
const HINT_CAPTURE := "Нажмите новую клавишу · Esc — отмена · Backspace — очистить"
const HINT_RESERVED := "Эта клавиша занята меню — выберите другую."
const HINT_COLOR := Color(0.79, 0.74, 0.85)
const CAPTURE_COLOR := Color(1.0, 0.89, 0.66)
const ROW_FONT_SIZE := 15

@onready var _settings: VBoxContainer = %Settings
@onready var _controls: VBoxContainer = %Controls
@onready var _confirmation: VBoxContainer = %Confirmation
@onready var _music: CheckButton = %Music
@onready var _effects: CheckButton = %Effects
@onready var _rows: GridContainer = %Rows
@onready var _controls_hint: Label = %ControlsHint

var _return_to_settings := false
## action -> Array[Button] по слотам.
var _key_buttons: Dictionary = {}
var _capture_action: StringName = &""
var _capture_slot := -1


func _ready() -> void:
	%Close.pressed.connect(_close)
	%Minimize.pressed.connect(_close)
	%Continue.pressed.connect(_close)
	%ExitRun.pressed.connect(_confirm_exit)
	%Confirm.pressed.connect(_confirm)
	%Cancel.pressed.connect(_cancel_confirmation)
	%ControlsButton.pressed.connect(_show_controls)
	%ControlsClose.pressed.connect(_back_from_controls)
	%ControlsDone.pressed.connect(_back_from_controls)
	%ResetControls.pressed.connect(_reset_controls)
	%PresetArrows.pressed.connect(_apply_move_preset.bind(&"arrows"))
	%PresetWasd.pressed.connect(_apply_move_preset.bind(&"wasd"))
	%PresetBoth.pressed.connect(_apply_move_preset.bind(&"both"))
	_music.toggled.connect(_set_music)
	_effects.toggled.connect(_set_effects)
	%Cheats.toggled.connect(_set_cheats)
	_build_rows()
	KeyBindings.bindings_changed.connect(_refresh_rows)


func open_settings(in_game: bool) -> void:
	%ExitRun.visible = in_game
	%Continue.text = "Продолжить" if in_game else "Назад"
	_music.set_pressed_no_signal(GameAudio.is_audio_enabled(GameAudio.MUSIC_BUS))
	_effects.set_pressed_no_signal(GameAudio.is_audio_enabled(GameAudio.SFX_BUS))
	%Cheats.set_pressed_no_signal(GameState.are_cheats_enabled())
	%CheatsHint.visible = GameState.are_cheats_enabled()
	_show_settings()


func open_confirmation(message: String, confirm_text: String, back_to_settings: bool = false) -> void:
	_return_to_settings = back_to_settings
	%Message.text = message
	%Confirm.text = confirm_text
	_stop_capture()
	_settings.hide()
	_controls.hide()
	_confirmation.show()
	show()
	%Cancel.grab_focus()


func _show_settings() -> void:
	_stop_capture()
	_confirmation.hide()
	_controls.hide()
	_settings.show()
	show()
	_music.grab_focus()


func _show_controls() -> void:
	_refresh_rows()
	_settings.hide()
	_confirmation.hide()
	_controls.show()
	(_key_buttons[KeyBindings.ACTIONS[0]][0] as Button).grab_focus()


func _back_from_controls() -> void:
	_show_settings()
	%ControlsButton.grab_focus()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _capture_slot >= 0:
		_handle_capture(event)
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _confirmation.visible:
		_cancel_confirmation()
	elif _controls.visible:
		_back_from_controls()
	else:
		_close()


func _handle_capture(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null:
		# Клик мышью мимо — отменяем ожидание, но сам клик пропускаем дальше.
		if event is InputEventMouseButton and event.pressed:
			_stop_capture()
		return
	get_viewport().set_input_as_handled()
	if not key.pressed or key.echo:
		return
	var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	var button := _key_buttons[_capture_action][_capture_slot] as Button
	if code == KEY_ESCAPE:
		_stop_capture()
	elif code == KEY_BACKSPACE or code == KEY_DELETE:
		KeyBindings.clear(_capture_action, _capture_slot)
		_stop_capture()
	elif KeyBindings.is_reserved(code):
		_set_hint(HINT_RESERVED, CAPTURE_COLOR)
		return
	else:
		KeyBindings.bind(_capture_action, _capture_slot, code)
		_stop_capture()
	button.grab_focus()


func _build_rows() -> void:
	for header in ["Действие", "Основная", "Доп."]:
		var label := Label.new()
		label.text = header
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", HINT_COLOR)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if header == "Действие" else HORIZONTAL_ALIGNMENT_CENTER
		_rows.add_child(label)
	for action: StringName in KeyBindings.ACTIONS:
		var title := Label.new()
		title.text = KeyBindings.TITLES[action]
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
		_rows.add_child(title)
		var buttons: Array[Button] = []
		for slot in KeyBindings.SLOTS:
			var button := Button.new()
			button.custom_minimum_size = Vector2(124, 36)
			button.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
			button.clip_text = true
			button.pressed.connect(_start_capture.bind(action, slot))
			_rows.add_child(button)
			buttons.append(button)
		_key_buttons[action] = buttons
	_refresh_rows()


func _refresh_rows() -> void:
	for action: StringName in _key_buttons:
		for slot in KeyBindings.SLOTS:
			var button := _key_buttons[action][slot] as Button
			var waiting := action == _capture_action and slot == _capture_slot
			button.text = "…" if waiting else KeyBindings.key_name(KeyBindings.get_key(action, slot))
			button.add_theme_color_override("font_color", CAPTURE_COLOR if waiting else Color(0.95, 0.88, 1))


func _start_capture(action: StringName, slot: int) -> void:
	_capture_action = action
	_capture_slot = slot
	_set_hint(HINT_CAPTURE, CAPTURE_COLOR)
	_refresh_rows()


func _stop_capture() -> void:
	if _capture_slot < 0:
		return
	_capture_action = &""
	_capture_slot = -1
	_set_hint(HINT_DEFAULT, HINT_COLOR)
	_refresh_rows()


func _set_hint(text: String, color: Color) -> void:
	_controls_hint.text = text
	_controls_hint.add_theme_color_override("font_color", color)


func _apply_move_preset(preset: StringName) -> void:
	_stop_capture()
	KeyBindings.apply_move_preset(preset)


func _reset_controls() -> void:
	_stop_capture()
	KeyBindings.reset_to_defaults()


func _close() -> void:
	_stop_capture()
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


func _set_cheats(enabled: bool) -> void:
	GameState.set_cheats_enabled(enabled)
	%CheatsHint.visible = enabled
