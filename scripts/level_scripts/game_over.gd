extends CanvasLayer

@export var game_over_sfx: AudioStream
@export var retry_sfx: AudioStream
@onready var game_over_music: AudioStreamPlayer = $GameOverMusic

@onready var title_rect: TextureRect = $Control/TextureRect2
@onready var color_rect: ColorRect = $Control/ColorRect
@onready var timer: Timer = $Timer

var active_tween: Tween
var is_restarting: bool = false

func _ready() -> void:
	Engine.time_scale = 1.0
	color_rect.visible = true
	color_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	title_rect.pivot_offset = title_rect.size / 2.0
	title_rect.scale = Vector2(0.1, 0.1)
	
	if is_instance_valid(timer):
		timer.one_shot = true
		if timer.is_stopped():
			timer.start()
	
	if game_over_sfx:
		AudioManager.play_sfx(game_over_sfx, 2.0, 0.98, 1.02)
	
	play_intro()

func _process(_delta: float) -> void:
	if is_restarting:
		return
		
	var timer_ready: bool = not is_instance_valid(timer) or timer.is_stopped()
	
	if Input.is_action_just_pressed("jump") and timer_ready:
		if GameManager.last_level_path != "":
			is_restarting = true
			if retry_sfx:
				game_over_music.stop()
				AudioManager.play_sfx(retry_sfx, -1.0, 0.98, 1.02)
			await play_outro().finished
			get_tree().call_deferred("change_scene_to_file", GameManager.last_level_path)

func play_intro() -> void:
	if active_tween and active_tween.is_valid():
		active_tween.kill()
		
	active_tween = create_tween()
	active_tween.tween_property(color_rect, "color:a", 0.0, 0.35)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	active_tween.parallel().tween_property(title_rect, "scale", Vector2(1.2, 1.2), 0.28)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	active_tween.tween_property(title_rect, "scale", Vector2.ONE, 0.18)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func play_outro() -> Tween:
	if active_tween and active_tween.is_valid():
		active_tween.kill()
		
	active_tween = create_tween()
	active_tween.tween_property(color_rect, "color:a", 1.0, 0.25)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		
	return active_tween
