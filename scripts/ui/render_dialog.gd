extends Control
## "Renderizar vídeo" (tecla G ou botão no painel): escolhe a música, o formato, os
## quadros por segundo, a qualidade e o arquivo de saída, e grava a cena atual num MP4.
## A gravação roda em outro processo (video_render.gd), com janela própria; aqui o
## modal acompanha o progresso pelo status e mostra o resultado. As escolhas ficam em
## main.settings.render (settings.cfg).

const Style := preload("res://scripts/ui/style.gd")
const VideoRender := preload("res://scripts/video_render.gd")
const Presets := preload("res://scripts/presets.gd")

const PANEL_W := 600.0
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
var _format: OptionButton
var _fps: OptionButton
var _quality: OptionButton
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
	_eyebrow = Style.eyebrow("MP4  ·  H.264  ·  AAC", 0.45)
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
		if path.get_extension().to_lower() != "mp4":
			path += ".mp4"
		_output_path = path
		main.settings.render.folder = path.get_base_dir()
		_refresh_setup())
	add_child(_save_dialog)
	gui_input.connect(_on_gui_input)


func _build_setup(root: VBoxContainer) -> void:
	_setup_box = VBoxContainer.new()
	_setup_box.add_theme_constant_override("separation", 12)
	root.add_child(_setup_box)

	var audio_row := _row(_setup_box, "Música")
	_audio_label = _value(audio_row)
	_button(audio_row, "Escolher…", func() -> void:
		_audio_dialog.filters = PackedStringArray([AUDIO_FILTERS[0] + " ; " + tr("Áudio")])
		_audio_dialog.popup_centered())
	_length_label = _value(_row(_setup_box, "Duração"))
	_scene_label = _value(_row(_setup_box, "Cena"))

	_format = OptionButton.new()
	for f: Dictionary in VideoRender.FORMATS:
		_format.add_item(f.label)
	_format.item_selected.connect(func(i: int) -> void:
		main.settings.render.format = i
		_output_path = ""
		_refresh_setup())
	_row(_setup_box, "Formato").add_child(_format)
	_format.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_fps = OptionButton.new()
	for f: int in VideoRender.FPS_OPTIONS:
		_fps.add_item("%d fps" % f)
	_fps.item_selected.connect(func(i: int) -> void:
		main.settings.render.fps = i
		_refresh_setup())
	_row(_setup_box, "Quadros por segundo").add_child(_fps)
	_fps.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_quality = OptionButton.new()
	for q: String in VideoRender.QUALITIES:
		_quality.add_item(q)
	_quality.item_selected.connect(func(i: int) -> void:
		main.settings.render.quality = i
		_refresh_setup())
	_row(_setup_box, "Qualidade").add_child(_quality)
	_quality.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var est_row := _row(_setup_box, "")
	_estimate = _value(est_row)
	_estimate.add_theme_color_override("font_color", Style.ink(0.45))

	var out_row := _row(_setup_box, "Salvar em")
	_output_label = _value(out_row)
	_button(out_row, "Alterar…", func() -> void:
		_save_dialog.filters = PackedStringArray(["*.mp4 ; MP4"])
		_save_dialog.current_dir = _output_folder()
		_save_dialog.current_file = _default_output().get_file()
		_save_dialog.popup_centered())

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
		_format.select(clampi(int(main.settings.render.format), 0, VideoRender.FORMATS.size() - 1))
		_fps.select(clampi(int(main.settings.render.fps), 0, VideoRender.FPS_OPTIONS.size() - 1))
		_quality.select(clampi(int(main.settings.render.quality), 0, VideoRender.QUALITIES.size() - 1))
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
	var mb := event as InputEventMouseButton
	if mb and mb.pressed:
		close()
		accept_event()


# --- Configuração --------------------------------------------------------------

func _set_audio(path: String) -> void:
	_audio_path = path
	_audio_length = main.analyzer.file_length(path)
	_output_path = ""
	_refresh_setup()


func _size() -> Vector2i:
	return VideoRender.FORMATS[_format.selected].size


func _fps_value() -> int:
	return VideoRender.FPS_OPTIONS[_fps.selected]


func _output_folder() -> String:
	var folder: String = main.settings.render.folder
	if folder == "" or not DirAccess.dir_exists_absolute(folder):
		folder = OS.get_system_dir(OS.SYSTEM_DIR_MOVIES).path_join("KRUXVOX")
	return folder


## "<música> - 9x16.mp4" na pasta escolhida, sem sobrescrever um vídeo existente.
func _default_output() -> String:
	var base := _audio_path.get_file().get_basename() if _audio_path != "" else "KRUXVOX"
	var s := _size()
	var tag := "16x9" if s.x > s.y else ("9x16" if s.x < s.y else "1x1")
	if s.x >= 3840 or s.y >= 3840:
		tag += "-4k"
	var folder := _output_folder()
	var path := folder.path_join("%s - %s.mp4" % [base, tag])
	var n := 2
	while FileAccess.file_exists(path):
		path = folder.path_join("%s - %s (%d).mp4" % [base, tag, n])
		n += 1
	return path


func _refresh_setup() -> void:
	_title.text = tr("Renderizar vídeo")
	_audio_label.text = _audio_path.get_file() if _audio_path != "" else tr("nenhuma música escolhida")
	_length_label.text = _fmt(_audio_length) if _audio_length > 0.0 else "—"
	_scene_label.text = main.scene_label()
	if _output_path == "":
		_output_path = _default_output()
	_output_label.text = _output_path
	_output_label.tooltip_text = _output_path
	var kbps := VideoRender.bitrate_kbps(_size(), _fps_value(), _quality.selected)
	var text := "%.1f Mbps" % (kbps / 1000.0)
	if _audio_length > 0.0:
		var mb := (kbps + VideoRender.AUDIO_KBPS) * _audio_length / 8.0 / 1000.0
		text += "  ·  " + tr("~%d MB") % roundi(mb)
	_estimate.text = text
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
		"bitrate_kbps": VideoRender.bitrate_kbps(size, fps, _quality.selected),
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
		_run_text.text = tr("Finalizando o MP4…")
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
	_setup_box.visible = mode == Mode.SETUP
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
	if what == NOTIFICATION_TRANSLATION_CHANGED and _title and mode == Mode.SETUP:
		_refresh_setup()
