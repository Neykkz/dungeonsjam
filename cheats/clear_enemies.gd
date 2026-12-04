extends Node

const D20_COMMAND := preload("res://cheats/force_d20.gd")


func _ready() -> void:
	add_child(D20_COMMAND.new())


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode != KEY_QUOTELEFT and event.keycode != KEY_QUOTELEFT and event.unicode not in [0x0401, 0x0451]:
		return
	get_viewport().set_input_as_handled()
	_clear_enemies()


func _clear_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion():
			continue
		var health := enemy.get_node_or_null("HealthComponent") as HealthComponent
		if health == null or health.is_dead:
			continue
		health.invulnerable = false
		health.take_damage(health.health)
	for node in get_tree().get_nodes_in_group("encounter"):
		if node is Mimic:
			node.queue_free()
