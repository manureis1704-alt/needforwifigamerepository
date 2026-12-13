extends Node

var last_level_path: String = ""
var _transition_rect: ColorRect
var _is_transitioning: bool = false

var total_run_time: float = 0.0
var is_run_active: bool = false

func _ready() -> void:
	SilentWolf.configure({
		"api_key": "KgZCFbXofM9l9wpgpjHM4aOHAqcgYLFd4P6Ym89b",
		"game_id": "needforwifi",
		"log_level": 1
	})

func _process(delta: float) -> void:
	if is_run_active:
		total_run_time += delta

func start_new_run() -> void:
	total_run_time = 0.0
	is_run_active = true

func stop_run() -> void:
	is_run_active = false

func get_formatted_run_time() -> String:
	if total_run_time < 60.0:
		return "%.2fs" % total_run_time
	var minutes: int = int(total_run_time) / 60
	var seconds: float = fmod(total_run_time, 60.0)
	return "%02d:%05.2f" % [minutes, seconds]

func _ensure_transition_layer() -> void:
	if is_instance_valid(_transition_rect):
		return
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 128
	add_child(layer)
	
	_transition_rect = ColorRect.new()
	_transition_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_transition_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_transition_rect)

func transition_to_scene(target_path: String, fade_out: float = 0.2, fade_in: float = 0.18) -> void:
	if _is_transitioning or target_path == "":
		return
	_is_transitioning = true
	_ensure_transition_layer()
	
	# 1. Escurece a tela (se já não estiver preta)
	if _transition_rect.color.a < 1.0 and fade_out > 0.0:
		var out_tween: Tween = create_tween()
		out_tween.set_ignore_time_scale(true)
		out_tween.tween_property(_transition_rect, "color:a", 1.0, fade_out)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await out_tween.finished
	else:
		_transition_rect.color.a = 1.0
		
	# 2. Troca a cena ENQUANTO a cortina do Autoload ainda cobre 100% da tela (zero void)
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(target_path)
	await get_tree().process_frame
	
	# 3. Abre a nova fase suavemente
	var in_tween: Tween = create_tween()
	in_tween.set_ignore_time_scale(true)
	in_tween.tween_property(_transition_rect, "color:a", 0.0, fade_in)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await in_tween.finished
	
	_is_transitioning = false
