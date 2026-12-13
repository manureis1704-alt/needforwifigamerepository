extends State

func enter() -> void:
	player.set_slide_hitbox(true)
	var dir := signf(player.velocity.x)
	if dir == 0.0:
		dir = -1.0 if player.animated_sprite.flip_h else 1.0
	player.velocity.x += dir * player.SLIDE_SPEED

func physics_update(delta: float) -> void:
	player.velocity.x = move_toward(
		player.velocity.x,
		0,
		player.FRICTION * 0.2 * delta
	)
	if not player.is_on_floor():
		player.apply_gravity(delta)
	
	if absf(player.velocity.x) < 150 or player.is_on_wall():
		if player.is_on_floor():
			state_machine.change_state("Grounded")
		else:
			state_machine.change_state("Airborne")
		return

func exit() -> void:
	player.set_slide_hitbox(false)
