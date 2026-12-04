extends RefCounted

const FRONT_HELMET_SOURCE := Rect2(80, 62, 96, 57)


static func draw_front(canvas: CanvasItem, helmet: Rect2, red_eyes: int, opacity: float) -> void:
	if red_eyes >= 1:
		draw_eye(canvas, helmet.position + helmet.size * Vector2(0.36, 0.70), opacity)
	if red_eyes >= 2:
		draw_eye(canvas, helmet.position + helmet.size * Vector2(0.60, 0.70), opacity)


static func draw_profile(canvas: CanvasItem, helmet: Rect2, red_eyes: int, mirror: float, opacity: float) -> void:
	var visible_eye := 1 if mirror > 0.0 else 2
	if red_eyes >= visible_eye:
		draw_eye(canvas, helmet.position + helmet.size * Vector2(0.61, 0.76), opacity)


static func draw_eye(canvas: CanvasItem, center: Vector2, opacity: float) -> void:
	canvas.draw_rect(Rect2(center - Vector2(0.8, 0.85), Vector2(1.6, 1.7)), Color(0.58, 0.01, 0.05, opacity))
	canvas.draw_rect(Rect2(center - Vector2(0.43, 0.59), Vector2(0.86, 1.18)), Color(1.0, 0.19, 0.24, opacity))
