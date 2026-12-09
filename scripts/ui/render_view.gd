extends Control
## Janela do processo de renderização (video_render.gd): prévia do vídeo à esquerda,
## progresso à direita e "Cancelar". Fechar a janela também cancela.

signal cancel_requested

const Style := preload("res://scripts/ui/style.gd")

var _render: Node
var _title: Label
var _detail: Label
var _bar: ProgressBar
var _percent: Label
var _eta: Label
var _error: Label
var _cancel: Button


func setup(render: Node, preview: Texture2D) -> void:
	_render = render
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Style.theme(14)

	var bg := ColorRect.new()
	bg.color = Style.BG.darkened(0.35)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	margin.add_child(row)

	# Prévia (o próprio quadro do vídeo, reduzido).
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = 1.6
	frame.add_theme_stylebox_override("panel", Style.box(Color.BLACK, Style.ink(0.1), 1, Style.RADIUS, 1, 1))
	row.add_child(frame)
	var tex := TextureRect.new()
	tex.texture = preview
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(tex)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	row.add_child(col)
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 8)
	col.add_child(brand)
	brand.add_child(Style.Mark.new(12.0))
	brand.add_child(Style.wordmark(10, 0.55))
	_title = Label.new()
	_title.text = "Renderizando vídeo"
	_title.add_theme_font_override("font", Style.font(500, false, -1))
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", Style.INK)
	col.add_child(_title)
	_detail = Label.new()
	_detail.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_theme_font_override("font", Style.font(400, true))
	_detail.add_theme_font_size_override("font_size", 12)
	_detail.add_theme_color_override("font_color", Style.ink(0.55))
	col.add_child(_detail)
	refresh_detail()

	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	col.add_child(gap)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.0001
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 4
	col.add_child(_bar)
	var nums := HBoxContainer.new()
	col.add_child(nums)
	_percent = Label.new()
	_percent.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_percent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_percent.add_theme_font_override("font", Style.font(500, true))
	_percent.add_theme_font_size_override("font_size", 12)
	_percent.add_theme_color_override("font_color", Style.ink(0.85))
	nums.add_child(_percent)
	_eta = Label.new()
	_eta.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_eta.add_theme_font_override("font", Style.font(400, true))
	_eta.add_theme_font_size_override("font_size", 12)
	_eta.add_theme_color_override("font_color", Style.ink(0.5))
	nums.add_child(_eta)

	_error = Label.new()
	_error.visible = false
	_error.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.add_theme_color_override("font_color", Style.DANGER)
	col.add_child(_error)

	var hint := Label.new()
	hint.text = "O vídeo é gerado quadro a quadro, sem perder nenhum, mesmo que esta janela fique lenta."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Style.ink(0.38))
	col.add_child(hint)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(buttons)
	_cancel = Button.new()
	_cancel.text = "Cancelar"
	_cancel.theme_type_variation = "DangerButton"
	_cancel.pressed.connect(func() -> void: cancel_requested.emit())
	buttons.add_child(_cancel)
	refresh()


## Música, tamanho, fps e codec; o encoder aparece quando o ffmpeg já foi escolhido.
func refresh_detail() -> void:
	var job: Dictionary = _render.job
	var line := "%d × %d  ·  %d fps  ·  %s" % [int(job.width), int(job.height), int(job.fps),
		str(job.get("output", "")).get_extension().to_upper()]
	if _render.encoder_name != "":
		line += "  ·  " + _render.encoder_name
	if int(job.bitrate_kbps) > 0:
		line += "  ·  %.0f Mbps" % (int(job.bitrate_kbps) / 1000.0)
	_detail.text = str(job.audio).get_file() + "\n" + line


func refresh() -> void:
	var p: float = _render.progress()
	_bar.value = p
	if _render.is_encoding():
		_title.text = tr("Finalizando o vídeo…")
		_percent.text = "100%"
		_eta.text = ""
		return
	_percent.text = "%d%%  ·  %d / %d" % [int(p * 100.0), _render.frames_done, _render.frames_total]
	var eta: float = _render.eta()
	_eta.text = tr("~%s restantes") % _fmt(eta) if eta >= 0.0 else ""


func show_error(text: String) -> void:
	_title.text = tr("A renderização falhou")
	_error.text = text
	_error.visible = true
	_cancel.text = tr("Fechar")
	for c in _cancel.pressed.get_connections():
		_cancel.pressed.disconnect(c.callable)
	_cancel.pressed.connect(func() -> void: get_tree().quit())


func _fmt(sec: float) -> String:
	var s := int(ceil(sec))
	return "%d:%02d" % [s / 60, s % 60]
