extends WeaponPickup

const BLADE := preload("res://weapons/excalibur/clean_blade.tres")

const CRATER := preload("res://interactables/excalibur_crater.gd")
const BLADE_SCALE := 0.14
const EMBEDDED_Y := 3.0
const BURIED_BLADE_PIXELS := 85.0
const PULL_SHAKE_STRENGTH: Array[float] = [0.50, 0.75, 1.0]

@onready var shake: ScreenShakeComponent = $ScreenShakeComponent

var _pull_attempts := 0


func _refresh_visual() -> void:
	sprite.texture = BLADE
	sprite.scale = Vector2.ONE * BLADE_SCALE
	sprite.region_enabled = true
	_set_blade_crop(BURIED_BLADE_PIXELS)
	sprite.position = Vector2(0, EMBEDDED_Y)
	sprite.rotation = PI
	prompt.text = KeyBindings.format_hint("[E] Потянуть меч")


func _set_blade_crop(pixels: float) -> void:
	var visible_blade := Rect2(Vector2.ZERO, BLADE.get_size())
	# The sprite is upside down, so the top of the texture is buried.
	visible_blade.position.y += pixels
	visible_blade.size.y -= pixels
	sprite.region_rect = visible_blade
	sprite.offset.y = pixels * 0.5


func _pick_up() -> void:
	if not _can_pickup or not is_instance_valid(_player_in_range):
		return
	var puller := _player_in_range
	_can_pickup = false
	prompt.hide()
	_pull_attempts += 1
	var shake_scale := PULL_SHAKE_STRENGTH[mini(_pull_attempts, PULL_SHAKE_STRENGTH.size()) - 1]
	shake.shake(shake.default_strength * shake_scale)
	if _pull_attempts < 3:
		await _try_to_loosen()
		_can_pickup = true
		_update_prompt()
		return
	var pull := create_tween()
	pull.tween_property(sprite, "position:y", -14.0, 0.12).set_ease(Tween.EASE_IN)
	pull.parallel().tween_method(_set_blade_crop, BURIED_BLADE_PIXELS, 0.0, 0.12).set_ease(Tween.EASE_IN)
	pull.tween_callback(_lift_stone)
	pull.tween_property(sprite, "position:y", -26.0, 0.18).set_ease(Tween.EASE_OUT)
	await pull.finished
	if is_instance_valid(puller) and puller.get("hp") > 0:
		_can_pickup = true
		_player_in_range = puller
		super._pick_up()


func _try_to_loosen() -> void:
	var loosening := _pull_attempts == 2
	var tug := create_tween().set_trans(Tween.TRANS_SINE)
	if loosening:
		GameAudio.play_cue(&"loot_land")
		tug.tween_property(sprite, "position:y", EMBEDDED_Y - 1.0, 0.08)
		tug.parallel().tween_property(sprite, "rotation", PI + 0.13, 0.08)
		tug.tween_property(sprite, "rotation", PI - 0.09, 0.10)
		tug.tween_property(sprite, "rotation", PI, 0.12)
		tug.parallel().tween_property(sprite, "position:y", EMBEDDED_Y, 0.12)
	else:
		tug.tween_property(sprite, "scale:y", 0.146, 0.09)
		tug.tween_property(sprite, "scale:y", BLADE_SCALE, 0.11)
	await tug.finished
	prompt.text = KeyBindings.format_hint("Камень шатается… [E] Рвануть" if loosening else "Не поддаётся… [E] Ещё раз")


func _lift_stone() -> void:
	var crater := CRATER.new()
	crater.name = "ExcaliburCrater"
	crater.position = position
	get_parent().add_child(crater)
	sprite.region_enabled = false
	sprite.offset = Vector2.ZERO
	sprite.texture = weapon_data.texture
	modulate = Color(1.35, 1.15, 0.84)
	GameAudio.play_cue(&"loot_land")
	queue_redraw()


func _draw() -> void:
	if sprite != null and sprite.texture == BLADE:
		var rim := PackedVector2Array([
			Vector2(-8, 2), Vector2(-5, -2), Vector2(3, -1), Vector2(8, 2),
			Vector2(6, 5), Vector2(-5, 5),
		])
		draw_colored_polygon(rim, Color("#4e4567"))
		draw_line(Vector2(-6, 1), Vector2(-13, -1), Color("#29223c"), 1.2)
		draw_line(Vector2(6, 2), Vector2(12, 0), Color("#29223c"), 1.2)
		draw_rect(Rect2(8, 4, 2, 1), Color("#8d7ba3"))
