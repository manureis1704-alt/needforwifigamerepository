extends Node2D

signal ammo_updated(current_ammo: int, reserve_mags: int)

@export var ORBIT_DISTANCE := 25.0
@export var AIM_SMOOTHNESS := 25.0
@export var RECOIL_FORCE := 250.0
@export var SPREAD_ANGLE := 12.0

@export var KICKBACK_DISTANCE := 14.0
@export var RECOVERY_SPEED := 90.0 

@export var SHAKE_STRENGTH := 9.0
@export var SHAKE_DURATION := 0.12
var shake_tween: Tween

@export var MAX_AMMO := 3
@export var STARTING_MAGS := 4
@export var RELOAD_TIME := 1.0

var current_ammo := MAX_AMMO
var reserve_mags := STARTING_MAGS
var can_shoot := true
var is_reloading := false

var visual_angle := 0.0
var current_orbit := 25.0
var recoil_tilt := 0.0
var reload_spin := 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var muzzle: Marker2D = $Muzzle
@onready var shoot_timer: Timer = $Timer
@onready var muzzle_flash: CPUParticles2D = $MuzzleFlash
@export var PROJECTILE_SCENE: PackedScene
@onready var player: CharacterBody2D = get_parent()

# --- SFXs ---
@export_group("Audio")
@export var shoot_sfx: AudioStream
@export var empty_sfx: AudioStream
@export var reload_sfx: AudioStream
@export_range(0.4, 1.2, 0.02) var shoot_pitch := 0.72

func _ready() -> void:
	sprite.position.x = ORBIT_DISTANCE
	emit_signal.call_deferred("ammo_updated", current_ammo, reserve_mags)

func _process(delta: float) -> void:
	var direction = get_global_mouse_position() - global_position
	var target_angle = direction.angle()

	global_rotation = target_angle

	visual_angle = lerp_angle(visual_angle, target_angle, AIM_SMOOTHNESS * delta)
	
	current_orbit = move_toward(current_orbit, ORBIT_DISTANCE, RECOVERY_SPEED * delta)
	recoil_tilt = move_toward(recoil_tilt, 0.0, 12.0 * delta)
	sprite.scale.x = move_toward(sprite.scale.x, 1.0, 8.0 * delta)
	
	var rel_angle = angle_difference(global_rotation, visual_angle)
	
	sprite.position = Vector2.RIGHT.rotated(rel_angle) * current_orbit
	sprite.rotation = rel_angle + recoil_tilt + reload_spin

	var target_scale_y = -1.0 if cos(visual_angle) < 0 else 1.0
	sprite.scale.y = move_toward(sprite.scale.y, target_scale_y, 15.0 * delta)
	
	if Input.is_action_pressed("shoot") and can_shoot and not is_reloading:
		if current_ammo > 0:
			can_shoot = false
			shoot_timer.start()
			shoot()
		elif reserve_mags > 0:
			try_reload()
		elif Input.is_action_just_pressed("shoot"):
			# Clique seco só ao apertar o botão quando não sobrou nenhum pente
			AudioManager.play_sfx(empty_sfx, -1.0, 1.15, 1.30)

func shoot() -> void:
	current_ammo -= 1
	ammo_updated.emit(current_ammo, reserve_mags)

	# Tiro grave e pesado
	AudioManager.play_sfx(shoot_sfx, 10.5, shoot_pitch - 0.04, shoot_pitch + 0.04)

	sprite.position.x = ORBIT_DISTANCE - KICKBACK_DISTANCE 
	sprite.rotation = deg_to_rad(-18.0)
	sprite.scale = Vector2(0.75, 1.3)

	var base_direction = Vector2.RIGHT.rotated(global_rotation)
	var spread = deg_to_rad(SPREAD_ANGLE)
	var angles = [-spread, 0.0, spread]

	for angle in angles:
		var projectile = PROJECTILE_SCENE.instantiate()
		var direction = base_direction.rotated(angle)

		get_tree().current_scene.add_child(projectile)
		projectile.global_position = muzzle.global_position
		projectile.setup(direction)

	muzzle_flash.restart()
	muzzle_flash.emitting = true

	if player.state_machine.current_state == player.state_machine.states["AirSlide"]:
		player.state_machine.change_state("Airborne")
	player.velocity += -base_direction * RECOIL_FORCE
	if player.has_method("apply_squash"):
		player.apply_squash(1.22, 0.80, 0.12)

	apply_screen_shake(base_direction)

func try_reload() -> void:
	if is_reloading or current_ammo == MAX_AMMO or reserve_mags <= 0:
		return
	
	is_reloading = true
	AudioManager.play_sfx(reload_sfx, 0.0, 0.95, 1.05)
	
	var tween = create_tween().set_parallel(true)
	tween.tween_property(sprite, "position:x", ORBIT_DISTANCE - 8.0, RELOAD_TIME * 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_property(sprite, "rotation", TAU, RELOAD_TIME * 0.85).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	
	await get_tree().create_timer(RELOAD_TIME).timeout
	
	sprite.rotation = 0.0
	sprite.position.x = ORBIT_DISTANCE + 6.0
	sprite.scale = Vector2(1.25, 0.8)
	
	reserve_mags -= 1
	current_ammo = MAX_AMMO
	is_reloading = false
	
	ammo_updated.emit(current_ammo, reserve_mags)

func apply_screen_shake(shoot_dir: Vector2) -> void:
	var camera := get_viewport().get_camera_2d()
	if not camera:
		return

	if shake_tween and shake_tween.is_valid():
		shake_tween.kill()

	camera.offset = -shoot_dir * SHAKE_STRENGTH

	shake_tween = create_tween()
	shake_tween.tween_method(
		func(intensity: float) -> void:
			camera.offset = Vector2(
				randf_range(-intensity, intensity),
				randf_range(-intensity, intensity)
			),
		SHAKE_STRENGTH * 0.6,
		0.0,
		SHAKE_DURATION
	)
	shake_tween.tween_property(camera, "offset", Vector2.ZERO, 0.0)

func _on_timer_timeout() -> void:
	can_shoot = true

func add_mags(amount: int) -> void:
	reserve_mags = maxi(reserve_mags + amount, 4)
	ammo_updated.emit(current_ammo, reserve_mags)
