class_name WebThread
extends Area2D

const THREAD_WIDTH := 3.5
const PREVIEW_COLOR := Color("#f5cf71")
const WEB_COLOR := Color("#e9e0c5")
const STRIKE_COLOR := Color("#ff6650")

var _line_start := Vector2.ZERO
var _line_end := Vector2.ZERO
var _slow_duration := 0.0
var _active := false
var _is_barrier := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func preview_barrier(bounds: Rect2, hero_position: Vector2, spider_position: Vector2, distance: float) -> void:
	var toward_spider := spider_position - hero_position
	var axis := 0 if absf(toward_spider.x) >= absf(toward_spider.y) else 1
	var side := -1.0 if toward_spider[axis] < 0.0 else 1.0
	var edge_margin := distance * 0.4
	var low := bounds.position[axis] + edge_margin
	var high := bounds.end[axis] - edge_margin
	var coordinate := hero_position[axis] + side * distance
	if coordinate < low or coordinate > high:
		coordinate = hero_position[axis] - side * distance
	coordinate = clampf(coordinate, low, high)
	var start := bounds.position
	var finish := bounds.end
	start[axis] = coordinate
	finish[axis] = coordinate
	_line_start = to_local(start)
	_line_end = to_local(finish)
	_is_barrier = true
	queue_redraw()


func preview_strike(endpoint: Vector2) -> void:
	_line_end = to_local(endpoint)
	queue_redraw()


func activate_barrier(slow_duration: float, lifetime: float) -> void:
	_slow_duration = slow_duration
	var span := _line_end - _line_start
	var shape := RectangleShape2D.new()
	shape.size = Vector2(span.length(), THREAD_WIDTH)
	var collider := CollisionShape2D.new()
	collider.position = _line_start + span * 0.5
	collider.rotation = span.angle()
	collider.shape = shape
	add_child(collider)
	set_deferred(&"monitoring", true)
	_show_active(lifetime)


func flash_strike() -> void:
	_show_active(0.22)


func _show_active(lifetime: float) -> void:
	_active = true
	queue_redraw()
	var expire := create_tween()
	expire.tween_interval(lifetime)
	expire.tween_callback(queue_free)


func _on_body_entered(body: Node2D) -> void:
	if not is_queued_for_deletion() and body.is_in_group(&"player") and body.has_method("apply_web_slow"):
		body.apply_web_slow(_slow_duration)


func _draw() -> void:
	if _is_barrier:
		if _active:
			draw_line(_line_start, _line_end, Color("#433849"), THREAD_WIDTH)
			draw_line(_line_start, _line_end, WEB_COLOR, 1.6)
		else:
			draw_dashed_line(_line_start, _line_end, PREVIEW_COLOR, 1.4, 5.0)
		return

	var tint := STRIKE_COLOR if _active else PREVIEW_COLOR
	draw_line(Vector2.ZERO, _line_end, Color(tint, 0.28), 4.0)
	draw_dashed_line(Vector2.ZERO, _line_end, tint, 1.2, 4.0)
	var tip := _line_end * 0.94
	var aim := _line_end.normalized()
	for side in [-1.0, 1.0]:
		draw_line(tip, tip - aim * 7.0 + aim.orthogonal() * side * 3.0, tint, 1.2)
