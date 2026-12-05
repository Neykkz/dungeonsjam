extends Control


func _ready() -> void:
	%Play.grab_focus()
	$SettingsOverlay.closed.connect(_close_settings)


func _play() -> void:
	get_tree().change_scene_to_file("res://ui/bazar_intro.tscn")


func _settings() -> void:
	$Center.hide()
	$SettingsOverlay.open_settings(false)


func _close_settings() -> void:
	$Center.show()
	%Settings.grab_focus()


func _quit() -> void:
	get_tree().quit()
