class_name EnemyBase
extends CharacterBody2D

signal died(time_bonus: float)

@export var max_hp: int = 3
@export var time_bonus: float = 2.0

var current_hp := 0
var is_dead := false
var flash_tween: Tween
var invulnerable := false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var invulnerability_timer: Timer = $Timers/InvulnerabilityTimer

func _ready() -> void:
	current_hp = max_hp
	add_to_group("enemies")
	invulnerability_timer.timeout.connect(_on_timer_timeout)

func take_damage(amount: int, _knockback := Vector2.ZERO) -> void:
	if is_dead or invulnerable:
		return
	
	current_hp -= amount
	flash_hit()
	invulnerable = true
	invulnerability_timer.start()
	
	if current_hp <= 0:
		die()

func flash_hit() -> void:
	if not animated_sprite:
		return
		
	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()
	
	animated_sprite.modulate = Color(1.5, 0.3, 0.3)
	flash_tween = create_tween()
	flash_tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.12)

func die() -> void:
	if is_dead:
		return
	is_dead = true
	
	remove_from_group("enemies")
	died.emit(time_bonus)
	queue_free()

func _on_timer_timeout() -> void:
	invulnerable = false
