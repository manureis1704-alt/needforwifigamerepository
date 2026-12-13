extends State

func enter() -> void:
	var normal: Vector2 = player.get_active_wall_normal()
	if normal == Vector2.ZERO:
		state_machine.change_state("Airborne")
		return

	var push_dir := signf(normal.x)
	var launch_speed := maxf(player.WALL_JUMP_SPEED, player.pre_wall_speed_x)

	player.velocity.x = push_dir * launch_speed
	player.velocity.y = -player.WALL_JUMP_FORCE
	player.animated_sprite.flip_h = push_dir < 0.0

	player.can_wall_bounce = false
	player.wall_jump_buffer_timer = 0.0
	player.jump_buffer_timer = 0.0
	player.wall_coyote_timer = 0.0
	player.coyote_timer = 0.0
	player.pre_wall_speed_x = 0.0

	player.trigger_wall_bounce_feedback()

func physics_update(delta: float) -> void:
	player.apply_gravity(delta)

	var direction := Input.get_axis("left", "right")
	if direction != 0.0:
		player.velocity.x = move_toward(
			player.velocity.x,
			player.MAX_SPEED * direction,
			player.AIR_ACCELERATION * delta
		)

	if Input.is_action_just_pressed("slide") and player.can_air_slide:
		state_machine.change_state("AirSlide")
		return

	if player.is_on_floor():
		state_machine.change_state("Grounded")
		return

	if player.velocity.y >= 0.0:
		state_machine.change_state("Airborne")
		return

func exit() -> void:
	pass
