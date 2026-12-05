extends CanvasLayer

const FRAMES: Array[Texture2D] = [
	preload("res://assets/ui/death/skull_dark.png"),
	preload("res://assets/ui/death/skull_one_eye.png"),
	preload("res://assets/ui/death/skull_two_eyes.png"),
]

@onready var _before: TextureRect = $Black/Before
@onready var _after: TextureRect = $Black/After


func play(death_count: int) -> void:
	var final_death := death_count > FRAMES.size()
	_before.texture = FRAMES.back() if final_death else FRAMES[maxi(0, death_count - 2)]
	_before.modulate.a = 1.0 if final_death else 0.0
	_before.visible = not final_death
	_after.modulate.a = 0.0

	var sequence := create_tween().set_trans(Tween.TRANS_SINE)
	sequence.tween_interval(0.22)
	if final_death:
		sequence.tween_callback(_before.show)
		sequence.tween_interval(1.35)
	else:
		sequence.tween_property(_before, "modulate:a", 1.0, 0.45)
		if death_count == 1:
			sequence.tween_interval(1.35)
		else:
			_after.texture = FRAMES[death_count - 1]
			sequence.tween_interval(2.0)
			sequence.tween_property(_after, "modulate:a", 1.0, 0.85)
			sequence.tween_interval(0.65)
	await sequence.finished
