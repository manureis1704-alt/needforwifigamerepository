extends Area2D

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var timer: Timer = $Timer
@export var mags_to_give := 2

var collected := false

func _ready() -> void:
	animated_sprite.play("appear")
	await animated_sprite.animation_finished
	if not collected:
		animated_sprite.play("idle")

func _on_body_entered(body: Node2D) -> void:
	if collected:
		return
		
	var shotgun := body.get_node_or_null("Shotgun")
	if not shotgun or not shotgun.has_method("add_mags"):
		return
		
	collected = true
	if is_instance_valid(timer):
		timer.stop()
	set_deferred("monitoring", false)
	
	shotgun.add_mags(mags_to_give)
	
	animated_sprite.play("open")
	await animated_sprite.animation_finished
	queue_free()

func _on_timer_timeout() -> void:
	if not collected:
		queue_free()
