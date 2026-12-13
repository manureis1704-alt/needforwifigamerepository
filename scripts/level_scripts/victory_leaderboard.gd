extends CanvasLayer

@export_group("Navegação e Áudio")
@export_file("*.tscn") var main_menu_path: String = "res://scenes/levels/menu.tscn"
@export var victory_music: AudioStream
@export var music_volume_db: float = 0.0
@export var submit_sfx: AudioStream

@export_group("SilentWolf API")
@export var api_key: String = ""
@export var game_id: String = ""
@export var leaderboard_name: String = "main"

@export_group("Estilo Visual")
@export var custom_font: Font
@export var title_font_size: int = 48
@export var list_font_size: int = 26

const LOCAL_BOARD_PATH := "user://leaderboard.cfg"

# Nós de UI e Áudio (criados ou reaproveitados automaticamente)
var title_label: Label
var status_label: Label
var name_input: LineEdit
var scores_container: VBoxContainer
var fade_rect: ColorRect
var music_player: AudioStreamPlayer

var submitted_name: String = ""
var has_submitted: bool = false
var is_exiting: bool = false

func _ready() -> void:
	Engine.time_scale = 1.0
	
	# Para o cronômetro da run e pausa a música das fases
	if GameManager.has_method("stop_run"):
		GameManager.stop_run()
	if AudioManager.has_method("pause_music"):
		AudioManager.pause_music()
		
	_configure_silent_wolf()
	_build_and_position_ui()
	_setup_audio()
	
	var final_time: float = GameManager.total_run_time if "total_run_time" in GameManager else 0.0
	title_label.text = "TEMPO FINAL: " + _format_time(final_time)
	status_label.text = "DIGITE SEU NOME E APERTE [ENTER]"
	
	name_input.text_submitted.connect(_on_name_submitted)
	
	# Aguarda 2 frames para estabilizar a tela antes do fade-in
	await get_tree().process_frame
	await get_tree().process_frame
	
	_start_victory_music()
	
	var fade_in: Tween = create_tween()
	fade_in.tween_property(fade_rect, "color:a", 0.0, 0.35)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await fade_in.finished
	
	name_input.grab_focus()
	await _sw_fetch_top10()

func _configure_silent_wolf() -> void:
	if api_key == "" or game_id == "":
		push_warning("Preencha api_key e game_id no Inspector de VictoryLeaderboard!")
		return
		
	SilentWolf.configure({
		"api_key": api_key,
		"game_id": game_id,
		"log_level": 1
	})

# ==============================================================================
# 1. MONTAGEM E POSICIONAMENTO AUTOMÁTICO DA INTERFACE
# ==============================================================================

func _build_and_position_ui() -> void:
	var main_vbox := VBoxContainer.new()
	main_vbox.name = "MainLayout"
	main_vbox.set_anchors_preset(Control.PRESET_CENTER)
	main_vbox.custom_minimum_size = Vector2(680, 540)
	main_vbox.offset_left = -340
	main_vbox.offset_right = 340
	main_vbox.offset_top = -270
	main_vbox.offset_bottom = 270
	main_vbox.add_theme_constant_override("separation", 16)
	add_child(main_vbox)
	
	# 1. Título com o Tempo Final
	title_label = _reparent_or_create("TitleLabel", Label, main_vbox) as Label
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", title_font_size)
	title_label.add_theme_color_override("font_color", Color("#D4AF37")) # Dourado
	_apply_font(title_label)
	
	# 2. Subtítulo / Instrução / Colocação
	status_label = _reparent_or_create("StatusLabel", Label, main_vbox) as Label
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", maxi(18, list_font_size - 2))
	status_label.add_theme_color_override("font_color", Color("#EFE3C8")) # Marfim
	_apply_font(status_label)
	
	# 3. Caixa de Texto para o Nome
	var input_center := CenterContainer.new()
	main_vbox.add_child(input_center)
	
	name_input = _reparent_or_create("NameInput", LineEdit, input_center) as LineEdit
	name_input.custom_minimum_size = Vector2(380, 54)
	name_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_input.placeholder_text = "SEU APELIDO..."
	name_input.max_length = 12
	name_input.add_theme_font_size_override("font_size", list_font_size + 2)
	_apply_font(name_input)
	
	# Linha divisória visual
	var sep := HSeparator.new()
	sep.modulate = Color(1, 1, 1, 0.25)
	main_vbox.add_child(sep)
	
	# Cabeçalho da Tabela
	var header := Label.new()
	header.text = "RANKING GLOBAL — TOP 10"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", list_font_size)
	header.add_theme_color_override("font_color", Color("#B8BCC4")) # Prata
	_apply_font(header)
	main_vbox.add_child(header)
	
	# 4. Lista Alinhada de Tempos
	scores_container = _reparent_or_create("ScoresContainer", VBoxContainer, main_vbox) as VBoxContainer
	scores_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scores_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scores_container.add_theme_constant_override("separation", 8)
	
	# 5. Cortina de Fade (sempre por último para ficar por cima de tudo)
	fade_rect = _get_or_create_node("FadeRect", ColorRect) as ColorRect
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	move_child(fade_rect, get_child_count() - 1)

func _get_or_create_node(node_name: String, node_type: Variant) -> Node:
	var existing: Node = get_node_or_null(node_name)
	if existing:
		return existing
	var created: Node = node_type.new()
	created.name = node_name
	add_child(created)
	return created

func _reparent_or_create(node_name: String, node_type: Variant, new_parent: Node) -> Node:
	var existing: Node = get_node_or_null(node_name)
	if existing:
		existing.reparent(new_parent)
		return existing
	var created: Node = node_type.new()
	created.name = node_name
	new_parent.add_child(created)
	return created

func _apply_font(ctrl: Control) -> void:
	if custom_font:
		ctrl.add_theme_font_override("font", custom_font)

# ==============================================================================
# 2. MÚSICA
# ==============================================================================

func _setup_audio() -> void:
	music_player = _get_or_create_node("VictoryMusic", AudioStreamPlayer) as AudioStreamPlayer
	music_player.bus = "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	
	if victory_music:
		if "loop" in victory_music:
			victory_music.loop = true
		elif victory_music is AudioStreamWAV:
			victory_music.loop_mode = AudioStreamWAV.LOOP_FORWARD
		music_player.stream = victory_music
		
	if not music_player.finished.is_connected(_on_music_finished):
		music_player.finished.connect(_on_music_finished)

func _on_music_finished() -> void:
	if not is_exiting and is_instance_valid(music_player):
		music_player.play()

func _start_victory_music() -> void:
	if not is_instance_valid(music_player) or not music_player.stream:
		return
	music_player.volume_db = -30.0
	music_player.play()
	var music_tween: Tween = create_tween()
	music_tween.tween_property(music_player, "volume_db", music_volume_db, 0.6)

# ==============================================================================
# 3. SILENTWOLF API + FALLBACK LOCAL
# ==============================================================================

func _on_name_submitted(raw_text: String) -> void:
	if has_submitted:
		return
	has_submitted = true
	name_input.editable = false
	name_input.release_focus()
	
	var clean_name: String = raw_text.strip_edges().to_upper()
	if clean_name == "":
		clean_name = "JOGADOR"
	submitted_name = clean_name
	
	if submit_sfx and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx(submit_sfx, 2.0, 0.98, 1.02)
		
	var final_time: float = GameManager.total_run_time if "total_run_time" in GameManager else 0.0
	_save_local_score(clean_name, final_time)
	
	status_label.text = "ENVIANDO TEMPO..."
	
	if api_key != "" and game_id != "":
		# Salva negativo para que o menor tempo seja o maior número ("Highest")
		var inverted_score: float = -final_time
		
		var save_res: Dictionary = await SilentWolf.Scores.save_score(clean_name, inverted_score, leaderboard_name).sw_save_score_complete
		if save_res.get("success", false):
			var pos_res: Dictionary = await SilentWolf.Scores.get_score_position(inverted_score, leaderboard_name).sw_get_position_complete
			var rank: int = int(pos_res.get("position", 0))
			
			await _sw_fetch_top10()
			
			if rank > 0:
				status_label.text = "SUA COLOCAÇÃO: #%d — APERTE [ESPAÇO] PARA SAIR" % rank
			else:
				status_label.text = "SALVO! APERTE [ESPAÇO] PARA VOLTAR AO MENU"
			return
			
	# Fallback caso esteja sem internet ou sem chaves configuradas
	_render_local_board()
	status_label.text = "SALVO LOCALMENTE! APERTE [ESPAÇO] PARA SAIR"

func _sw_fetch_top10() -> void:
	_show_loading_message("Carregando ranking global...")
	
	if api_key == "" or game_id == "":
		_render_local_board()
		return
		
	var sw_result: Dictionary = await SilentWolf.Scores.get_scores(10, leaderboard_name).sw_get_scores_complete
	if not sw_result.get("success", false):
		_render_local_board()
		return
		
	var items: Array = sw_result.get("scores", [])
	var entries: Array[Dictionary] = []
	
	for i: int in range(items.size()):
		var item: Dictionary = items[i]
		var p_name: String = str(item.get("player_name", ""))
		# absf desinverte o sinal negativo e evita "-00:00.00" se o tempo for 0
		var real_time: float = absf(float(item.get("score", 0.0)))
		entries.append({
			"rank": i + 1,
			"name": p_name if p_name != "" else "ANONIMO",
			"time": real_time
		})
		
	_populate_rows(entries)

# ==============================================================================
# 4. RENDERIZAÇÃO DAS LINHAS ALINHADAS DO RANKING
# ==============================================================================

func _show_loading_message(msg: String) -> void:
	for child: Node in scores_container.get_children():
		child.queue_free()
	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", list_font_size)
	lbl.add_theme_color_override("font_color", Color("#EFE3C8"))
	_apply_font(lbl)
	scores_container.add_child(lbl)

func _populate_rows(entries: Array[Dictionary]) -> void:
	for child: Node in scores_container.get_children():
		child.queue_free()
		
	if entries.is_empty():
		_show_loading_message("Nenhum tempo registrado ainda. Seja o 1º!")
		return
		
	for entry: Dictionary in entries:
		var rank: int = entry["rank"]
		var p_name: String = entry["name"]
		var time_val: float = entry["time"]
		
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		
		var row_color := Color("#EFE3C8") # Marfim
		if submitted_name != "" and p_name == submitted_name:
			row_color = Color("#008B5E") # Verde-esmeralda (sua própria run!)
		elif rank == 1:
			row_color = Color("#D4AF37") # Dourado
		elif rank == 2:
			row_color = Color("#B8BCC4") # Prata
		elif rank == 3:
			row_color = Color("#B87333") # Bronze
			
		# Coluna 1: Posição
		var rank_lbl := Label.new()
		rank_lbl.text = "#%d" % rank
		rank_lbl.custom_minimum_size.x = 75
		rank_lbl.add_theme_font_size_override("font_size", list_font_size)
		rank_lbl.add_theme_color_override("font_color", row_color)
		_apply_font(rank_lbl)
		row.add_child(rank_lbl)
		
		# Coluna 2: Nome
		var name_lbl := Label.new()
		name_lbl.text = p_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.add_theme_font_size_override("font_size", list_font_size)
		name_lbl.add_theme_color_override("font_color", row_color)
		_apply_font(name_lbl)
		row.add_child(name_lbl)
		
		# Coluna 3: Tempo alinhado à direita
		var time_lbl := Label.new()
		time_lbl.text = _format_time(time_val)
		time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		time_lbl.custom_minimum_size.x = 165
		time_lbl.add_theme_font_size_override("font_size", list_font_size)
		time_lbl.add_theme_color_override("font_color", row_color)
		_apply_font(time_lbl)
		row.add_child(time_lbl)
		
		scores_container.add_child(row)

# ==============================================================================
# 5. PERSISTÊNCIA LOCAL E SAÍDA PARA O MENU
# ==============================================================================

func _save_local_score(p_name: String, time_sec: float) -> void:
	var list: Array[Dictionary] = _load_local_scores()
	list.append({"name": p_name, "time": time_sec})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] < b["time"])
	if list.size() > 10:
		list.resize(10)
		
	var cfg := ConfigFile.new()
	for i: int in range(list.size()):
		cfg.set_value("local", "name_" + str(i), list[i]["name"])
		cfg.set_value("local", "time_" + str(i), list[i]["time"])
	cfg.save(LOCAL_BOARD_PATH)

func _load_local_scores() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var cfg := ConfigFile.new()
	if cfg.load(LOCAL_BOARD_PATH) != OK:
		return list
	for i: int in range(10):
		if cfg.has_section_key("local", "name_" + str(i)):
			list.append({
				"rank": i + 1,
				"name": cfg.get_value("local", "name_" + str(i), "---"),
				"time": cfg.get_value("local", "time_" + str(i), 999.99)
			})
	return list

func _render_local_board() -> void:
	_populate_rows(_load_local_scores())

func _format_time(seconds: float) -> String:
	var mins: int = int(seconds) / 60
	var secs: float = fmod(seconds, 60.0)
	return "%02d:%05.2f" % [mins, secs]

func _process(_delta: float) -> void:
	if is_exiting or not has_submitted:
		return
		
	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept"):
		if main_menu_path == "":
			push_warning("Defina o Main Menu Path no Inspector de VictoryLeaderboard!")
			return
			
		is_exiting = true
		var out_tween: Tween = create_tween()
		out_tween.tween_property(fade_rect, "color:a", 1.0, 0.3)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if is_instance_valid(music_player) and music_player.playing:
			out_tween.parallel().tween_property(music_player, "volume_db", -40.0, 0.3)
			
		await out_tween.finished
		if is_instance_valid(music_player):
			music_player.stop()
		get_tree().call_deferred("change_scene_to_file", main_menu_path)
