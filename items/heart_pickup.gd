extends Area2D

var _collected := false
var _lift := 0.0:
	set(value):
		_lift = value
		queue_redraw()

const HEART_PIXELS := [
	" .::.::. ",
	".+++++++.",
	".+++++++.",
	" .+++++. ",
	"  .+++.  ",
	"   .+.   ",
	"    .    ",
]
const HEART_OUTLINE := Color("#59283c")
const HEART_FILL := Color("#cc4c61")
const HEART_HIGHLIGHT := Color("#e98282")


func _ready() -> void:
	body_entered.connect(_collect)


func start_drop(_direction: Vector2 = Vector2.ZERO) -> void:
	var hop := create_tween().set_trans(Tween.TRANS_QUAD)
	hop.tween_property(self, "_lift", 8.0, 0.13).set_ease(Tween.EASE_OUT)
	hop.tween_property(self, "_lift", 0.0, 0.17).set_ease(Tween.EASE_IN)


func _collect(body: Node2D) -> void:
	if _collected or not body.is_in_group("player") or not body.has_method("heal"):
		return
	if body.call("heal", 1):
		_collected = true
		GameAudio.play_cue(&"pickup")
		queue_free()


func _draw() -> void:
	draw_set_transform(Vector2(0, 3), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 5.0, Color("#16102599"))
	draw_set_transform(Vector2(-4, -7 - roundf(_lift)))
	for y in HEART_PIXELS.size():
		var row: String = HEART_PIXELS[y]
		for x in row.length():
			match row[x]:
				".": draw_rect(Rect2(x, y, 1, 1), HEART_OUTLINE)
				"+": draw_rect(Rect2(x, y, 1, 1), HEART_FILL)
				":": draw_rect(Rect2(x, y, 1, 1), HEART_HIGHLIGHT)
