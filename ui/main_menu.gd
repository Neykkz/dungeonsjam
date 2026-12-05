extends Control

const ScreenFade := preload("res://ui/screen_fade.gd")

var _starting := false


func _ready() -> void:
	%Play.grab_focus()
	$SettingsOverlay.closed.connect(_close_settings)


func _play() -> void:
	if _starting:
		return
	_starting = true
	var curtain := await ScreenFade.to_black(self)
	if get_tree().change_scene_to_file("res://ui/bazar_intro.tscn") != OK:
		curtain.queue_free()
		_starting = false


func _settings() -> void:
	if _starting:
		return
	$Center.hide()
	$SettingsOverlay.open_settings(false)


func _close_settings() -> void:
	$Center.show()
	%Settings.grab_focus()


func _quit() -> void:
	if not _starting:
		get_tree().quit()
