class_name LevelBase
extends Node2D

signal level_completed
signal level_failed

@export_group("Configuração da Fase")
@export var starting_time: float = 10.0
@export_file("*.tscn") var next_level_path: String = ""
@export var transition_fade_duration: float = 0.2

@export_group("Game Over")
@export var game_over_sfx: AudioStream
@export_file("*.tscn") var game_over_scene_path: String = "res://scenes/levels/game_over.tscn"
@export var fade_duration: float = 0.35

@onready var player: CharacterBody2D = $Player
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var camera_bounds: ReferenceRect = get_node_or_null("CameraBounds")

var is_level_over: bool = false
var hud: Node = null
var is_reloading: bool = false

func _ready() -> void:
	Engine.time_scale = 1.0
	if scene_file_path != "":
		GameManager.last_level_path = scene_file_path
		
	if GameManager.total_run_time > 0.0:
		GameManager.is_run_active = true
		
	AudioManager.start_or_resume_music()
	
	if is_instance_valid(player):
		if is_instance_valid(spawn_point):
			player.global_position = spawn_point.global_position
		if not player.player_died.is_connected(_on_player_died):
			player.player_died.connect(_on_player_died)
		_setup_camera_limits()
		
	hud = get_tree().get_first_node_in_group("hud")
	if not hud:
		hud = get_node_or_null("HUD")
		
	if hud:
		if hud.has_method("set_time"):
			hud.set_time(starting_time)
		if hud.has_signal("time_expired") and not hud.time_expired.is_connected(on_time_expired):
			hud.time_expired.connect(on_time_expired)
			
	_connect_enemies_to_hud()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and not is_reloading:
		is_reloading = true
		# Reseta qualquer trava global antes de recarregar
		if "is_transitioning" in GameManager:
			GameManager.is_transitioning = false
		Engine.time_scale = 1.0
		get_tree().paused = false
		get_tree().call_deferred("reload_current_scene")

func _connect_enemies_to_hud() -> void:
	if not hud:
		return
		
	for enemy: Node in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_signal("died"):
			if hud.has_method("add_time") and not enemy.died.is_connected(hud.add_time):
				enemy.died.connect(hud.add_time)
			elif hud.has_method("_on_enemy_died") and not enemy.died.is_connected(hud._on_enemy_died):
				enemy.died.connect(hud._on_enemy_died)

func _process(_delta: float) -> void:
	if is_level_over:
		return
		
	if Input.is_action_just_pressed("restart"):
		restart_level()

func _setup_camera_limits() -> void:
	var cam: Camera2D = player.get_node_or_null("Camera2D")
	if not cam or not is_instance_valid(camera_bounds):
		return
		
	var rect: Rect2 = camera_bounds.get_global_rect()
	cam.limit_left = int(rect.position.x)
	cam.limit_top = int(rect.position.y)
	cam.limit_right = int(rect.end.x)
	cam.limit_bottom = int(rect.end.y)
	cam.limit_smoothed = true

# --- GAME OVER ---

func on_time_expired() -> void:
	if is_level_over:
		return
	if is_instance_valid(player) and not player.dead:
		player.die()
	else:
		_on_player_died()

func _on_player_died() -> void:
	if is_level_over:
		return
	is_level_over = true
	GameManager.stop_run()
	level_failed.emit()
	AudioManager.pause_music()
	
	if hud and hud.has_method("stop_timer"):
		hud.stop_timer()
		
	if game_over_sfx:
		AudioManager.play_sfx(game_over_sfx, 2.0, 0.98, 1.02)
		
	if game_over_scene_path != "":
		GameManager.transition_to_scene(game_over_scene_path, fade_duration, 0.2)
	else:
		restart_level()

func _on_death_zone_body_entered(body: Node2D) -> void:
	if body == player and not player.dead:
		player.die()
	elif body.is_in_group("enemies") and body.has_method("die"):
		body.die()

# --- VITÓRIA / TRANSIÇÃO DE FASE ---

func complete_level(override_target: Variant = "") -> void:
	GameManager.stop_run()
	if is_level_over:
		return
	is_level_over = true
	level_completed.emit()
	
	if hud and hud.has_method("stop_timer"):
		hud.stop_timer()
		
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.set_process(false)
		
	var target_path: String = next_level_path
	if override_target is String and override_target != "":
		target_path = override_target
	elif override_target is PackedScene and override_target != null:
		target_path = override_target.resource_path
		
	if target_path != "":
		GameManager.transition_to_scene(target_path, transition_fade_duration, 0.18)
	else:
		restart_level()

func restart_level() -> void:
	if is_level_over:
		return
	is_level_over = true
	if scene_file_path != "":
		GameManager.transition_to_scene(scene_file_path, 0.1, 0.12)
	else:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()
