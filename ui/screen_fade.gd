extends CanvasLayer

const DURATION := 0.5


static func to_black(parent: Node) -> CanvasLayer:
	return await _animate(parent, 0.0, 1.0)


static func from_black(parent: Node) -> void:
	var layer := await _animate(parent, 1.0, 0.0)
	layer.queue_free()


static func _animate(parent: Node, from: float, to: float) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "ScreenFade"
	layer.layer = 50
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)

	var color := ColorRect.new()
	color.color = Color(0, 0, 0, from)
	layer.add_child(color)
	color.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fade := layer.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(color, "color:a", to, DURATION)
	await fade.finished
	return layer
