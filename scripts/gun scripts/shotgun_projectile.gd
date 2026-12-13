extends Area2D

@export var SPEED := 400.0
@export var DAMAGE := 10
@export var LIFETIME := 0.5

var direction := Vector2.RIGHT
var life_timer := 0.0


func _physics_process(delta: float) -> void:
	global_position += direction * SPEED * delta
	life_timer += delta

	if life_timer >= LIFETIME:
		queue_free()

func setup(new_direction: Vector2) -> void:
	direction = new_direction.normalized()
	rotation = direction.angle()

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("take_damage"):
		body.take_damage(DAMAGE)
		queue_free()
		return
	queue_free()
