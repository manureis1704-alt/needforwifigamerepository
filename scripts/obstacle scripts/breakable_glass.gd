extends StaticBody2D

@onready var solid_collider: CollisionShape2D = $SolidCollider
@onready var slide_detector: Area2D = $SlideDetector
# @onready var sprite: CanvasItem = $Sprite2D
@onready var particles: CPUParticles2D = $CPUParticles2D

var is_broken := false

func _ready() -> void:
	# Roda antes do Player no loop de física para desligar a parede antes do impacto
	process_physics_priority = -10

func _physics_process(delta: float) -> void:
	if is_broken:
		return
		
	for body in slide_detector.get_overlapping_bodies():
		if body.is_in_group("player") or body.name == "Player":
			if _is_player_sliding(body):
				var next_x: float = body.global_position.x + (body.velocity.x * delta)
				var dist_now: float = absf(body.global_position.x - global_position.x)
				var dist_next: float = absf(next_x - global_position.x)
				
				if dist_now <= 48.0 or dist_next <= 48.0:
					shatter()
					return

func _is_player_sliding(player_node: Node2D) -> bool:
	if "state_machine" in player_node and player_node.state_machine.current_state:
		var state_name: String = player_node.state_machine.current_state.name.to_lower()
		if "slide" in state_name:
			return true
	if "collision_shape" in player_node and player_node.collision_shape.scale.y < 0.8:
		return true
	return false

func take_damage(_amount: int, _knockback := Vector2.ZERO) -> void:
	shatter()

func shatter() -> void:
	if is_broken:
		return
	is_broken = true
	
	solid_collider.set_deferred("disabled", true)
	slide_detector.set_deferred("monitoring", false)
	# sprite.visible = false
	
	# SFX TIME
	particles.emitting = true
	
	await get_tree().create_timer(particles.lifetime + 0.1).timeout
	queue_free()
