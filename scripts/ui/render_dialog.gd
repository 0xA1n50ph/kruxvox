extends Control
## "Renderizar vídeo" (tecla G ou botão no painel): escolhe a música, o formato, a
## resolução, os quadros por segundo, a qualidade e o arquivo de saída, e grava a cena
## atual num vídeo. "Opções avançadas" (recolhível) escolhe contêiner, codecs, encoder,
## bitrate e keyframes.
## A gravação roda em outro processo (video_render.gd), com janela própria; aqui o
## modal acompanha o progresso pelo status e mostra o resultado. As escolhas ficam em
## main.settings.render (settings.cfg).

const Style := preload("res://scripts/ui/style.gd")
const VideoRender := preload("res://scripts/video_render.gd")
const Presets := preload("res://scripts/presets.gd")

const PANEL_W := 640.0
const LABEL_W := 170.0
const AUDIO_FILTERS := ["*.wav, *.ogg, *.mp3"]

enum Mode { SETUP, RUNNING, DONE, FAILED }

var main: Node
var mode := Mode.SETUP

var _audio_path := ""
var _audio_length := 0.0
var _output_path := ""
var _pid := -1
var _cancel_ms := -1
var _poll_ms := 0
var _last_status := {}

var _title: Label
var _eyebrow: Label
var _setup_box: VBoxContainer
var _run_box: VBoxContainer
var _result_box: VBoxContainer
var _audio_label: Label
var _length_label: Label
var _scene_label: Label
var _scroll: ScrollContainer
var _scroll_margin: MarginContainer
var _format: OptionButton
var _resolution: OptionButton
var _fps: OptionButton
var _quality: OptionButton
var _adv_button: Button
var _adv_box: VBoxContainer
var _container: OptionButton
var _vcodec: OptionButton
var _encoder: OptionButton
var _bitrate_mode: OptionButton
var _bitrate_spin: SpinBox
var _keyint: OptionButton
var _acodec: OptionButton
var _audio_kbps: OptionButton
var _codec_hint: Label
var _chev_open := Style.chevron(Style.ink(0.5))
var _chev_closed := Style.chevron(Style.ink(0.5), true)
var _estimate: Label
var _output_label: Label
var _setup_error: Label
var _bar: ProgressBar
var _run_text: Label
var _result_text: Label
var _result_path: Label
var _footer: HBoxContainer
var _primary: Button
var _secondary: Button
var _open_folder: Button
var _open_video: Button
var _esc_hint: Control
var _audio_dialog: FileDialog
var _save_dialog: FileDialog


func setup(m: Node) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	theme = Style.theme(14)

	var dim := ColorRect.new()
	dim.color = Color(Style.BG.darkened(0.6), 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_W, 0)
	panel.add_theme_stylebox_override("panel", Style.box(Style.BG, Style.ink(0.1), 1, Style.RADIUS + 2, 32, 28))
	center.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	panel.add_child(root)

	# Cabeçalho (como nas Configurações): rótulo técnico, título, tecla Esc.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 6)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	_eyebrow = Style.eyebrow("", 0.45)
	_eyebrow.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	titles.add_child(_eyebrow)
	_title = Label.new()
	_title.add_theme_font_override("font", Style.font(500, false, -1))
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", Style.INK)
	titles.add_child(_title)
	var esc := HBoxContainer.new()
	esc.add_theme_constant_override("separation", 8)
	esc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header.add_child(esc)
	esc.add_child(Style.keycap("Esc"))
	var hint := Label.new()
	hint.text = "fechar"
	hint.add_theme_color_override("font_color", Style.ink(0.4))
	hint.add_theme_font_size_override("font_size", 12)
	esc.add_child(hint)
	_esc_hint = esc

	_build_setup(root)
	_build_running(root)
	_build_result(root)

	root.add_child(HSeparator.new())
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 8)
	_footer.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(_footer)
	_open_folder = _button(_footer, "Mostrar na pasta", func() -> void:
		OS.shell_show_in_file_manager(_output_path))
	_open_folder.theme_type_variation = "GhostButton"
	_open_video = _button(_footer, "Abrir vídeo", func() -> void: OS.shell_open(_output_path))
	_open_video.theme_type_variation = "GhostButton"
	_secondary = _button(_footer, "Cancelar", _on_secondary)
	_secondary.theme_type_variation = "GhostButton"
	_primary = _button(_footer, "Renderizar", _on_primary)
	_primary.theme_type_variation = "PrimaryButton"
	_primary.custom_minimum_size.x = 140

	_audio_dialog = FileDialog.new()
	_audio_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_audio_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_audio_dialog.use_native_dialog = true
	_audio_dialog.file_selected.connect(_set_audio)
	add_child(_audio_dialog)
	_save_dialog = FileDialog.new()
	_save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_save_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_save_dialog.use_native_dialog = true
	_save_dialog.file_selected.connect(func(path: String) -> void:
		var ext := _ext()
		if path.get_extension().to_lower() != ext:
			path += "." + ext
		_output_path = path
		main.settings.render.folder = path.get_base_dir()
		_refresh_setup())
	add_child(_save_dialog)
	gui_input.connect(_on_gui_input)


func _build_setup(root: VBoxContainer) -> void:
	# Com as opções avançadas abertas o conteúdo passa da altura da janela: rola.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_scroll)
	_scroll_margin = MarginContainer.new()
	_scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_scroll_margin)
	_setup_box = VBoxContainer.new()
	_setup_box.add_theme_constant_override("separation", 12)
	_scroll_margin.add_child(_setup_box)
	_setup_box.minimum_size_changed.connect(_fit_scroll)

	var audio_row := _row(_setup_box, "Música")
	_audio_label = _value(audio_row)
	_button(audio_row, "Escolher…", func() -> void:
		_audio_dialog.filters = PackedStringArray([AUDIO_FILTERS[0] + " ; " + tr("Áudio")])
		_audio_dialog.popup_centered())
	_length_label = _value(_row(_setup_box, "Duração"))
	_scene_label = _value(_row(_setup_box, "Cena"))

	_format = _option(_setup_box, "Formato", VideoRender.ASPECTS.map(func(f: Dictionary) -> String: return f.label),
		"format", true)
	_resolution = _option(_setup_box, "Resolução", VideoRender.RESOLUTIONS.map(func(r: Dictionary) -> String: return r.label),
		"resolution", true)
	_fps = _option(_setup_box, "Quadros por segundo", VideoRender.FPS_OPTIONS.map(func(f: int) -> String: return "%d fps" % f),
		"fps", false)
	_quality = _option(_setup_box, "Qualidade", VideoRender.QUALITIES, "quality", false)
	var est_row := _row(_setup_box, "")
	_estimate = _value(est_row)
	_estimate.add_theme_color_override("font_color", Style.ink(0.45))

	var out_row := _row(_setup_box, "Salvar em")
	_output_label = _value(out_row)
	_button(out_row, "Alterar…", func() -> void:
		var c: Dictionary = VideoRender.CONTAINERS[_container.selected]
		_save_dialog.filters = PackedStringArray(["*.%s ; %s" % [c.ext, c.label]])
		_save_dialog.current_dir = _output_folder()
		_save_dialog.current_file = _default_output().get_file()
		_save_dialog.popup_centered())

	_build_advanced()

	var note := Label.new()
	note.text = ("A gravação abre uma janela própria e leva mais tempo que a música: cada quadro "
		+ "é gerado por inteiro, sem perder nenhum. Usa a cena atual, do jeito que está agora.")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Style.ink(0.4))
	_setup_box.add_child(note)
	_setup_error = Label.new()
	_setup_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_setup_error.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_setup_error.add_theme_color_override("font_color", Style.DANGER)
	_setup_error.visible = false
	_setup_box.add_child(_setup_error)


## Acordeão "Opções avançadas": contêiner, codecs, encoder, bitrate e keyframes.
func _build_advanced() -> void:
	_adv_button = Button.new()
	_adv_button.theme_type_variation = "FoldButton"
	_adv_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_adv_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_adv_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_adv_button.focus_mode = Control.FOCUS_NONE
	_setup_box.add_child(HSeparator.new())
	_setup_box.add_child(_adv_button)
	_adv_box = VBoxContainer.new()
	_adv_box.add_theme_constant_override("separation", 12)
	_setup_box.add_child(_adv_box)
	_adv_button.pressed.connect(func() -> void:
		_adv_box.visible = not _adv_box.visible
		main.settings.render.advanced = 1 if _adv_box.visible else 0
		_update_adv_button())

	_container = _option(_adv_box, "Contêiner", VideoRender.CONTAINERS.map(func(c: Dictionary) -> String: return c.label),
		"container", true)
	_vcodec = _option(_adv_box, "Codec de vídeo", VideoRender.VIDEO_CODECS.map(func(c: Dictionary) -> String: return c.label),
		"vcodec", false)
	_encoder = _option(_adv_box, "Encoder", VideoRender.ENCODERS, "encoder", false)

	var rate_row := _row(_adv_box, "Bitrate de vídeo")
	_bitrate_mode = OptionButton.new()
	for m: String in VideoRender.BITRATE_MODES:
		_bitrate_mode.add_item(m)
	_bitrate_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bitrate_mode.item_selected.connect(func(i: int) -> void:
		main.settings.render.bitrate_mode = i
		if i == 1:
			# Manual parte do automático atual, arredondado.
			_bitrate_spin.set_value_no_signal(maxf(1.0, round(_auto_kbps() / 1000.0)))
			main.settings.render.bitrate_mbps = int(_bitrate_spin.value)
		_refresh_setup())
	rate_row.add_child(_bitrate_mode)
	_bitrate_spin = SpinBox.new()
	_bitrate_spin.min_value = 1
	_bitrate_spin.max_value = VideoRender.MAX_MANUAL_MBPS
	_bitrate_spin.step = 1
	_bitrate_spin.suffix = "Mbps"
	_bitrate_spin.custom_minimum_size.x = 130
	_bitrate_spin.value_changed.connect(func(v: float) -> void:
		main.settings.render.bitrate_mbps = int(v)
		_refresh_setup())
	rate_row.add_child(_bitrate_spin)

	_keyint = _option(_adv_box, "Intervalo de keyframes",
		VideoRender.KEYINT_OPTIONS.map(func(k: int) -> String: return "%d s" % k), "keyint", false)
	_keyint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # textos em _sync_options
	_acodec = _option(_adv_box, "Codec de áudio", VideoRender.AUDIO_CODECS.map(func(c: Dictionary) -> String: return c.label),
		"acodec", false)
	_audio_kbps = _option(_adv_box, "Bitrate de áudio",
		VideoRender.AUDIO_KBPS_OPTIONS.map(func(k: int) -> String: return "%d kbps" % k), "audio_kbps", false)
	_audio_kbps.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

	_codec_hint = Label.new()
	_codec_hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_codec_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_codec_hint.add_theme_font_size_override("font_size", 12)
	_codec_hint.add_theme_color_override("font_color", Style.ink(0.45))
	_adv_box.add_child(_codec_hint)


func _update_adv_button() -> void:
	_adv_button.text = tr("Opções avançadas").to_upper()
	_adv_button.icon = _chev_open if _adv_box.visible else _chev_closed


## A área rolável cresce com o conteúdo até caber na janela (cabeçalho e rodapé fora).
func _fit_scroll() -> void:
	if _scroll == null:
		return
	var limit := maxf(200.0, get_viewport_rect().size.y - 260.0)
	var content := _setup_box.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = minf(content, limit)
	# Com rolagem, abre espaço para a barra não encostar nos controles.
	_scroll_margin.add_theme_constant_override("margin_right", 14 if content > limit else 0)


func _build_running(root: VBoxContainer) -> void:
	_run_box = VBoxContainer.new()
	_run_box.add_theme_constant_override("separation", 10)
	root.add_child(_run_box)
	var info := Label.new()
	info.text = "A prévia aparece na janela de renderização. Dá para continuar usando o KRUXVOX, mas a gravação fica mais lenta."
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_color_override("font_color", Style.ink(0.6))
	info.add_theme_font_size_override("font_size", 13)
	_run_box.add_child(info)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.0001
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 4
	_run_box.add_child(_bar)
	_run_text = Label.new()
	_run_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_run_text.add_theme_font_override("font", Style.font(400, true))
	_run_text.add_theme_font_size_override("font_size", 12)
	_run_text.add_theme_color_override("font_color", Style.ink(0.7))
	_run_box.add_child(_run_text)


func _build_result(root: VBoxContainer) -> void:
	_result_box = VBoxContainer.new()
	_result_box.add_theme_constant_override("separation", 8)
	root.add_child(_result_box)
	_result_text = Label.new()
	_result_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_text.add_theme_color_override("font_color", Style.ink(0.8))
	_result_box.add_child(_result_text)
	_result_path = Label.new()
	_result_path.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_result_path.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_result_path.add_theme_font_override("font", Style.font(400, true))
	_result_path.add_theme_font_size_override("font_size", 12)
	_result_path.add_theme_color_override("font_color", Style.ink(0.5))
	_result_box.add_child(_result_path)


# --- Abrir / fechar ------------------------------------------------------------

func open() -> void:
	if mode == Mode.SETUP or mode == Mode.DONE or mode == Mode.FAILED:
		mode = Mode.SETUP
		var playing: String = main.analyzer.playing_file()
		if _audio_path == "" and playing != "":
			_set_audio(playing)
		_output_path = ""
		var r: Dictionary = main.settings.render
		for pair: Array in [[_format, "format"], [_resolution, "resolution"], [_fps, "fps"],
				[_quality, "quality"], [_container, "container"], [_vcodec, "vcodec"],
				[_encoder, "encoder"], [_bitrate_mode, "bitrate_mode"], [_keyint, "keyint"],
				[_acodec, "acodec"], [_audio_kbps, "audio_kbps"]]:
			var opt: OptionButton = pair[0]
			opt.select(clampi(int(r[pair[1]]), 0, opt.item_count - 1))
		_bitrate_spin.set_value_no_signal(clampi(int(r.bitrate_mbps), 1, VideoRender.MAX_MANUAL_MBPS))
		_adv_box.visible = int(r.advanced) != 0
		_update_adv_button()
		_setup_error.visible = false
		_refresh_setup()
	_show_mode()
	visible = true
	_primary.grab_focus()


## Esc / clique fora: fecha, exceto durante a gravação (aí o modal fica, para não
## perder o progresso de vista; cancelar é explícito).
func close() -> void:
	if mode == Mode.RUNNING:
		return
	visible = false
	main.save_settings()


func is_running() -> bool:
	return mode == Mode.RUNNING


func _on_gui_input(event: InputEvent) -> void:
	# Só clique fecha: a roda do mouse que sobra da rolagem (no fim da lista) também
	# chega aqui como InputEventMouseButton e não deve fechar o modal.
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		close()
		accept_event()


# --- Configuração --------------------------------------------------------------

func _set_audio(path: String) -> void:
	_audio_path = path
	_audio_length = main.analyzer.file_length(path)
	_output_path = ""
	_refresh_setup()


func _size() -> Vector2i:
	return VideoRender.video_size(_format.selected, _resolution.selected)


func _fps_value() -> int:
	return VideoRender.FPS_OPTIONS[_fps.selected]


func _ext() -> String:
	return VideoRender.CONTAINERS[_container.selected].ext


func _codec() -> Dictionary:
	return VideoRender.VIDEO_CODECS[_vcodec.selected]


func _auto_kbps() -> int:
	return VideoRender.bitrate_kbps(_size(), _fps_value(), _quality.selected, _vcodec.selected)


## Bitrate do vídeo que vai para a tarefa (0 para codecs sem bitrate).
func _video_kbps() -> int:
	if not _codec().bitrate:
		return 0
	if _bitrate_mode.selected == 1:
		return int(_bitrate_spin.value) * 1000
	return _auto_kbps()


func _audio_kbps_value() -> int:
	var a: Dictionary = VideoRender.AUDIO_CODECS[_acodec.selected]
	return VideoRender.AUDIO_KBPS_OPTIONS[_audio_kbps.selected] if a.bitrate else int(a.kbps)


## Mantém as escolhas compatíveis entre si: codecs que o contêiner aceita, encoder que
## existe para o codec, campos que não se aplicam desligados.
func _sync_options() -> void:
	var c: Dictionary = VideoRender.CONTAINERS[_container.selected]
	_restrict(_vcodec, VideoRender.VIDEO_CODECS, c.video, "vcodec")
	_restrict(_acodec, VideoRender.AUDIO_CODECS, c.audio, "acodec")
	var codec := _codec()
	_encoder.set_item_disabled(VideoRender.Encoder.GPU, not codec.gpu)
	_encoder.set_item_disabled(VideoRender.Encoder.CPU, not codec.cpu)
	if _encoder.is_item_disabled(_encoder.selected):
		_encoder.select(VideoRender.Encoder.AUTO)
		main.settings.render.encoder = VideoRender.Encoder.AUTO
	_bitrate_mode.disabled = not codec.bitrate
	_bitrate_spin.editable = codec.bitrate and _bitrate_mode.selected == 1
	_bitrate_spin.visible = codec.bitrate and _bitrate_mode.selected == 1
	_keyint.disabled = not codec.bitrate   # ProRes e FFV1: todo quadro é keyframe
	_audio_kbps.disabled = not VideoRender.AUDIO_CODECS[_acodec.selected].bitrate
	# Qualidade só vale no bitrate automático (ou como perfil do ProRes).
	_quality.disabled = (codec.bitrate and _bitrate_mode.selected == 1) or codec.id == "ffv1"
	for i in VideoRender.KEYINT_OPTIONS.size():
		_keyint.set_item_text(i, tr("a cada %d s") % VideoRender.KEYINT_OPTIONS[i])


func _restrict(opt: OptionButton, list: Array, allowed: Array, key: String) -> void:
	for i in list.size():
		opt.set_item_disabled(i, not list[i].id in allowed)
	if opt.is_item_disabled(opt.selected):
		for i in list.size():
			if not opt.is_item_disabled(i):
				opt.select(i)
				main.settings.render[key] = i
				break


func _codec_hint_text() -> String:
	var codec := _codec()
	match codec.id:
		"h264":
			return tr("H.264 toca em qualquer aparelho e é aceito por todas as plataformas.")
		"hevc":
			return tr("HEVC: arquivo menor na mesma qualidade. Só pela placa de vídeo; alguns aparelhos e editores antigos não abrem.")
		"av1":
			return tr("AV1: o mais eficiente, aceito por YouTube e navegadores. Pela CPU é bem mais lento.")
		"prores":
			return tr("ProRes: para editar (Premiere, DaVinci, Final Cut). A Qualidade escolhe o perfil: Máxima = 4444, Alta = 422 HQ, Média = 422, Leve = LT. Arquivos muito grandes.")
		"ffv1":
			return tr("FFV1: sem nenhuma perda (RGB), para arquivar ou editar. Arquivos enormes; poucos players abrem.")
	return ""


func _output_folder() -> String:
	var folder: String = main.settings.render.folder
	if folder == "" or not DirAccess.dir_exists_absolute(folder):
		folder = OS.get_system_dir(OS.SYSTEM_DIR_MOVIES).path_join("KRUXVOX")
	return folder


## "<música> - 9x16.mp4" na pasta escolhida, sem sobrescrever um vídeo existente.
func _default_output() -> String:
	var base := _audio_path.get_file().get_basename() if _audio_path != "" else "KRUXVOX"
	var tag: String = VideoRender.ASPECTS[_format.selected].tag + VideoRender.RESOLUTIONS[_resolution.selected].tag
	var ext := _ext()
	var folder := _output_folder()
	var path := folder.path_join("%s - %s.%s" % [base, tag, ext])
	var n := 2
	while FileAccess.file_exists(path):
		path = folder.path_join("%s - %s (%d).%s" % [base, tag, n, ext])
		n += 1
	return path


func _refresh_setup() -> void:
	_sync_options()
	_title.text = tr("Renderizar vídeo")
	_audio_label.text = _audio_path.get_file() if _audio_path != "" else tr("nenhuma música escolhida")
	_length_label.text = _fmt(_audio_length) if _audio_length > 0.0 else "—"
	_scene_label.text = main.scene_label()
	if _output_path == "":
		_output_path = _default_output()
	elif _output_path.get_extension().to_lower() != _ext():
		_output_path = _output_path.get_basename() + "." + _ext()
	_output_label.text = _output_path
	_output_label.tooltip_text = _output_path
	var size := _size()
	var kbps := VideoRender.estimate_kbps(size, _fps_value(), _quality.selected, _vcodec.selected, _video_kbps())
	var text := "%d × %d  ·  " % [size.x, size.y]
	text += ("%.1f Mbps" if _codec().bitrate else "~%.0f Mbps") % (kbps / 1000.0)
	if _audio_length > 0.0:
		var mb := (kbps + _audio_kbps_value()) * _audio_length / 8.0 / 1000.0
		text += "  ·  " + (tr("~%d MB") % roundi(mb) if mb < 1000.0 else tr("~%.1f GB") % (mb / 1000.0))
	_estimate.text = text
	_eyebrow.text = "%s  ·  %s  ·  %s" % [VideoRender.CONTAINERS[_container.selected].label,
		_codec().short, VideoRender.AUDIO_CODECS[_acodec.selected].short]
	_codec_hint.text = _codec_hint_text()
	_update_adv_button()
	_fit_scroll.call_deferred()
	_primary.disabled = _audio_length <= 0.0


func _start() -> void:
	var ffmpeg := VideoRender.ffmpeg_path()
	if ffmpeg == "":
		_show_setup_error(tr("O ffmpeg não foi encontrado. Ele vem com o instalador do KRUXVOX; rodando pelo código, coloque-o em tools/ffmpeg/ffmpeg.exe."))
		return
	if _audio_length <= 0.0:
		_show_setup_error(tr("Escolha uma música (.wav, .ogg ou .mp3)."))
		return
	if not _folder_writable(_output_path.get_base_dir()):
		_show_setup_error(tr("Não foi possível gravar em %s. Escolha outra pasta em Salvar em.") % _output_path.get_base_dir())
		return
	var size := _size()
	var fps := _fps_value()
	var job := {
		"audio": _audio_path,
		"start": 0.0,
		"duration": _audio_length,
		"width": size.x,
		"height": size.y,
		"fps": fps,
		"quality": _quality.selected,
		"vcodec": _codec().id,
		"encoder": _encoder.selected,
		"bitrate_kbps": _video_kbps(),
		"keyint": VideoRender.KEYINT_OPTIONS[_keyint.selected],
		"acodec": VideoRender.AUDIO_CODECS[_acodec.selected].id,
		"audio_kbps": _audio_kbps_value(),
		"output": _output_path,
		"language": int(main.settings.general.language),
		"scene_name": main.scene_name,
		"recipe_json": Presets.to_json(main.state),
		"analysis": main.audio.duplicate(),
	}
	_pid = VideoRender.launch(job)
	if _pid <= 0:
		_show_setup_error(tr("Não foi possível abrir o processo de renderização."))
		return
	main.save_settings()
	mode = Mode.RUNNING
	_cancel_ms = -1
	_last_status = {}
	_bar.value = 0.0
	_run_text.text = tr("Abrindo a janela de renderização…")
	_show_mode()


## Cria a pasta, se preciso, e confere que dá para gravar nela.
func _folder_writable(folder: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(folder) != OK and not DirAccess.dir_exists_absolute(folder):
		return false
	var probe := folder.path_join(".kruxvox-write-test")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(probe)
	return true


func _show_setup_error(text: String) -> void:
	_setup_error.text = text
	_setup_error.visible = true


# --- Acompanhamento ------------------------------------------------------------

func _process(_delta: float) -> void:
	if mode != Mode.RUNNING:
		return
	var now := Time.get_ticks_msec()
	if now - _poll_ms < 250:
		return
	_poll_ms = now
	var st := VideoRender.read_status()
	if not st.is_empty():
		_last_status = st
	var state := str(_last_status.get("state", ""))
	var running := OS.is_process_running(_pid)
	if state == "done" and not running:
		_finish(true, "")
	elif state == "failed":
		_finish(false, str(_last_status.get("message", "")))
		if running:
			OS.kill(_pid)
	elif state == "cancelled" or (_cancel_ms > 0 and not running):
		if running:
			return   # o filho está saindo; espera para conferir o arquivo
		# Garantia: o processo filho já apaga o vídeo parcial, mas pode ter sido morto antes.
		if FileAccess.file_exists(_output_path):
			DirAccess.remove_absolute(_output_path)
		mode = Mode.SETUP
		_refresh_setup()
		_show_mode()
	elif not running:
		_finish(false, tr("A janela de renderização fechou antes de terminar."))
	else:
		if _cancel_ms > 0 and now - _cancel_ms > 4000:
			OS.kill(_pid)   # não respondeu ao pedido de cancelamento
		_update_progress()


func _update_progress() -> void:
	var p := float(_last_status.get("progress", 0.0))
	_bar.value = p
	var state := str(_last_status.get("state", ""))
	if state == "encoding":
		_run_text.text = tr("Finalizando o vídeo…")
		return
	if state == "":
		return
	var text := "%d%%  ·  %d / %d" % [int(p * 100.0), int(_last_status.get("frame", 0)), int(_last_status.get("frames", 0))]
	var eta := float(_last_status.get("eta", -1.0))
	if eta >= 0.0:
		text += "  ·  " + tr("~%s restantes") % _fmt(eta)
	_run_text.text = text


func _finish(ok: bool, message: String) -> void:
	mode = Mode.DONE if ok else Mode.FAILED
	if ok:
		_result_text.text = tr("O vídeo foi gravado.")
		_result_path.text = _output_path
	else:
		_result_text.text = message if message != "" else tr("A renderização falhou.")
		_result_path.text = ""
	_show_mode()
	visible = true


func cancel_render() -> void:
	if mode != Mode.RUNNING or _cancel_ms > 0:
		return
	VideoRender.request_cancel()
	_cancel_ms = Time.get_ticks_msec()
	_run_text.text = tr("Cancelando…")


## O app principal fechou no meio da gravação: cancela o processo filho.
func _exit_tree() -> void:
	if mode == Mode.RUNNING and _pid > 0 and OS.is_process_running(_pid):
		VideoRender.request_cancel()
		OS.kill(_pid)


# --- Estados -------------------------------------------------------------------

func _show_mode() -> void:
	_scroll.visible = mode == Mode.SETUP
	_run_box.visible = mode == Mode.RUNNING
	_result_box.visible = mode == Mode.DONE or mode == Mode.FAILED
	_open_folder.visible = mode == Mode.DONE
	_open_video.visible = mode == Mode.DONE
	_esc_hint.visible = mode != Mode.RUNNING
	match mode:
		Mode.SETUP:
			_title.text = tr("Renderizar vídeo")
			_secondary.visible = true
			_secondary.text = tr("Cancelar")
			_primary.visible = true
			_primary.text = tr("Renderizar")
		Mode.RUNNING:
			_title.text = tr("Renderizando vídeo")
			_secondary.visible = true
			_secondary.text = tr("Cancelar renderização")
			_primary.visible = false
		Mode.DONE:
			_title.text = tr("Vídeo pronto")
			_secondary.visible = false
			_primary.visible = true
			_primary.text = tr("Fechar")
		Mode.FAILED:
			_title.text = tr("A renderização falhou")
			_secondary.visible = false
			_primary.visible = true
			_primary.text = tr("Fechar")


func _on_primary() -> void:
	match mode:
		Mode.SETUP:
			_start()
		Mode.DONE, Mode.FAILED:
			mode = Mode.SETUP
			close()


func _on_secondary() -> void:
	if mode == Mode.RUNNING:
		cancel_render()
	else:
		close()


# --- Peças ---------------------------------------------------------------------

## Linha com rótulo e OptionButton ligado a main.settings.render[key]. `new_name`:
## a escolha muda o nome do arquivo de saída (formato, resolução, contêiner).
func _option(parent: Container, label: String, items: Array, key: String, new_name: bool) -> OptionButton:
	var opt := OptionButton.new()
	for item: String in items:
		opt.add_item(item)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.item_selected.connect(func(i: int) -> void:
		main.settings.render[key] = i
		if new_name:
			_output_path = ""
		_refresh_setup())
	_row(parent, label).add_child(opt)
	return opt


func _row(parent: Container, label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.custom_minimum_size.y = 30
	parent.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = LABEL_W
	l.add_theme_color_override("font_color", Style.ink(0.72))
	row.add_child(l)
	return row


func _value(row: HBoxContainer) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.add_theme_color_override("font_color", Style.ink(0.9))
	row.add_child(l)
	return l


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _fmt(sec: float) -> String:
	var s := int(ceil(sec))
	return "%d:%02d" % [s / 60, s % 60]


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _codec_hint and mode == Mode.SETUP:
		_refresh_setup()
	elif what == NOTIFICATION_RESIZED:
		_fit_scroll()
