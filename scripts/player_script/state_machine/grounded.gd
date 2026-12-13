extends State

func enter() -> void:
	player.set_slide_hitbox(false)
	player.can_air_slide = true

func physics_update(delta: float) -> void:
	var direction := Input.get_axis("left", "right")
	if (
		player.jump_buffer_timer > 0
		and (player.is_on_floor() or player.coyote_timer > 0)
	):
		player.velocity.y = -player.JUMP_FORCE

		player.jump_buffer_timer = 0.0
		player.wall_jump_buffer_timer = 0.0
		player.coyote_timer = 0.0

		state_machine.change_state("Airborne")
		return
		
	if not player.is_on_floor():
		state_machine.change_state("Airborne")
		return
		
	if Input.is_action_just_pressed("slide") and player.is_on_floor() and absf(player.velocity.x) > 300:
		state_machine.change_state("GroundSlide")
		return
		
	if direction != 0:
		player.velocity.x = move_toward(
			player.velocity.x,
			player.MAX_SPEED * direction,
			player.ACCELERATION * delta
		)
	else:
		player.velocity.x = move_toward(
			player.velocity.x,
			0,
			player.FRICTION * delta
		)

func exit() -> void:
	pass
