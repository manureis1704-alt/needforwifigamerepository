extends Node

@onready var main_music: AudioStream = preload("res://sounds/musics/Star Game(sem nome ainda) - PurpleDESV.ogg")

var music_player: AudioStreamPlayer
var saved_music_position: float = 0.0

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -10.0
	music_player.bus = &"Music"
	add_child(music_player)

func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch_min: float = 1.0, pitch_max: float = 1.0, max_duration: float = -1.0) -> void:
	if not stream:
		return
		
	var sfx_player: AudioStreamPlayer = AudioStreamPlayer.new()
	sfx_player.stream = stream
	sfx_player.volume_db = volume_db
	sfx_player.pitch_scale = randf_range(pitch_min, pitch_max)
	sfx_player.bus = &"SFX"
	add_child(sfx_player)
	sfx_player.play()
	
	if max_duration > 0.0:
		get_tree().create_timer(max_duration, true, false, true).timeout.connect(sfx_player.queue_free)
	else:
		sfx_player.finished.connect(sfx_player.queue_free)

func start_or_resume_music(stream: AudioStream = main_music) -> void:
	if not stream:
		return
		
	if music_player.stream != stream:
		music_player.stream = stream
		music_player.stream_paused = false
		saved_music_position = 0.0
		music_player.play()
		return
		
	if music_player.stream_paused:
		music_player.stream_paused = false
	elif not music_player.playing:
		music_player.play(saved_music_position)

func pause_music() -> void:
	if music_player.playing and not music_player.stream_paused:
		saved_music_position = music_player.get_playback_position()
		music_player.stream_paused = true
