extends CanvasLayer

@export_file("*.tscn") var first_level_path: String = ""
@export var start_sfx: AudioStream

@onready var logo_sprite: Sprite2D = $Sprite2D
@onready var prompt_label: Label = $Label
@onready var menu_music: AudioStreamPlayer = $MenuMusic
@onready var fade_rect: ColorRect = $FadeRect

var is_starting: bool = false
var is_ready: bool = false

func _ready() -> void:
	Engine.time_scale = 1.0
	
	if AudioManager.has_method("pause_music"):
		AudioManager.pause_music()
		
	fade_rect.visible = true
	fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	await get_tree().process_frame
	await get_tree().process_frame
	
	if not menu_music.finished.is_connected(menu_music.play): 
		menu_music.finished.connect(menu_music.play)
	if is_instance_valid(menu_music) and menu_music.stream:
		menu_music.play()
		
	var fade_in: Tween = create_tween()
	fade_in.tween_property(fade_rect, "color:a", 0.0, 0.35)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await fade_in.finished
	
	_pulse_prompt()
	is_ready = true

func _pulse_prompt() -> void:
	if not is_instance_valid(prompt_label):
		return
	var pulse: Tween = create_tween().set_loops()
	pulse.tween_property(prompt_label, "modulate:a", 0.25, 0.55)
	pulse.tween_property(prompt_label, "modulate:a", 1.0, 0.55)

func _process(_delta: float) -> void:
	if not is_ready or is_starting:
		return
		
	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept"):
		_start_game()

func _start_game() -> void:
	if first_level_path == "":
		push_warning("Defina o First Level Path no Inspector do MainMenu!")
		return
		
	is_starting = true
	
	if start_sfx:
		AudioManager.play_sfx(start_sfx, -10.0, 0.98, 1.02)
		
	var out_tween: Tween = create_tween()
	out_tween.tween_property(fade_rect, "color:a", 1.0, 0.3)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if is_instance_valid(menu_music) and menu_music.playing:
		out_tween.parallel().tween_property(menu_music, "volume_db", -40.0, 0.3)
		
	await out_tween.finished
	
	if is_instance_valid(menu_music):
		menu_music.stop()
		
	GameManager.start_new_run()
	get_tree().call_deferred("change_scene_to_file", first_level_path)
