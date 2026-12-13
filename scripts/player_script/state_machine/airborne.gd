extends State

func enter() -> void:
	if is_instance_valid(player.air_slide_delay_timer):
		player.air_slide_delay_timer.start()

func physics_update(delta: float) -> void:
	player.apply_gravity(delta)

	if player.jump_buffer_timer > 0.0 and player.coyote_timer > 0.0:
		player.velocity.y = -player.JUMP_FORCE
		player.jump_buffer_timer = 0.0
		player.wall_jump_buffer_timer = 0.0
		player.coyote_timer = 0.0
		return

	if player.wall_jump_buffer_timer > 0.0 and player.can_perform_wall_bounce():
		state_machine.change_state("WallBounce")
		return

	if Input.is_action_just_pressed("slide") and player.can_air_slide and player.air_slide_delay_timer.is_stopped():
		state_machine.change_state("AirSlide")
		return

	var direction := Input.get_axis("left", "right")
	if direction != 0.0:
		player.velocity.x = move_toward(
			player.velocity.x,
			player.MAX_SPEED * direction,
			player.AIR_ACCELERATION * delta
		)

	if player.is_on_floor():
		state_machine.change_state("Grounded")
		return

func exit() -> void:
	pass
