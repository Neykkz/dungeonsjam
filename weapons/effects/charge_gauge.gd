extends RefCounted


static func draw_fill(canvas: CanvasItem, bar_position: Vector2, ratio: float) -> void:
	canvas.draw_rect(Rect2(bar_position, Vector2(20, 4)), Color(0.05, 0.04, 0.08, 0.85))
	canvas.draw_rect(
		Rect2(bar_position + Vector2.ONE, Vector2(18.0 * ratio, 2)),
		Color(1.0, 0.55 + ratio * 0.35, 0.18)
	)
