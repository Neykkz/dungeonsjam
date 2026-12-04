extends CanvasLayer

@onready var content: Control = $Overlay
@onready var retry: Button = $Overlay/Center/Card/Stack/Retry
@onready var stats: Label = $Overlay/Center/Card/Stack/Stats


func _ready() -> void:
	get_tree().paused = true
	stats.text = "%d монет  ·  %d/%d HP" % [GameState.coins, GameState.player_health, GameState.MAX_HEALTH]
	retry.pressed.connect(_restart)
	content.modulate.a = 0.0
	create_tween().tween_property(content, "modulate:a", 1.0, 0.24)
	retry.grab_focus()


func _restart() -> void:
	retry.disabled = true
	get_tree().paused = false
	GameState.reset_progress()
	get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
