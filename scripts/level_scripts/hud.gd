extends CanvasLayer

@onready var health_display: TextureRect = $Control/Health
@onready var speed_display: TextureRect = $Control/Speed
@onready var current_ammo_rect: TextureRect = $Control/Current_Ammo
@onready var damage_flash: ColorRect = $Control/ColorRect
@onready var mags_label: Label = $Control/MagsLabel
@onready var tension_overlay: TextureRect = $Control/TensionOverlay
@onready var clock_rect: TextureRect = $Control/Clock
@onready var clock_arrow: TextureRect = $Control/Arrow

@export var health_textures: Array[Texture2D] = []
@export var speed_textures: Array[Texture2D] = []
@export var current_ammo_textures: Array[Texture2D] = []
@export var player: CharacterBody2D

@export_group("Audio")
@export var tick_sfx: AudioStream
@export var normal_volume_db: float = 0.0
@export var low_time_volume_db: float = 5.0
@export var low_time_pitch: float = 1.25

signal time_expired

@export var max_time := 20.0
@export var arrow_angle_offset := 0.0
var time_left := 10.0
var is_expired := false
var last_second := 10

var flash_tween: Tween
var shake_tween: Tween
var pulse_tween: Tween

func _ready() -> void:
	last_second = int(ceil(time_left))
	tension_overlay.modulate.a = 0.0
	update_clock()
	
	if not player:
		player = get_tree().get_first_node_in_group("player")
	if not player:
		return
		
	player.health_changed.connect(update_health)
	player.damage_taken.connect(play_damage_flash)
	player.damage_taken.connect(shake_camera)
	update_health(player.current_health)
	
	var shotgun := player.get_node_or_null("Shotgun")
	if not shotgun:
		shotgun = player.get_node_or_null("WeaponHolder/Shotgun")
	if shotgun:
		shotgun.ammo_updated.connect(update_ammo_display)
		update_ammo_display(shotgun.current_ammo, shotgun.reserve_mags)

func update_health(current_health: int) -> void:
	current_health = clampi(current_health, 0, 3)
	health_display.texture = health_textures[current_health]

func update_velocity() -> void:
	if not is_instance_valid(player):
		return
	var speed: float = abs(player.velocity.x)
	var current_level: int

	if speed == 0:
		current_level = 0
	elif speed < 300:
		current_level = 1
	elif speed < 500:
		current_level = 2
	elif speed < 800:
		current_level = 3
	else:
		current_level = 4

	speed_display.texture = speed_textures[current_level]

func update_ammo_display(current_ammo: int, reserve_mags: int) -> void:
	if current_ammo >= 0 and current_ammo < current_ammo_textures.size():
		current_ammo_rect.texture = current_ammo_textures[current_ammo]
	
	mags_label.text = str(reserve_mags)

func update_clock(delta: float = 0.0, snap: bool = false) -> void:
	if not clock_arrow:
		return
	var ratio := clampf(time_left / max_time, 0.0, 1.0)
	var target_angle := arrow_angle_offset - (90.0 * (1.0 - ratio))
	
	if snap:
		clock_arrow.rotation_degrees = target_angle
	else:
		# 180°/s acompanha a contagem normal (4.5°/s) sem atraso e suaviza os bônus de tempo
		clock_arrow.rotation_degrees = move_toward(clock_arrow.rotation_degrees, target_angle, 180.0 * delta)

func _process(delta: float) -> void:
	update_velocity()
	if is_expired:
		return
		
	time_left = maxf(0.0, time_left - delta)
	update_clock(delta)
	
	if time_left <= 0.0:
		is_expired = true
		time_expired.emit()
		return
		
	var current_second: int = int(ceil(time_left))
	var second_dropped: bool = current_second < last_second
	if second_dropped:
		last_second = current_second
	
	if time_left < 5.0:
		if clock_arrow:
			clock_arrow.modulate = Color.RED
		if second_dropped:
			trigger_tension_pulse()
			if tick_sfx and AudioManager.has_method("play_sfx"):
				AudioManager.play_sfx(tick_sfx, low_time_volume_db, low_time_pitch - 0.02, low_time_pitch + 0.02)
	else:
		if clock_arrow:
			clock_arrow.modulate = Color.WHITE
		tension_overlay.modulate.a = move_toward(tension_overlay.modulate.a, 0.0, 2.0 * delta)
		if second_dropped and tick_sfx and AudioManager.has_method("play_sfx"):
			AudioManager.play_sfx(tick_sfx, normal_volume_db, 0.98, 1.02)

func trigger_tension_pulse() -> void:
	if pulse_tween and pulse_tween.is_valid():
		pulse_tween.kill()
	
	tension_overlay.modulate.a = 0.45
	pulse_tween = create_tween().set_parallel(true)
	
	pulse_tween.tween_property(tension_overlay, "modulate:a", 0.15, 0.3)\
		.set_trans(Tween.TRANS_QUAD)\
		.set_ease(Tween.EASE_OUT)
			
	if clock_arrow:
		clock_arrow.scale = Vector2(1.2, 1.2)
		pulse_tween.tween_property(clock_arrow, "scale", Vector2.ONE, 0.3)\
			.set_trans(Tween.TRANS_QUAD)\
			.set_ease(Tween.EASE_OUT)

func add_time(amount: float) -> void:
	time_left = minf(max_time, time_left + amount)
	last_second = int(ceil(time_left))

func play_damage_flash() -> void:
	if flash_tween and flash_tween.is_running():
		flash_tween.kill()

	damage_flash.color.a = 0.0
	flash_tween = create_tween()
	flash_tween.tween_property(damage_flash, "color:a", 0.35, 0.06)
	flash_tween.tween_property(damage_flash, "color:a", 0.0, 0.2)

func shake_camera(strength: float = 20.0, duration: float = 0.2) -> void:
	if shake_tween and shake_tween.is_running():
		shake_tween.kill()

	player.camera.offset = Vector2.ZERO
	shake_tween = create_tween()

	for i in range(4):
		var random_offset := Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		)
		shake_tween.tween_property(player.camera, "offset", random_offset, duration / 8.0)

	shake_tween.tween_property(player.camera, "offset", Vector2.ZERO, duration / 8.0)
