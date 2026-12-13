extends Area2D

@export_group("Impulse")
@export var IMPULSE: float = 1000.0
@export_range(0.0, 360.0, 1.0) var LAUNCH_ANGLE: float = 90.0
@export var is_vertical: bool = true
@export var is_horizontal: bool = false

@export_group("Audio")
@export var spring_sfx: AudioStream
@export var volume_db: float = 0.0
@export var pitch_min: float = 0.95
@export var pitch_max: float = 1.05

@onready var use_timer: Timer = $Timer
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var can_be_used: bool = true

func _ready() -> void:
	animated_sprite.rotation_degrees = 90.0 - LAUNCH_ANGLE
	animated_sprite.play("idle")
	
	use_timer.one_shot = true

func get_launch_direction() -> Vector2:
	var angle_rad: float = deg_to_rad(LAUNCH_ANGLE)
	return Vector2(
		cos(angle_rad),
		-sin(angle_rad)
	)

func _on_body_entered(body: Node2D) -> void:
	if not can_be_used or not ("velocity" in body):
		return
		
	var launch_vel: Vector2 = get_launch_direction() * IMPULSE
	
	if is_horizontal and is_vertical:
		body.velocity = launch_vel
	elif is_horizontal:
		body.velocity.x = launch_vel.x
	elif is_vertical:
		body.velocity.y = launch_vel.y
		
	if body.has_node("state_machine"):
		body.state_machine.change_state("Airborne")
		
	if spring_sfx:
		AudioManager.play_sfx(spring_sfx, volume_db, pitch_min, pitch_max)
		
	animated_sprite.play("used")
	can_be_used = false
	use_timer.start()

func _on_timer_timeout() -> void:
	can_be_used = true
	animated_sprite.play("idle")
