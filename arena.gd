extends Node2D

const FLOOR := Rect2(16, 34, 288, 130)
const LEFT_DOOR := Rect2(56, 34, 24, 10)
const RIGHT_DOOR := Rect2(240, 34, 24, 10)
const SPEED := 100.0
const ATTACK_RANGE := 22.0

@onready var status: Label = $Status

var player := Vector2(160, 138)
var enemy := Vector2(160, 80)
var enemy_alive := true
var depth := 1
var attack_flash := 0.0


func _ready() -> void:
	update_status()


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	player += direction * SPEED * delta
	player = player.clamp(FLOOR.position + Vector2(4, 4), FLOOR.end - Vector2(4, 4))
	attack_flash = maxf(0.0, attack_flash - delta)

	if not enemy_alive:
		if LEFT_DOOR.has_point(player):
			enter_room(false)
		elif RIGHT_DOOR.has_point(player):
			enter_room(true)
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		attack_flash = 0.12
		if enemy_alive and player.distance_to(enemy) <= ATTACK_RANGE:
			enemy_alive = false
			update_status()


func enter_room(right: bool) -> void:
	depth += 1
	player = Vector2(160, 138)
	enemy = Vector2(224, 72) if right else Vector2(96, 72)
	$DungeonRoom.route = 2 if right else 1
	enemy_alive = true
	update_status()


func update_status() -> void:
	$DungeonRoom.cleared = not enemy_alive
	$DungeonRoom.queue_redraw()
	var instruction := "Arrows: move   Space: attack" if enemy_alive else "Cleared   Choose a door: left or right"
	status.text = "Room %d    |    %s" % [depth, instruction]


func _draw() -> void:
	if enemy_alive:
		draw_rect(Rect2(enemy.round() - Vector2(5, 5), Vector2(10, 10)), Color("#f06b75"))
	if attack_flash > 0.0:
		draw_circle(player.round(), ATTACK_RANGE, Color("#e9cf91"), false, 1.0)
	draw_rect(Rect2(player.round() - Vector2(4, 4), Vector2(8, 8)), Color("#f8e7bb"))
