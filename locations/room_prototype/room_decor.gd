extends Node2D


func _ready() -> void:
	visibility_changed.connect(_update_activity)
	_update_activity()


func _update_activity() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
