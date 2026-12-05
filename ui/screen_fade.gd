extends CanvasLayer

const DURATION := 0.5


static func to_black(parent: Node) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "ScreenFade"
	layer.layer = 50
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)

	var color := ColorRect.new()
	color.color = Color(0, 0, 0, 0)
	layer.add_child(color)
	color.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fade := layer.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(color, "color:a", 1.0, DURATION)
	await fade.finished
	return layer
