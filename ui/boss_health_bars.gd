extends Control

const FONT := preload("res://ui/readable_font.tres")
const BAR_WIDTH := 330.0
const ROW_HEIGHT := 42.0

var _titles: Array[String] = []
var _ratios: Array[float] = []


func _process(_delta: float) -> void:
	var titles: Array[String] = []
	var ratios: Array[float] = []
	for node in get_tree().get_nodes_in_group(&"boss_hud"):
		var boss := node as Node2D
		if boss == null or not boss.is_visible_in_tree() or boss.is_queued_for_deletion():
			continue
		var health := boss.get_node("HealthComponent") as HealthComponent
		if health.is_dead:
			continue
		titles.append(boss.get_meta(&"boss_title", boss.name))
		ratios.append(health.get_health_ratio())
	if titles != _titles or ratios != _ratios:
		_titles = titles
		_ratios = ratios
		queue_redraw()


func _draw() -> void:
	for index in _titles.size():
		var width := minf(BAR_WIDTH, size.x - 48.0)
		var y := size.y - 68.0 - (_titles.size() - index - 1) * ROW_HEIGHT
		var bar := Rect2(roundf((size.x - width) * 0.5), roundf(y), width, 15.0)
		draw_string_outline(FONT, bar.position - Vector2(0, 6), _titles[index], HORIZONTAL_ALIGNMENT_CENTER, width, 17, 3, Color("#170e19"))
		draw_string(FONT, bar.position - Vector2(0, 6), _titles[index], HORIZONTAL_ALIGNMENT_CENTER, width, 17, Color("#ffe2af"))
		draw_rect(bar.grow(3), Color("#170e19"))
		draw_rect(bar, Color("#4b2437"))
		var fill_width := roundf(bar.size.x * _ratios[index])
		if fill_width > 0.0:
			draw_rect(Rect2(bar.position, Vector2(fill_width, bar.size.y)), Color("#ef534d"))
			draw_rect(Rect2(bar.position, Vector2(fill_width, 3)), Color("#ff8774"))
