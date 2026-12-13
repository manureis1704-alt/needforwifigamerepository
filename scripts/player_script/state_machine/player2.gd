extends CharacterBody2D

@onready var state_machine = $State_Machine
@onready var standing_collision: CollisionShape2D = $StandingCollision
@onready var slide_collision: CollisionShape2D = $SlideCollision
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var invunerable_timer: Timer = $Invulnerable_Timer
@onready var air_slide_delay_timer: Timer = $AirSlideDelayTimer
@onready var parry_cooldown_timer: Timer = $ParryCooldownTimer

# --- PARTÍCULAS ---
@onready var run_trail: CPUParticles2D = $RunTrail
@onready var momentum_particles: CPUParticles2D = get_node_or_null("MomentumParticles")

@export var ACCELERATION: float
@export var FRICTION: float
@export var MAX_SPEED: float
@export var MAX_SPEED_CAP: float = 1000.0
@export var HIGH_SPEED_THRESHOLD: float = 800.0
@export var AIR_ACCELERATION: float
@export var SLIDE_SPEED: float

@export var GRAVITY: float
@export var MAX_GRAVITY: float
@export var JUMP_FORCE: float

@export var WALL_JUMP_SPEED: float
@export var WALL_JUMP_FORCE: float
@export var WALL_CHECK_MARGIN: float = 16.0
@export var WALL_BOUNCE_COOLDOWN: float = 0.12

@export var COYOTE_TIME := 0.12
@export var WALL_COYOTE_TIME := 0.15
@export var JUMP_BUFFER_TIME := 0.12
@export var WALL_JUMP_BUFFER_TIME := 0.14
var coyote_timer := 0.0
var wall_coyote_timer := 0.0
var jump_buffer_timer := 0.0
var wall_jump_buffer_timer := 0.0
var wall_bounce_reset_timer := 0.0
var was_can_wall_bounce := true

var can_wall_bounce := true
var can_air_slide := true

@onready var camera = $Camera2D
@export var LOOK_AHEAD_DISTANCE := 180.0
@export var LOOK_AHEAD_SPEED := 5.0
@export var CAMERA_SMOOTHING := 2.0
@export var DIRECTION_CHANGE_SMOOTHING := 1.0
@export var CAMERA_DEADZONE := 150.0
var camera_offset_x := 0.0
var last_camera_direction := 0

var last_direction := 0
var previous_velocity_x := 0.0
var pre_wall_speed_x := 0.0

signal health_changed
signal damage_taken
signal player_died

var MAX_HEALTH := 3
var current_health := MAX_HEALTH
var invulnerable := false
var dead := false

var parry_targets: Array[Node2D] = []
var can_parry := true

# --- SQUASH & STRETCH ---
var base_sprite_scale := Vector2.ONE
var squash_tween: Tween
var was_on_floor := false
var last_wall_normal := Vector2.ZERO
var max_fall_speed := 0.0

# --- SFXs ---
@export_group("Audio")
@export var jump_sfx: AudioStream
@export var land_sfx: AudioStream
@export var footstep_sfx: AudioStream
@export var slide_sfx: AudioStream
@export var hurt_sfx: AudioStream
@export var death_sfx: AudioStream
@export var footstep_frames: Array[int] = [1, 4]

@export_range(0.5, 4.0, 0.05) var jump_pitch := 2.25
@export_range(0.5, 4.0, 0.05) var slide_pitch := 1.75
@export_range(1.0, 6.0, 0.1) var footstep_min_pitch := 3.4
@export_range(1.0, 6.0, 0.1) var footstep_max_pitch := 4.8

var was_sliding := false
var prev_jump_buffer := 0.0

func _ready() -> void:
	base_sprite_scale = animated_sprite.scale
	set_slide_hitbox(false)
	animated_sprite.frame_changed.connect(_on_sprite_frame_changed)
	parry_cooldown_timer.timeout.connect(func() -> void: can_parry = true)
	_setup_momentum_particles()
	state_machine.process_physics_priority = -1
	state_machine.change_state("Grounded")

func set_slide_hitbox(sliding: bool) -> void:
	if is_instance_valid(standing_collision):
		standing_collision.disabled = sliding
	if is_instance_valid(slide_collision):
		slide_collision.disabled = not sliding

func _setup_momentum_particles() -> void:
	if not is_instance_valid(momentum_particles):
		return
	momentum_particles.local_coords = false
	momentum_particles.emitting = false
	
	if not momentum_particles.color_ramp:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.0)])
		momentum_particles.color_ramp = grad
	
	if not momentum_particles.texture:
		var width := 14
		var height := 28
		var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
		var cx := width * 0.5 - 0.5
		var cy := height * 0.5 - 0.5
		var rx := width * 0.5 - 1.0
		var ry := height * 0.5 - 1.0
		
		for y in range(height):
			for x in range(width):
				var nx := (x - cx) / rx
				var ny := (y - cy) / ry
				var dist_sq := nx * nx + ny * ny
				if dist_sq <= 1.0 and dist_sq >= 0.52:
					img.set_pixel(x, y, Color.WHITE)
					
		momentum_particles.texture = ImageTexture.create_from_image(img)

func take_damage(amount: int, knockback: Vector2) -> void:
	if dead or invulnerable:
		return
	current_health = clampi(current_health - amount, 0, MAX_HEALTH)
	health_changed.emit(current_health)
	velocity = knockback
	apply_squash(1.3, 0.72, 0.16)
	AudioManager.play_sfx(hurt_sfx, 0.0, 0.95, 1.05)
	
	if current_health <= 0:
		die()
		return
	
	if state_machine.current_state == state_machine.states["AirSlide"]:
		state_machine.change_state("Airborne")
		
	damage_taken.emit()
	invulnerable = true
	invunerable_timer.start()

func die() -> void:
	if dead:
		return
	dead = true
	invulnerable = true
	run_trail.emitting = false
	if is_instance_valid(momentum_particles):
		momentum_particles.emitting = false
	velocity = Vector2.ZERO
	
	if is_instance_valid(state_machine):
		state_machine.set_physics_process(false)
		state_machine.set_process(false)
	set_physics_process(false)
	set_process(false)
	
	AudioManager.play_sfx(death_sfx, 2.0, 0.95, 1.0)
	player_died.emit()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("jump") and not event.is_echo():
		jump_buffer_timer = JUMP_BUFFER_TIME
		wall_jump_buffer_timer = WALL_JUMP_BUFFER_TIME
		prev_jump_buffer = JUMP_BUFFER_TIME

func _process(delta: float) -> void:
	update_camera(delta)

func update_animation() -> void:
	var state = state_machine.current_state
	var input_direction := Input.get_axis("left", "right")

	var is_ground_sliding: bool = state == state_machine.states["GroundSlide"]
	var is_air_sliding: bool = state == state_machine.states["AirSlide"]
	var is_sliding := is_ground_sliding or is_air_sliding

	if is_sliding and not was_sliding:
		AudioManager.play_sfx(slide_sfx, 1.0, slide_pitch - 0.1, slide_pitch + 0.1, 0.32)
	was_sliding = is_sliding

	var show_trail := is_on_floor() and not dead and (absf(velocity.x) > 300.0 or is_ground_sliding)
	run_trail.emitting = show_trail
	if show_trail and absf(velocity.x) > 10.0:
		run_trail.direction = Vector2(-signf(velocity.x), -0.35)

	if is_instance_valid(momentum_particles):
		var is_high_speed := not dead and velocity.length() >= HIGH_SPEED_THRESHOLD
		momentum_particles.emitting = is_high_speed
		if is_high_speed:
			momentum_particles.rotation = velocity.angle()

	if is_sliding:
		animated_sprite.play("slide")
		return

	if input_direction != 0:
		var decelerating := (
			absf(velocity.x) < absf(previous_velocity_x)
			and signf(velocity.x) != signf(input_direction)
		)

		if is_on_floor() and decelerating:
			if animated_sprite.animation != "turn":
				animated_sprite.play("turn")

			animated_sprite.flip_h = input_direction < 0
			previous_velocity_x = velocity.x
			last_direction = int(signf(input_direction))
			return

		animated_sprite.flip_h = input_direction < 0

	if not is_on_floor():
		if velocity.y < 0:
			animated_sprite.play("jump")
		else:
			animated_sprite.play("fall")

	elif absf(velocity.x) > 300:
		animated_sprite.play("run")

	elif absf(velocity.x) > 0:
		animated_sprite.play("walk")

	else:
		animated_sprite.play("idle")

	previous_velocity_x = velocity.x

	if input_direction != 0:
		last_direction = int(signf(input_direction))

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("parry") and can_parry and not dead:
		try_parry()
		
	velocity.x = clampf(velocity.x, -MAX_SPEED_CAP, MAX_SPEED_CAP)

	if not is_on_floor() and velocity.y > max_fall_speed:
		max_fall_speed = velocity.y

	var wall_ahead := detect_wall_normal()
	if wall_ahead != Vector2.ZERO and signf(velocity.x) == -signf(wall_ahead.x):
		pre_wall_speed_x = absf(velocity.x)
	elif wall_ahead == Vector2.ZERO and wall_coyote_timer <= 0.0:
		pre_wall_speed_x = 0.0

	var jumped_via_buffer := (prev_jump_buffer > 0.0 and jump_buffer_timer == 0.0)

	move_and_slide()
	
	# Detecta quando o WallBounce acabou de ser gasto para iniciar o timer curto
	if not can_wall_bounce and was_can_wall_bounce:
		wall_bounce_reset_timer = WALL_BOUNCE_COOLDOWN
	was_can_wall_bounce = can_wall_bounce
	
	if is_on_floor():
		coyote_timer = COYOTE_TIME
		wall_coyote_timer = 0.0
		wall_bounce_reset_timer = 0.0
		last_wall_normal = Vector2.ZERO
		can_wall_bounce = true
		pre_wall_speed_x = 0.0
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)
		var detected_normal := detect_wall_normal()
		
		# Se encostou na parede OPOSTA, libera o wallbounce na hora sem esperar timer
		if not can_wall_bounce:
			wall_bounce_reset_timer = maxf(wall_bounce_reset_timer - delta, 0.0)
			var hit_opposite_wall := detected_normal != Vector2.ZERO and detected_normal != last_wall_normal
			if wall_bounce_reset_timer <= 0.0 or hit_opposite_wall:
				can_wall_bounce = true
				wall_bounce_reset_timer = 0.0
				
		if detected_normal != Vector2.ZERO:
			last_wall_normal = detected_normal
			wall_coyote_timer = WALL_COYOTE_TIME
		else:
			wall_coyote_timer = maxf(wall_coyote_timer - delta, 0.0)

	_update_squash_and_tilt(delta, jumped_via_buffer)
	update_animation()

	jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	wall_jump_buffer_timer = maxf(wall_jump_buffer_timer - delta, 0.0)
	prev_jump_buffer = jump_buffer_timer

# --- HELPERS DO WALLBOUNCE ---

func detect_wall_normal() -> Vector2:
	if is_on_floor():
		return Vector2.ZERO

	if is_on_wall():
		var wall_norm := get_wall_normal()
		if absf(wall_norm.x) > 0.85:
			return Vector2(signf(wall_norm.x), 0.0)

	var col_right := move_and_collide(Vector2(WALL_CHECK_MARGIN, 0.0), true)
	var col_left := move_and_collide(Vector2(-WALL_CHECK_MARGIN, 0.0), true)
	
	var valid_right := col_right != null and absf(col_right.get_normal().x) > 0.85
	var valid_left := col_left != null and absf(col_left.get_normal().x) > 0.85
	
	if valid_right and not valid_left:
		return Vector2.LEFT
	elif valid_left and not valid_right:
		return Vector2.RIGHT
		
	return Vector2.ZERO

func get_active_wall_normal() -> Vector2:
	var current_normal := detect_wall_normal()
	if current_normal != Vector2.ZERO:
		return current_normal
	if wall_coyote_timer > 0.0:
		return last_wall_normal
	return Vector2.ZERO

func can_perform_wall_bounce() -> bool:
	if not can_wall_bounce or is_on_floor():
		return false
		
	var normal := get_active_wall_normal()
	if normal == Vector2.ZERO:
		return false
		
	if absf(velocity.x) > WALL_JUMP_SPEED and signf(velocity.x) == signf(normal.x):
		return false
		
	return true

func trigger_wall_bounce_feedback() -> void:
	apply_squash(0.75, 1.28, 0.15)
	AudioManager.play_sfx(jump_sfx, 1.0, jump_pitch - 0.12, jump_pitch + 0.12, 0.22)
	max_fall_speed = 0.0

# --- FEEDBACK VISUAL E ÁUDIO ---

func _update_squash_and_tilt(delta: float, jumped_buffer: bool) -> void:
	var is_wall_bouncing: bool = state_machine.current_state == state_machine.states.get("WallBounce")
	var did_ground_jump := ((jumped_buffer and velocity.y < 0.0) or (not is_on_floor() and was_on_floor and velocity.y < 0.0)) and not is_wall_bouncing

	if did_ground_jump:
		apply_squash(0.78, 1.25, 0.15)
		AudioManager.play_sfx(jump_sfx, 1.0, jump_pitch - 0.12, jump_pitch + 0.12, 0.22)
		max_fall_speed = 0.0
		
	elif is_on_floor() and not was_on_floor:
		var impact_ratio := clampf(max_fall_speed / 900.0, 0.0, 1.0)
		var stretch_x := lerpf(1.15, 1.38, impact_ratio)
		var squash_y := lerpf(0.85, 0.66, impact_ratio)
		apply_squash(stretch_x, squash_y, 0.16)
		
		var land_db := lerpf(-12.0, 0.0, impact_ratio)
		AudioManager.play_sfx(land_sfx, land_db, 0.9, 1.1)
		max_fall_speed = 0.0

	was_on_floor = is_on_floor()

	var target_tilt := clampf(velocity.x / 800.0, -1.0, 1.0) * deg_to_rad(8.0)
	animated_sprite.rotation = lerp_angle(animated_sprite.rotation, target_tilt, 18.0 * delta)

func _on_sprite_frame_changed() -> void:
	if not is_on_floor():
		return
	var anim := animated_sprite.animation
	if (anim == "run" or anim == "walk") and animated_sprite.frame in footstep_frames:
		var speed_ratio := clampf(absf(velocity.x) / MAX_SPEED_CAP, 0.0, 1.0)
		var base_pitch := lerpf(footstep_min_pitch, footstep_max_pitch, speed_ratio)
		var step_db := lerpf(-12.0, -5.0, speed_ratio)
		
		AudioManager.play_sfx(footstep_sfx, step_db, base_pitch - 0.15, base_pitch + 0.15, 0.12)

func apply_squash(mult_x: float, mult_y: float, duration := 0.15) -> void:
	if squash_tween and squash_tween.is_valid():
		squash_tween.kill()

	animated_sprite.scale = Vector2(base_sprite_scale.x * mult_x, base_sprite_scale.y * mult_y)
	squash_tween = create_tween()
	squash_tween.tween_property(animated_sprite, "scale", base_sprite_scale, duration)\
		.set_trans(Tween.TRANS_BACK)\
		.set_ease(Tween.EASE_OUT)

func apply_gravity(delta: float, max_g : float = MAX_GRAVITY) -> void:
	velocity.y = min(delta * GRAVITY + velocity.y, max_g)

func update_camera(delta: float) -> void:
	var target_offset := 0.0
	var direction := 0

	if absf(velocity.x) > CAMERA_DEADZONE:
		direction = int(signf(velocity.x))
		target_offset = direction * LOOK_AHEAD_DISTANCE

	var smoothing := CAMERA_SMOOTHING

	if direction != 0 and last_camera_direction != 0:
		if direction != last_camera_direction:
			smoothing = DIRECTION_CHANGE_SMOOTHING

	camera_offset_x = lerpf(camera_offset_x, target_offset, 1.0 - exp(-smoothing * delta))
	camera.position.x = camera_offset_x

	if direction != 0:
		last_camera_direction = direction

func _on_invulnerable_timer_timeout() -> void:
	invulnerable = false

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _on_air_slide_delay_timer_timeout() -> void:
	pass

func register_parry_target(enemy: Node2D) -> void:
	if not parry_targets.has(enemy):
		parry_targets.append(enemy)

func unregister_parry_target(enemy: Node2D) -> void:
	parry_targets.erase(enemy)

func try_parry() -> void:
	parry_targets = parry_targets.filter(func(e: Node2D) -> bool: return is_instance_valid(e) and not e.is_dead)
	
	if parry_targets.is_empty():
		can_parry = false
		parry_cooldown_timer.start()
		return
	
	var enemy: Node2D = parry_targets.pop_front()
	var enemy_pos: Vector2 = enemy.global_position
	enemy.on_parried()
	
	var bounce_dir := (global_position - enemy_pos).normalized()
	velocity.x = bounce_dir.x * 250.0
	velocity.y = -380.0
	apply_squash(0.75, 1.30, 0.16)
