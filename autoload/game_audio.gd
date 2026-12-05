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

const MUSIC := {
	&"menu": ["res://assets/audio/music/menu/monume-gameplay-shorts-636280.mp3"],
	&"relax": [
		"res://assets/audio/music/relax/kaazoom-embers-on-the-flagstone-full-version-medieval-tavern-rpg-music-616112.mp3",
		"res://assets/audio/music/relax/monume-retro-arcade-game-music-577980.mp3",
	],
	&"fight": [
		"res://assets/audio/music/fight/echoes_of_lumen-video-games-584898.mp3",
		"res://assets/audio/music/fight/kiravale-gaming-music-593659.mp3",
		"res://assets/audio/music/fight/the_mountain-game-game-music-508018.mp3",
		"res://assets/audio/music/fight/vespidaze-upbeat-rpg-battle-460971.mp3",
	],
	&"boss": ["res://assets/audio/music/boss/alex-morgan-fantasy-adventure-quest-537478.mp3"],
	&"shop": ["res://assets/audio/music/shop/the_mountain-retro-game-593063.mp3"],
	&"ending": ["res://assets/audio/music/ending/maksymmalko-game-game-music-581017.mp3"],
}
const MUSIC_VOLUME := -20.0
const FADE_VOLUME := -42.0
const SETTINGS_PATH := "user://audio_settings.cfg"
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

var active: Dictionary = {}
var _music := AudioStreamPlayer.new()
var _music_context: StringName
var _next_track: Dictionary[StringName, int] = {}
var _fade: Tween
var _check_in := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var settings := ConfigFile.new()
	settings.load(SETTINGS_PATH)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MUSIC_BUS), not bool(settings.get_value("audio", "music", true)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index(SFX_BUS), not bool(settings.get_value("audio", "effects", true)))
	_music.name = "Music"
	_music.bus = MUSIC_BUS
	_music.volume_db = FADE_VOLUME
	add_child(_music)
	_music.finished.connect(_on_music_finished)


func is_audio_enabled(bus: StringName) -> bool:
	return not AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))


func set_audio_enabled(bus: StringName, enabled: bool) -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), not enabled)
	var settings := ConfigFile.new()
	settings.set_value("audio", "music", is_audio_enabled(MUSIC_BUS))
	settings.set_value("audio", "effects", is_audio_enabled(SFX_BUS))
	var error := settings.save(SETTINGS_PATH)
	if error != OK:
		push_error("Не удалось сохранить настройки звука: %s" % error_string(error))


func _exit_tree() -> void:
	if _fade != null:
		_fade.kill()
	_music.stop()
	_music.stream = null


func _process(delta: float) -> void:
	if get_tree().paused and GameState.player_health <= 0:
		return
	_check_in -= delta
	if _check_in > 0.0:
		return
	_check_in = 0.15
	var context := _get_music_context()
	if context == _music_context:
		return
	_music_context = context
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	if _music.playing:
		_fade.tween_property(_music, "volume_db", FADE_VOLUME, 0.24)
	_fade.tween_callback(_play_music)
	var fade_in_duration := 0.10 if context == &"boss" else 0.45
	_fade.tween_property(_music, "volume_db", MUSIC_VOLUME, fade_in_duration)


func silence_for_death() -> void:
	if _fade != null:
		_fade.kill()
		_fade = null
	_music.stop()
	_music.volume_db = FADE_VOLUME
	_music_context = &""
	_check_in = 0.0


func _get_music_context() -> StringName:
	if not get_tree().get_nodes_in_group(&"music_ending").is_empty():
		return &"ending"
	var scene := get_tree().current_scene
	if scene == null or scene.is_in_group(&"intro_screen"):
		return &"menu"
	for node in get_tree().get_nodes_in_group(&"boss_hud"):
		var boss := node as Node2D
		if boss != null and boss.is_visible_in_tree() and not boss.get_node("HealthComponent").is_dead:
			return &"boss"
	if scene.has_method("get_music_context"):
		return scene.call("get_music_context")
	return &"relax"


func _play_music() -> void:
	var tracks: Array = MUSIC[_music_context]
	var index: int = _next_track.get(_music_context, 0)
	var stream := load(tracks[index]) as AudioStream
	if stream == null:
		push_error("Не удалось загрузить музыкальный трек: %s" % tracks[index])
		return
	_music.stream = stream
	if DisplayServer.get_name() != "headless":
		_music.play()
	_next_track[_music_context] = (index + 1) % tracks.size()


func _on_music_finished() -> void:
	if _music_context != &"" and (_fade == null or not _fade.is_running()):
		_play_music()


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
	player.bus = SFX_BUS
	player.stream = stream
	player.volume_db = -10.0 + gain_db
	add_child(player)
	active[cue] = player
	player.finished.connect(func() -> void:
		active.erase(cue)
		player.queue_free()
	)
	player.play()
