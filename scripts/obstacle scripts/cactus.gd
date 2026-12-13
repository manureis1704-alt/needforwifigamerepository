@tool
extends StaticBody2D

@export_range(1, 50) var spike_count: int = 1:
	set(value):
		spike_count = maxi(1, value)
		_update_strip()

## Quantos pixels cada repetição entra na anterior
@export_range(0.0, 128.0, 1.0) var overlap: float = 16.0:
	set(value):
		overlap = value
		_update_strip()

@export var knockback_force: float = 300.0

@export_storage var _orig_body_size: Vector2 = Vector2.ZERO
@export_storage var _orig_area_size: Vector2 = Vector2.ZERO

func _ready() -> void:
	if Engine.is_editor_hint() and spike_count == 1:
		_sync_base_sizes()
	_update_strip()

func _sync_base_sizes() -> void:
	var body_col: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if body_col and body_col.shape is RectangleShape2D:
		_orig_body_size = body_col.shape.size
		
	var area: Area2D = _get_damage_area()
	if area:
		var area_col: CollisionShape2D = area.get_node_or_null("CollisionShape2D")
		if area_col and area_col.shape is RectangleShape2D:
			_orig_area_size = area_col.shape.size

func _get_damage_area() -> Area2D:
	for child: Node in get_children():
		if child is Area2D:
			return child
	return null

func _update_strip() -> void:
	# Sempre que spike_count for 1 no editor, atualiza a referência com o tamanho atual
	if Engine.is_editor_hint() and spike_count == 1:
		_sync_base_sizes()
	elif _orig_area_size == Vector2.ZERO:
		_sync_base_sizes()
		
	var template: Node2D = get_node_or_null("SpikeUnit")
	if not template:
		return
		
	for child: Node in get_children():
		if child.name.begins_with("SpikeClone_"):
			remove_child(child)
			child.queue_free()
			
	# Usa a largura da caixa vermelha (Area2D) como base para o espaçamento
	var base_w: float = _orig_area_size.x if _orig_area_size.x > 0.0 else 64.0
	var step_x: float = maxf(4.0, base_w - overlap)
	var span_x: float = step_x * (spike_count - 1)
	var start_x: float = -span_x * 0.5
	
	template.position.x = start_x
	for i: int in range(1, spike_count):
		var clone: Node2D = template.duplicate()
		clone.name = "SpikeClone_" + str(i)
		clone.position = Vector2(start_x + i * step_x, template.position.y)
		add_child(clone)
		
	# Estica a caixa interna (StaticBody2D) mantendo a altura compacta
	var body_col: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if body_col and _orig_body_size != Vector2.ZERO:
		var new_body_rect: RectangleShape2D = RectangleShape2D.new()
		new_body_rect.size = Vector2(_orig_body_size.x + span_x, _orig_body_size.y)
		body_col.shape = new_body_rect
		
	# Estica a caixa externa de dano (Area2D) mantendo a altura compacta
	var area: Area2D = _get_damage_area()
	if area:
		var area_col: CollisionShape2D = area.get_node_or_null("CollisionShape2D")
		if area_col and _orig_area_size != Vector2.ZERO:
			var new_area_rect: RectangleShape2D = RectangleShape2D.new()
			new_area_rect.size = Vector2(_orig_area_size.x + span_x, _orig_area_size.y)
			area_col.shape = new_area_rect

func _on_area_2d_body_entered(body: Node2D) -> void:
	if Engine.is_editor_hint():
		return
		
	if body.is_in_group("player") or body.name == "Player":
		if "dead" in body and body.dead:
			return
		if body.has_method("die"):
			body.die()
		elif body.has_method("take_damage"):
			var push_direction: Vector2 = (body.global_position - global_position).normalized()
			push_direction.y = minf(push_direction.y, -0.4)
			body.take_damage(999, push_direction * knockback_force)
