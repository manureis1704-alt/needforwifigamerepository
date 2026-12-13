extends EnemyBase

enum State { IDLE, CHASE, COOLDOWN }
var current_state = State.IDLE

@onready var detection_timer: Timer = $Timers/DetectionTimer
@onready var cooldown_timer: Timer = $Timers/CooldownTimer
@onready var hitbox: Area2D = $Hitbox
@onready var flip_pivot: Node2D = $FlipPivot
@onready var floor_ray: RayCast2D = $FlipPivot/FloorRay
@onready var wall_ray: RayCast2D = $FlipPivot/WallRay

var target: Node2D = null
var patrol_dir: float = -1.0
var base_sprite_scale: Vector2 = Vector2.ONE
var scale_tween: Tween

@export var patrol_speed: float = 100.0
@export var chase_speed: float = 200.0
@export var damage: int = 1
@export var knockback_force: float = 350.0
@export var GRAVITY: float = 1000.0
@export var MAX_GRAVITY: float = 1800.0

@export_group("Audio")
@export var step_sfx: AudioStream
@export var step_frames: Array[int] = [1, 4]
@export_range(-40.0, 0.0, 0.5) var step_volume_db: float = -18.0

func _ready() -> void:
	super._ready()
	base_sprite_scale = animated_sprite.scale
	animated_sprite.frame_changed.connect(_on_sprite_frame_changed)

func _exit_tree() -> void:
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(delta * GRAVITY + velocity.y, MAX_GRAVITY)

	# Desliza até parar enquanto toca a animação de morte
	if is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		move_and_slide()
		return
		
	match current_state:
		State.IDLE:
			_update_facing(patrol_dir)
			floor_ray.force_raycast_update()
			wall_ray.force_raycast_update()
			
			var hit_wall: bool = wall_ray.is_colliding()
			var hit_ledge: bool = is_on_floor() and not floor_ray.is_colliding()
			
			if hit_wall or hit_ledge:
				patrol_dir *= -1.0
				_update_facing(patrol_dir)
				
			velocity.x = patrol_dir * patrol_speed
			if animated_sprite.animation != "chase":
				animated_sprite.play("chase")
				
		State.COOLDOWN:
			_play_idle_once()
			velocity.x = move_toward(velocity.x, 0.0, 2000.0 * delta)
			
		State.CHASE:
			if is_instance_valid(target):
				var diff_x: float = target.global_position.x - global_position.x
				
				if absf(diff_x) <= 12.0:
					velocity.x = 0.0
					_play_idle_once()
				else:
					var dir_x: float = signf(diff_x)
					patrol_dir = dir_x
					_update_facing(dir_x)
					floor_ray.force_raycast_update()
					wall_ray.force_raycast_update()
					
					var hit_wall: bool = wall_ray.is_colliding()
					var hit_ledge: bool = is_on_floor() and not floor_ray.is_colliding()
					
					if hit_wall or hit_ledge:
						velocity.x = 0.0
						_play_idle_once()
					else:
						velocity.x = dir_x * chase_speed
						if animated_sprite.animation != "chase":
							animated_sprite.play("chase")
	move_and_slide()

func _update_facing(dir_x: float) -> void:
	if dir_x == 0.0:
		return
	animated_sprite.flip_h = dir_x > 0.0
	flip_pivot.scale.x = -dir_x

func _play_idle_once() -> void:
	if animated_sprite.animation != "idle":
		animated_sprite.play("idle")

func _squash_sprite(mult_x: float, mult_y: float, duration: float = 0.14) -> void:
	if scale_tween and scale_tween.is_valid():
		scale_tween.kill()
	animated_sprite.scale = Vector2(base_sprite_scale.x * mult_x, base_sprite_scale.y * mult_y)
	scale_tween = create_tween()
	scale_tween.tween_property(animated_sprite, "scale", base_sprite_scale, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _shake_hud(strength: float, duration: float) -> void:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if not hud and get_tree().current_scene:
		hud = get_tree().current_scene.get_node_or_null("HUD")
	if hud and hud.has_method("shake_camera"):
		hud.shake_camera(strength, duration)

# --- REAÇÃO AO TIRO ---

func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	var was_dead: bool = is_dead
	super.take_damage(amount, knockback)
	
	if not was_dead and not is_dead:
		_squash_sprite(1.25, 0.75, 0.12)
		if knockback != Vector2.ZERO:
			velocity.x = knockback.x * 0.45
		elif is_instance_valid(target):
			velocity.x = -signf(target.global_position.x - global_position.x) * 140.0

# --- ATAQUE & DETECÇÃO ---

func _attack_body(body: Node2D) -> void:
	if is_dead or current_state == State.COOLDOWN:
		return
		
	if body.has_method("take_damage"):
		var push_x: float = signf(body.global_position.x - global_position.x)
		if push_x == 0.0:
			push_x = 1.0 if animated_sprite.flip_h else -1.0
		var knockback: Vector2 = Vector2(push_x, -0.4).normalized() * knockback_force
		
		body.take_damage(damage, knockback)
		
		current_state = State.COOLDOWN
		velocity.x = 0.0
		cooldown_timer.start()

func _on_hitbox_body_entered(body: Node2D) -> void:
	_attack_body(body)

func _on_cooldown_timer_timeout() -> void:
	if not is_inside_tree() or is_dead:
		return
		
	current_state = State.CHASE if is_instance_valid(target) else State.IDLE
	
	for body: Node2D in hitbox.get_overlapping_bodies():
		if body.has_method("take_damage"):
			_attack_body(body)
			break

func _on_detection_area_body_entered(body: Node2D) -> void:
	detection_timer.stop()
	target = body
	if current_state != State.COOLDOWN:
		current_state = State.CHASE

func _on_detection_area_body_exited(_body: Node2D) -> void:
	if is_dead or not is_instance_valid(detection_timer) or not detection_timer.is_inside_tree():
		return
	detection_timer.start()

func _on_detection_timer_timeout() -> void:
	target = null
	if current_state != State.COOLDOWN:
		current_state = State.IDLE

# --- MORTE COM CRUNCH ---

func die() -> void:
	if is_dead:
		return
	is_dead = true
	
	set_collision_layer_value(3, false)
	set_collision_mask_value(2, false)
	hitbox.set_deferred("monitoring", false)
	detection_timer.stop()
	cooldown_timer.stop()
	
	remove_from_group("enemies")
	died.emit(time_bonus)
	
	var knock_dir: float = -1.0 if animated_sprite.flip_h else 1.0
	if is_instance_valid(target):
		knock_dir = signf(global_position.x - target.global_position.x)
		if knock_dir == 0.0:
			knock_dir = 1.0
	velocity = Vector2(knock_dir * 220.0, -160.0)
	
	_squash_sprite(1.35, 0.65, 0.18)
	_shake_hud(11.0, 0.15)
	
	Engine.time_scale = 0.05
	await get_tree().create_timer(0.05, true, false, true).timeout
	if not is_inside_tree():
		return
	Engine.time_scale = 1.0
	
	if animated_sprite.sprite_frames.has_animation("death"):
		animated_sprite.sprite_frames.set_animation_loop("death", false)
		animated_sprite.play("death")
		await animated_sprite.animation_finished
	queue_free()

func _on_sprite_frame_changed() -> void:
	if is_dead or not is_on_floor():
		return
		
	var anim: StringName = animated_sprite.animation
	if (anim == "chase" or anim == "walk" or anim == "run" or anim == "charge") and animated_sprite.frame in step_frames:
		var vol_db: float = step_volume_db
		var player: Node2D = get_tree().get_first_node_in_group("player")
		
		if is_instance_valid(player):
			var dist: float = global_position.distance_to(player.global_position)
			if dist > 650.0:
				return
			vol_db = lerpf(step_volume_db, step_volume_db - 16.0, clampf(dist / 650.0, 0.0, 1.0))
			
		AudioManager.play_sfx(step_sfx, vol_db, 0.75, 0.90)
