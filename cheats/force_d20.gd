extends Node

const DIGIT_WINDOW := 1.0
const WEAPON_CODES: Array[StringName] = [
	&"wooden_sword", &"shield", &"worm_whip", &"frying_pan", &"baguette_spear",
	&"pizza", &"guitar", &"violin", &"fork_staff", &"dynamite",
	&"excalibur", &"wooden_sword", &"shield", &"worm_whip", &"frying_pan",
	&"baguette_spear", &"dynamite", &"violin", &"fork_staff", &"excalibur",
]

var _first_digit := 0
var _digit_timer: Timer


func _ready() -> void:
	_digit_timer = Timer.new()
	_digit_timer.one_shot = true
	_digit_timer.wait_time = DIGIT_WINDOW
	_digit_timer.timeout.connect(_commit_first_digit)
	add_child(_digit_timer)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	var digit := _read_digit(event)
	if digit < 0:
		return
	get_viewport().set_input_as_handled()
	if _first_digit != 0:
		var roll := _first_digit * 10 + digit
		_first_digit = 0
		_digit_timer.stop()
		_equip_code(roll)
	elif digit in [1, 2]:
		_first_digit = digit
		_digit_timer.start()
	elif digit > 0:
		_equip_code(digit)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_first_digit = 0
		if is_instance_valid(_digit_timer):
			_digit_timer.stop()


func _read_digit(event: InputEventKey) -> int:
	var key: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key >= KEY_0 and key <= KEY_9:
		return key - KEY_0
	if key >= KEY_KP_0 and key <= KEY_KP_9:
		return key - KEY_KP_0
	return -1


func _commit_first_digit() -> void:
	var roll := _first_digit
	_first_digit = 0
	_equip_code(roll)


func _equip_code(code: int) -> void:
	if code < 1 or code > WEAPON_CODES.size():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null or player.get("hp") <= 0:
		return
	var holder := player.get_node_or_null("WeaponHolder") as WeaponHolder
	if holder == null:
		return

	var weapon_id := WEAPON_CODES[code - 1]
	if holder.get_weapon_data(weapon_id) != null:
		GameState.unlock_weapon(weapon_id)
		GameState.equip_weapon(weapon_id)
