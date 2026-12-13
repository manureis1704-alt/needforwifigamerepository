class_name ExitDoor
extends Area2D

@export var open_sfx: AudioStream
@export var clear_sfx: AudioStream
@export var next_level_override: PackedScene

@onready var animated_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var detection_zone: Area2D = get_node_or_null("DetectionZone")

var triggered: bool = false
var is_open: bool = false

func _ready() -> void:
	if is_instance_valid(detection_zone):
		detection_zone.body_entered.connect(_on_detection_entered)
		detection_zone.body_exited.connect(_on_detection_exited)
		
	if is_instance_valid(animated_sprite) and animated_sprite.sprite_frames.has_animation("idle"):
		animated_sprite.play("idle")

func _on_detection_entered(body: Node2D) -> void:
	if triggered or is_open or not body.is_in_group("player"):
		return
		
	is_open = true
	AudioManager.play_sfx(open_sfx, -12.0, 0.95, 1.05)
	
	if is_instance_valid(animated_sprite) and animated_sprite.sprite_frames.has_animation("open"):
		animated_sprite.play("open")

func _on_detection_exited(body: Node2D) -> void:
	if triggered or not is_open or not body.is_in_group("player"):
		return
		
	is_open = false
	if is_instance_valid(animated_sprite):
		if animated_sprite.sprite_frames.has_animation("closed"):
			animated_sprite.play("closed")
		elif animated_sprite.sprite_frames.has_animation("open"):
			animated_sprite.play_backwards("open")

func _on_body_entered(body: Node2D) -> void:
	if triggered or not body.is_in_group("player"):
		return
	if "dead" in body and body.dead:
		return
		
	triggered = true
	set_deferred("monitoring", false)
	if is_instance_valid(detection_zone):
		detection_zone.set_deferred("monitoring", false)
	
	AudioManager.play_sfx(clear_sfx, -5.0, 1.20, 1.32)
	
	# Garante que a porta abra caso o Player chegue rápido demais
	if not is_open and is_instance_valid(animated_sprite) and animated_sprite.sprite_frames.has_animation("open"):
		animated_sprite.play("open")
		
	# Puxa o Player para o centro da porta
	var pull_tween: Tween = create_tween()
	pull_tween.tween_property(body, "global_position", global_position, 0.15)\
		.set_trans(Tween.TRANS_QUAD)\
		.set_ease(Tween.EASE_OUT)
		
	var level: Node = get_tree().current_scene
	if level and level.has_method("complete_level"):
		level.complete_level(next_level_override)
