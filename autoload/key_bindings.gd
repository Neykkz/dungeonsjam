extends Node

## Переназначаемое управление. Autoload: хранит раскладку, применяет её к InputMap
## и сохраняет в user://controls.cfg. Клавиши хранятся как физические коды,
## поэтому управление не зависит от языка раскладки.

signal bindings_changed

const SETTINGS_PATH := "user://controls.cfg"
const SLOTS := 2
## Порядок строк в настройках.
const ACTIONS: Array[StringName] = [
	&"move_up", &"move_down", &"move_left", &"move_right",
	&"attack", &"interact", &"use_potion",
	&"skill_first", &"skill_second", &"skill_third",
]
const TITLES := {
	&"move_up": "Вверх",
	&"move_down": "Вниз",
	&"move_left": "Влево",
	&"move_right": "Вправо",
	&"attack": "Атака",
	&"interact": "Действие",
	&"use_potion": "Зелье",
	&"skill_first": "Рывок",
	&"skill_second": "Щит",
	&"skill_third": "Ярость",
}
const DEFAULTS := {
	&"move_up": [KEY_UP, KEY_W],
	&"move_down": [KEY_DOWN, KEY_S],
	&"move_left": [KEY_LEFT, KEY_A],
	&"move_right": [KEY_RIGHT, KEY_D],
	&"attack": [KEY_SPACE, KEY_NONE],
	&"interact": [KEY_E, KEY_NONE],
	&"use_potion": [KEY_Q, KEY_NONE],
	&"skill_first": [KEY_F, KEY_NONE],
	&"skill_second": [KEY_G, KEY_NONE],
	&"skill_third": [KEY_H, KEY_NONE],
}
const MOVE_ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right"]
const MOVE_PRESETS := {
	&"arrows": [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT],
	&"wasd": [KEY_W, KEY_S, KEY_A, KEY_D],
}
## Клавиши, которые нельзя назначить: они заняты меню.
const RESERVED: Array[Key] = [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_QUOTELEFT]
const KEY_NAMES := {
	KEY_SPACE: "Пробел",
	KEY_UP: "↑",
	KEY_DOWN: "↓",
	KEY_LEFT: "←",
	KEY_RIGHT: "→",
	KEY_SHIFT: "Shift",
	KEY_CTRL: "Ctrl",
	KEY_ALT: "Alt",
	KEY_TAB: "Tab",
	KEY_BACKSPACE: "Backspace",
	KEY_CAPSLOCK: "Caps",
}
## Подсказки в тексте: "[E] Открыть" показывает текущую клавишу действия.
const HINT_TOKENS := {"[E]": &"interact", "[Q]": &"use_potion"}
const HINT_META := &"key_hint_template"

## action -> Array[Key] из SLOTS элементов (KEY_NONE — пустой слот).
var _bindings: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_reset_to_defaults()
	_load()
	_apply()
	get_tree().node_added.connect(_on_node_added)


func get_key(action: StringName, slot: int) -> Key:
	var keys: Array = _bindings.get(action, [])
	return keys[slot] if slot < keys.size() else KEY_NONE


func key_name(code: Key) -> String:
	if code == KEY_NONE:
		return "—"
	return KEY_NAMES.get(code, OS.get_keycode_string(code))


## Первая назначенная клавиша действия, например "E".
func primary_name(action: StringName) -> String:
	for slot in SLOTS:
		var code := get_key(action, slot)
		if code != KEY_NONE:
			return key_name(code)
	return "—"


## Назначает клавишу. Если она уже занята, клавиши меняются местами.
func bind(action: StringName, slot: int, code: Key) -> void:
	if not _bindings.has(action) or slot < 0 or slot >= SLOTS or code in RESERVED:
		return
	var previous := get_key(action, slot)
	if code != KEY_NONE:
		for other: StringName in ACTIONS:
			for other_slot in SLOTS:
				if (other != action or other_slot != slot) and get_key(other, other_slot) == code:
					_bindings[other][other_slot] = previous
	_bindings[action][slot] = code
	_commit()


func clear(action: StringName, slot: int) -> void:
	if _bindings.has(action) and slot >= 0 and slot < SLOTS:
		_bindings[action][slot] = KEY_NONE
		_commit()


## Ходьба целиком на стрелках, WASD или (&"both") на обоих наборах.
func apply_move_preset(preset: StringName) -> void:
	for index in MOVE_ACTIONS.size():
		var action := MOVE_ACTIONS[index]
		if preset == &"both":
			_bindings[action] = DEFAULTS[action].duplicate()
		else:
			_bindings[action] = [MOVE_PRESETS[preset][index], KEY_NONE]
	# Освобождаем эти клавиши у остальных действий.
	for action: StringName in ACTIONS:
		if action in MOVE_ACTIONS:
			continue
		for slot in SLOTS:
			for move_action in MOVE_ACTIONS:
				if get_key(action, slot) != KEY_NONE and get_key(action, slot) in _bindings[move_action]:
					_bindings[action][slot] = KEY_NONE
	_commit()


func reset_to_defaults() -> void:
	_reset_to_defaults()
	_commit()


func is_reserved(code: Key) -> bool:
	return code in RESERVED


## Заменяет "[E]"/"[Q]" в тексте на актуальные клавиши.
func format_hint(text: String) -> String:
	var result := text
	var values: Array[String] = []
	var index := 0
	for token: String in HINT_TOKENS:
		if result.contains(token):
			result = result.replace(token, char(0xE000 + index))
		values.append("[%s]" % primary_name(HINT_TOKENS[token]))
		index += 1
	for value_index in values.size():
		result = result.replace(char(0xE000 + value_index), values[value_index])
	return result


## Задаёт текст с подсказкой клавиш и обновляет его при переназначении.
func set_hint_text(label: Label, text: String) -> void:
	label.set_meta(HINT_META, text)
	label.add_to_group(&"key_hint_labels")
	label.text = format_hint(text)


func _reset_to_defaults() -> void:
	_bindings.clear()
	for action: StringName in ACTIONS:
		_bindings[action] = DEFAULTS[action].duplicate()


func _commit() -> void:
	_apply()
	_save()
	_refresh_hint_labels()
	bindings_changed.emit()


func _apply() -> void:
	for action: StringName in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.5)
		InputMap.action_erase_events(action)
		for code: int in _bindings[action]:
			if code == KEY_NONE:
				continue
			var event := InputEventKey.new()
			event.physical_keycode = code
			InputMap.action_add_event(action, event)


func _load() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	for action: StringName in ACTIONS:
		var saved: Variant = config.get_value("keys", String(action), null)
		if not saved is Array or (saved as Array).size() != SLOTS:
			continue
		var keys: Array = []
		for code: Variant in saved:
			keys.append(int(code) if (code is int or code is float) else KEY_NONE)
		_bindings[action] = keys


func _save() -> void:
	var config := ConfigFile.new()
	for action: StringName in ACTIONS:
		config.set_value("keys", String(action), _bindings[action])
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_error("Не удалось сохранить управление: %s" % error_string(error))


func _on_node_added(node: Node) -> void:
	var label := node as Label
	if label == null or label.has_meta(HINT_META):
		return
	for token: String in HINT_TOKENS:
		if label.text.contains(token):
			label.set_meta(HINT_META, label.text)
			label.add_to_group(&"key_hint_labels")
			label.text = format_hint(label.text)
			return


func _refresh_hint_labels() -> void:
	for node in get_tree().get_nodes_in_group(&"key_hint_labels"):
		var label := node as Label
		if label != null and label.has_meta(HINT_META):
			label.text = format_hint(label.get_meta(HINT_META))
