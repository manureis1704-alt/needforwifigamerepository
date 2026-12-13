extends EnemyBase

enum State { CEILING, TELEGRAPH, DIVE }
var current_state := State.CEILING

@onready var detection_area: Area2D = $DetectionArea
@onready var parry_area: Area2D = $ParryArea
@onready var contact_area: Area2D = $ContactArea
@onready var explosion_area: Area2D = $ExplosionArea
@onready var telegraph_timer: Timer = $Timers/TelegraphTimer
@onready var explosion_sprite: Sprite2D = $ExplosionSprite

@export var dive_speed := 550.0
@export var explosion_damage := 1
@export var enemy_explosion_damage := 15
@export var knockback_force := 450.0

# --- SFXs ---
@export_group("Audio")
@export var dive_sfx: AudioStream
@export_range(0.4, 2.5, 0.05) var dive_pitch := 1.0
@export var parry_sfx: AudioStream
@export var explode_sfx: AudioStream

var target: Node2D = null
var dive_direction := Vector2.ZERO
var base_sprite_pos := Vector2.ZERO
var base_explosion_scale := Vector2(0.65, 0.65)

func _ready() -> void:
	super._ready()
	base_explosion_scale = explosion_sprite.scale
	explosion_sprite.visible = false
	base_sprite_pos = animated_sprite.position
	
	telegraph_timer.timeout.connect(_on_telegraph_timer_timeout)
	detection_area.body_entered.connect(_on_detection_area_body_entered)
	parry_area.body_entered.connect(_on_parry_area_body_entered)
	parry_area.body_exited.connect(_on_parry_area_body_exited)
	contact_area.body_entered.connect(_on_contact_area_body_entered)
	_play_anim("idle")

func _exit_tree() -> void:
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0

func _physics_process(_delta: float) -> void:
	if is_dead:
		return

	match current_state:
		State.CEILING:
			_play_anim("idle")
			velocity = Vector2.ZERO
			
		State.TELEGRAPH:
			_play_anim("telegraph")
			animated_sprite.position = base_sprite_pos + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0))
			
		State.DIVE:
			_play_anim("chase")
			if is_instance_valid(target):
				dive_direction = (target.global_position - global_position).normalized()
				animated_sprite.flip_h = dive_direction.x < 0
				
			velocity = dive_direction * dive_speed
			move_and_slide()
			
			if get_slide_collision_count() > 0:
				explode()

func _play_anim(anim_name: String) -> void:
	if not animated_sprite or not animated_sprite.sprite_frames:
		return
	if not animated_sprite.sprite_frames.has_animation(anim_name):
		push_warning("Pterodáctilo: animação não encontrada -> " + anim_name)
		return
	if animated_sprite.animation != anim_name or not animated_sprite.is_playing():
		animated_sprite.play(anim_name)

func _on_parry_area_body_entered(body: Node2D) -> void:
	if not is_dead and body.has_method("register_parry_target"):
		body.register_parry_target(self)

func _on_parry_area_body_exited(body: Node2D) -> void:
	if body.has_method("unregister_parry_target"):
		body.unregister_parry_target(self)

func _on_contact_area_body_entered(body: Node2D) -> void:
	if not is_dead and body.has_method("take_damage"):
		explode()

func on_parried() -> void:
	if current_state != State.DIVE:
		return
	if is_dead:
		return
	is_dead = true
	
	AudioManager.play_sfx(parry_sfx, 12.0, 0.96, 1.06)
	
	_disable_all_collisions()
	remove_from_group("enemies")
	time_bonus += 1.5
	died.emit(time_bonus)
	
	animated_sprite.position = base_sprite_pos
	if animated_sprite.sprite_frames.has_animation("parry_died"):
		animated_sprite.sprite_frames.set_animation_loop("parry_died", false)
		animated_sprite.play("parry_died")
	
	_spawn_ultrakill_parry_fx()
	
	_trigger_impact_flash()
	var hud := get_tree().get_first_node_in_group("hud")
	if not hud and get_tree().current_scene:
		hud = get_tree().current_scene.get_node_or_null("HUD")
	if hud and hud.has_method("shake_camera"):
		hud.shake_camera(18.0, 0.22)
	
	Engine.time_scale = 0.02
	await get_tree().create_timer(0.15, true, false, true).timeout
	if not is_inside_tree():
		return
	Engine.time_scale = 1.0
	
	var launch_dir := -dive_direction
	if is_instance_valid(target):
		launch_dir = (global_position - target.global_position).normalized()
	if launch_dir == Vector2.ZERO:
		launch_dir = Vector2(1, -1).normalized()
	launch_dir.y = minf(launch_dir.y, -0.45)
	launch_dir = launch_dir.normalized()
	
	var spin_dir := 1.0 if launch_dir.x >= 0.0 else -1.0
	z_index = 15
	
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "global_position", global_position + launch_dir * 1800.0, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tween.tween_property(animated_sprite, "rotation", TAU * 5.0 * spin_dir, 0.28)
	
	await tween.finished
	queue_free()

func _spawn_ultrakill_parry_fx() -> void:
	var fx_root := Node2D.new()
	
	if is_instance_valid(target):
		fx_root.global_position = global_position.lerp(target.global_position, 0.55)
	else:
		fx_root.global_position = parry_area.global_position
		
	fx_root.z_index = 50
	
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx_root.material = add_mat
	get_parent().add_child(fx_root)
	
	var outer_star := Polygon2D.new()
	outer_star.polygon = PackedVector2Array([
		Vector2(0, -85), Vector2(12, -12),
		Vector2(85, 0),  Vector2(12, 12),
		Vector2(0, 85),  Vector2(-12, 12),
		Vector2(-85, 0), Vector2(-12, -12)
	])
	outer_star.color = Color(1.0, 0.85, 0.1, 1.0)
	outer_star.use_parent_material = true
	fx_root.add_child(outer_star)
	
	var inner_star := Polygon2D.new()
	inner_star.polygon = PackedVector2Array([
		Vector2(0, -45), Vector2(8, -8),
		Vector2(45, 0),  Vector2(8, 8),
		Vector2(0, 45),  Vector2(-8, 8),
		Vector2(-45, 0), Vector2(-8, -8)
	])
	inner_star.color = Color(1.0, 1.0, 0.9, 1.0)
	inner_star.rotation = PI * 0.25
	inner_star.use_parent_material = true
	fx_root.add_child(inner_star)
	
	var ring := Line2D.new()
	var points := PackedVector2Array()
	for i in range(25):
		var angle := (TAU / 24.0) * i
		points.append(Vector2(cos(angle), sin(angle)) * 24.0)
	ring.points = points
	ring.width = 6.0
	ring.default_color = Color(1.0, 0.9, 0.3, 1.0)
	ring.use_parent_material = true
	fx_root.add_child(ring)
	
	fx_root.scale = Vector2(0.15, 0.15)
	var t := fx_root.create_tween().set_parallel(true).set_ignore_time_scale(true)
	t.tween_property(fx_root, "scale", Vector2(0.75, 0.75), 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(outer_star, "rotation", PI * 0.2, 0.18)
	t.tween_property(ring, "scale", Vector2(1.8, 1.8), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(fx_root, "modulate:a", 0.0, 0.14).set_delay(0.06)
	t.chain().tween_callback(fx_root.queue_free)

func _trigger_impact_flash() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(1.0, 0.96, 0.75, 0.45)
	layer.add_child(rect)
	get_tree().root.add_child(layer)
	
	var t := rect.create_tween().set_ignore_time_scale(true)
	t.tween_property(rect, "color:a", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(layer.queue_free)

# --- EXPLOSÃO ---

func die() -> void:
	explode()

func explode() -> void:
	if is_dead:
		return
	is_dead = true
	
	_disable_all_collisions()
	remove_from_group("enemies")
	
	for body in explosion_area.get_overlapping_bodies():
		if body == self or not body.has_method("take_damage"):
			continue
			
		var push_dir = (body.global_position - global_position).normalized()
		if push_dir == Vector2.ZERO:
			push_dir = Vector2.UP
		push_dir.y = minf(push_dir.y, -0.4)
		
		if body is EnemyBase:
			body.take_damage(enemy_explosion_damage, push_dir * knockback_force)
		else:
			body.take_damage(explosion_damage, push_dir * knockback_force)
			
	died.emit(time_bonus)
	animated_sprite.position = base_sprite_pos
	
	AudioManager.play_sfx(explode_sfx, 2.5, 0.85, 0.98)
	
	explosion_sprite.visible = true
	explosion_sprite.z_index = 10
	explosion_sprite.scale = base_explosion_scale * 0.15
	explosion_sprite.modulate.a = 1.0
	
	var exp_tween := create_tween().set_parallel(true)
	exp_tween.tween_property(explosion_sprite, "scale", base_explosion_scale * 1.4, 0.22)\
		.set_trans(Tween.TRANS_EXPO)\
		.set_ease(Tween.EASE_OUT)
	exp_tween.tween_property(explosion_sprite, "modulate:a", 0.0, 0.14).set_delay(0.12)
	
	if animated_sprite.sprite_frames.has_animation("died"):
		animated_sprite.sprite_frames.set_animation_loop("died", false)
		animated_sprite.play("died")
		await animated_sprite.animation_finished
	else:
		await exp_tween.finished
		
	queue_free()

func _disable_all_collisions() -> void:
	velocity = Vector2.ZERO
	telegraph_timer.stop()
	set_collision_layer_value(3, false)
	set_collision_mask_value(1, false)
	set_collision_mask_value(2, false)
	parry_area.set_deferred("monitoring", false)
	contact_area.set_deferred("monitoring", false)
	detection_area.set_deferred("monitoring", false)

# --- IA DE MERGULHO ---

func _on_detection_area_body_entered(body: Node2D) -> void:
	if current_state != State.CEILING or is_dead:
		return
	target = body
	current_state = State.TELEGRAPH
	telegraph_timer.start()

func _on_telegraph_timer_timeout() -> void:
	if is_dead or not is_inside_tree():
		return
	animated_sprite.position = base_sprite_pos
	dive_direction = Vector2.DOWN
	current_state = State.DIVE
	AudioManager.play_sfx(dive_sfx, 2, dive_pitch - 0.08, dive_pitch + 0.08)
