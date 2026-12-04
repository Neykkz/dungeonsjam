class_name HealthComponent
extends Node

## Универсальное здоровье для любого узла. Не зависит от родителя:
## достаточно добавить компонент ребёнком к сущности.

signal damaged(amount: float, health_left: float)
signal healed(amount: float, health_left: float)
signal health_changed(current_health: float, maximum_health: float)
signal died

@export var max_health: float = 100.0
@export var invulnerable: bool = false
## Если включено, владелец компонента удаляется после смерти.
@export var free_owner_on_death: bool = false

var health: float = 0.0
var is_dead: bool = false


func _ready() -> void:
	reset()


func reset(value: float = -1.0) -> void:
	max_health = maxf(max_health, 0.0)
	health = maxf(value, 0.0) if value >= 0.0 else max_health
	is_dead = health <= 0.0
	health_changed.emit(health, max_health)


func set_max_health(value: float, refill: bool = true) -> void:
	max_health = maxf(value, 0.0)
	if refill:
		reset()
	else:
		health = minf(health, max_health)
		health_changed.emit(health, max_health)


func take_damage(amount: float, _source: Node = null) -> void:
	if is_dead or invulnerable or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	GameAudio.play_cue(&"hit")
	damaged.emit(amount, health)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		_die()


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	health = minf(max_health, health + amount)
	healed.emit(amount, health)
	health_changed.emit(health, max_health)


func revive(value: float = -1.0) -> void:
	is_dead = false
	reset(value)


func get_health_ratio() -> float:
	if max_health <= 0.0:
		return 0.0
	return clampf(health / max_health, 0.0, 1.0)


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	died.emit()
	if free_owner_on_death:
		var owner_node := get_parent()
		if owner_node != null:
			owner_node.queue_free()
