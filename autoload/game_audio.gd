extends Node

const CUES := {
	&"swing": "res://assets/audio/swing.wav",
	&"hit": "res://assets/audio/hit.wav",
	&"hero_hurt": "res://assets/audio/hero_hurt.wav",
	&"dice_tick": "res://assets/audio/dice_tick.wav",
	&"dice_result": "res://assets/audio/dice_result.wav",
	&"loot_land": "res://assets/audio/loot_land.wav",
	&"pickup": "res://assets/audio/pickup.wav",
	&"room_clear": "res://assets/audio/room_clear.wav",
	&"victory": "res://assets/audio/victory.wav",
}

var active: Dictionary = {}


func play_cue(cue: StringName, gain_db: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless" or active.has(cue):
		return
	var path: String = CUES.get(cue, "")
	if path.is_empty():
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.stream = stream
	player.volume_db = -10.0 + gain_db
	add_child(player)
	active[cue] = player
	player.finished.connect(func() -> void:
		active.erase(cue)
		player.queue_free()
	)
	player.play()
