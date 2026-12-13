extends State

func enter() -> void:
	player.can_air_slide = false
	player.set_slide_hitbox(true)
	player.velocity.y = maxf(0.0, player.velocity.y)
	
	var dir := Input.get_axis("left", "right")
	if dir == 0.0:
		dir = signf(player.velocity.x)
	if dir == 0.0:
		dir = -1.0 if player.animated_sprite.flip_h else 1.0
	
	player.velocity.x += dir * player.SLIDE_SPEED

func physics_update(delta: float) -> void:
	player.apply_gravity(delta, player.MAX_GRAVITY * 2)
	if player.is_on_floor():
		state_machine.change_state("Grounded")
		return
	if player.is_on_wall():
		player.can_wall_bounce = true
		state_machine.change_state("Airborne")
		return

func exit() -> void:
	player.set_slide_hitbox(false)
