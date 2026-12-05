class_name PainStunComponent
extends Node

## Переиспользуемое состояние боли/оглушения для любого моба.
## Останавливает движение, отключает отбрасывание и показывает боль:
## отдельная текстура, анимация "pain" или подсветка/сжатие текущего визуала.
## По умолчанию длится ровно 2.0 секунды.

const STUN_STARS := preload("res://components/stun_stars.gd")

signal stun_started(duration: float)
signal stun_finished

@export var suspend_knockback: bool = true
@export var immune_to_stun := false
@export var default_duration: float = 2.0
@export var pain_texture: Texture2D
@export var pain_animation: StringName = &"pain"
@export var pain_tint: Color = Color(1.0, 0.42, 0.42, 1.0)
@export var shake_strength: float = 0.06
@export var shake_speed: float = 16.0

var _active: bool = false
var _time_left: float = 0.0
var _elapsed: float = 0.0

var _visual: CanvasItem
var _sprite: Node
var _base_modulate: Color = Color.WHITE
var _base_scale: Vector2 = Vector2.ONE
var _scale_visual: bool = false
var _base_texture: Texture2D
var _base_animation: StringName = &""
var _base_frame: int = 0
var _used_texture: bool = false
var _used_animation: bool = false

var _knockback: KnockbackComponent
var _knockback_enabled: bool = true
var _used_ai_method: bool = false
var _health: HealthComponent
var _stars: STUN_STARS


func _ready() -> void:
	set_process(false)
	_health = _find_health_component()
	if _health != null and not _health.died.is_connected(_on_target_died):
		_health.died.connect(_on_target_died)


func apply_pain(
	duration: float = -1.0, _source: Node = null, bypass_stun_immunity := false, preserve_knockback := false
) -> bool:
	var actor := get_parent()
	if actor != null and actor.is_in_group(&"attack_control_immune"):
		return false
	if immune_to_stun and not bypass_stun_immunity:
		return false
	if _health != null and (_health.is_dead or _health.invulnerable):
		return false
	var applied_duration := default_duration if duration < 0.0 else maxf(duration, 0.0)
	if applied_duration <= 0.0:
		return false

	if _active:
		_time_left = applied_duration
		return true

	_active = true
	_elapsed = 0.0
	_time_left = applied_duration
	_resolve_visual()
	_apply_visual_start()
	_pause_ai(preserve_knockback)
	_show_stars()
	set_process(true)
	stun_started.emit(applied_duration)
	return true


func clear_pain() -> void:
	_finish()


func is_stunned() -> bool:
	return _active


func get_time_left() -> float:
	return _time_left


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	_time_left = maxf(0.0, _time_left - delta)
	_animate_pain()
	_update_stars()
	if _time_left <= 0.0:
		_finish()


func _resolve_visual() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var sprite := parent.get_node_or_null("Sprite2D")
	if sprite is Sprite2D or sprite is AnimatedSprite2D:
		_sprite = sprite
		_visual = sprite as CanvasItem
		_scale_visual = true
		return
	var animated := parent.get_node_or_null("AnimatedSprite2D")
	if animated is AnimatedSprite2D:
		_sprite = animated
		_visual = animated as CanvasItem
		_scale_visual = true
		return
	# Fallback: the parent itself is the visual. Never scale it - it may be a
	# CharacterBody2D whose transform drives collision and movement.
	_visual = parent as CanvasItem
	_scale_visual = false


func _apply_visual_start() -> void:
	if _visual == null:
		return
	_base_modulate = _visual.modulate
	var node_visual := _visual as Node2D
	if _scale_visual and node_visual != null:
		_base_scale = node_visual.scale

	if _sprite is AnimatedSprite2D:
		var animated := _sprite as AnimatedSprite2D
		_base_animation = animated.animation
		_base_frame = animated.frame
		if animated.sprite_frames != null and animated.sprite_frames.has_animation(pain_animation):
			animated.play(pain_animation)
			_used_animation = true
	elif _sprite is Sprite2D and pain_texture != null:
		var sprite := _sprite as Sprite2D
		_base_texture = sprite.texture
		sprite.texture = pain_texture
		_used_texture = true

	_visual.modulate = _base_modulate.lerp(pain_tint, 0.65)


func _animate_pain() -> void:
	if _visual == null or not is_instance_valid(_visual):
		return
	var node_visual := _visual as Node2D
	if _scale_visual and node_visual != null:
		var wobble := sin(_elapsed * shake_speed) * (1.0 - smoothstep(0.0, 0.32, _elapsed))
		node_visual.scale = _base_scale * Vector2(
			1.0 + wobble * shake_strength,
			1.0 - wobble * shake_strength
		)


func _exit_tree() -> void:
	if is_instance_valid(_stars):
		_stars.queue_free()


func _show_stars() -> void:
	var target := get_parent() as Node2D
	if target == null or not target.is_in_group("enemies"):
		return
	if not is_instance_valid(_stars):
		_stars = STUN_STARS.new()
		_stars.name = "StunStars"
		target.add_child(_stars)
	_stars.show()
	_update_stars()


func _update_stars() -> void:
	if not is_instance_valid(_stars):
		return
	var target := get_parent() as Node2D
	var anchor := Vector2(0.0, -18.0)
	if target.has_method("get_stun_anchor"):
		anchor = target.call("get_stun_anchor")
	elif _sprite is AnimatedSprite2D:
		var animated := _sprite as AnimatedSprite2D
		var frames := animated.sprite_frames
		var frame := frames.get_frame_texture(animated.animation, animated.frame) if frames != null else null
		if frame != null:
			var top := animated.offset.y - frame.get_height() * 0.5 if animated.centered else animated.offset.y
			anchor = Vector2(0.0, animated.position.y + top * absf(_base_scale.y) - 5.0)
	_stars.position = anchor
	_stars.update_orbit(_elapsed, _time_left)


func _pause_ai(preserve_knockback: bool) -> void:
	var parent := get_parent()
	if parent == null:
		return
	if parent.has_method("set_ai_paused"):
		parent.call("set_ai_paused", true)
		_used_ai_method = true
	if _has_property(parent, "velocity"):
		parent.set("velocity", Vector2.ZERO)
	if not suspend_knockback or preserve_knockback:
		return
	_knockback = KnockbackComponent.find_on(parent)
	if _knockback != null:
		_knockback_enabled = _knockback.enabled
		_knockback.enabled = false
		_knockback.reset()


func _restore_ai() -> void:
	var parent := get_parent()
	if parent == null:
		return
	if _used_ai_method and parent.has_method("set_ai_paused"):
		parent.call("set_ai_paused", false)
		_used_ai_method = false
	if _knockback != null and is_instance_valid(_knockback):
		_knockback.enabled = _knockback_enabled
	_knockback = null


func _restore_visual() -> void:
	if _visual == null or not is_instance_valid(_visual):
		return
	_visual.modulate = _base_modulate
	var node_visual := _visual as Node2D
	if _scale_visual and node_visual != null:
		node_visual.scale = _base_scale
	if _used_texture and _sprite is Sprite2D:
		(_sprite as Sprite2D).texture = _base_texture
		_used_texture = false
	if _used_animation and _sprite is AnimatedSprite2D:
		var animated := _sprite as AnimatedSprite2D
		if _base_animation != &"":
			animated.play(_base_animation)
			animated.frame = _base_frame
		else:
			animated.stop()
		_used_animation = false


func _finish() -> void:
	if not _active:
		return
	_active = false
	_time_left = 0.0
	set_process(false)
	if is_instance_valid(_stars):
		_stars.hide()
	_restore_visual()
	_restore_ai()
	stun_finished.emit()


func _on_target_died() -> void:
	_finish()


func _find_health_component() -> HealthComponent:
	return _find_health_in(get_parent())


func _find_health_in(root: Node) -> HealthComponent:
	if root == null:
		return null
	if root is HealthComponent:
		return root as HealthComponent
	var direct := root.get_node_or_null("HealthComponent")
	if direct is HealthComponent:
		return direct as HealthComponent
	for child in root.get_children():
		var nested := _find_health_in(child)
		if nested != null:
			return nested
	return null


func _has_property(object: Object, property_name: String) -> bool:
	if object == null:
		return false
	for property in object.get_property_list():
		if property.name == property_name:
			return true
	return false
