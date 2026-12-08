extends Control
## Menu de configurações (tecla ESC): Geral (idioma, atualizações), Vídeo, Gráficos e Áudio, mais "Sair".
## As linhas são geradas dos esquemas de app_settings.gd e escrevem em main.settings
## (e em main.audio, na parte "Análise do som"). Cada mudança é aplicada na hora;
## o arquivo é salvo ao fechar o menu e ao sair.

const P := preload("res://scripts/params.gd")
const S := preload("res://scripts/scene_schema.gd")
const AppSettings := preload("res://scripts/app_settings.gd")
const Style := preload("res://scripts/ui/style.gd")
const SupportDialog := preload("res://scripts/ui/support_dialog.gd")
const UpdateCheck := preload("res://scripts/update_check.gd")

const PANEL_SIZE := Vector2(720, 620)
const LABEL_W := 250.0

var main: Node
var _bindings: Array[Dictionary] = []
var _tabs: TabContainer
## Seções editadas por cada aba (para "Restaurar padrões").
var _tab_sections: Array[PackedStringArray] = []
var _devices := {}   # "output_device"/"input_device" -> OptionButton
var _back: Button
var _quit_dialog: ConfirmationDialog
var _support: SupportDialog
var _update_text: Label
var _update_check_btn: Button
var _update_get_btn: Button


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
	panel.custom_minimum_size = PANEL_SIZE
	var style := Style.box(Style.BG, Style.ink(0.1), 1, Style.RADIUS + 2, 32, 28)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	panel.add_child(root)

	# Cabeçalho: marca + wordmark pequenos em cima, título grande, tecla Esc à direita.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 6)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 8)
	titles.add_child(brand)
	brand.add_child(Style.Mark.new(12.0))
	brand.add_child(Style.wordmark(10, 0.55))
	var title := Label.new()
	title.text = "Configurações"
	title.add_theme_font_override("font", Style.font(500, false, -1))
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Style.INK)
	titles.add_child(title)
	var esc := HBoxContainer.new()
	esc.add_theme_constant_override("separation", 8)
	esc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header.add_child(esc)
	var hint := Label.new()
	hint.text = "voltar"
	hint.add_theme_color_override("font_color", Style.ink(0.4))
	hint.add_theme_font_size_override("font_size", 12)
	esc.add_child(Style.keycap("Esc"))
	esc.add_child(hint)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)

	var general := _add_tab("Geral", PackedStringArray(["general"]))
	for p: Dictionary in AppSettings.general_schema():
		if p.id == "check_updates":
			_subtitle(general, "ATUALIZAÇÕES")
		_row(general, "general", main.settings.general, p)
	_build_updates(general)
	var video := _add_tab("Vídeo", PackedStringArray(["video"]))
	_build_schema(video, "video", main.settings.video)
	var graphics := _add_tab("Gráficos", PackedStringArray(["graphics"]))
	_build_schema(graphics, "graphics", main.settings.graphics)
	var sound := _add_tab("Áudio", PackedStringArray(["sound", "analysis"]))
	_build_audio(sound)

	root.add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	root.add_child(footer)
	var restore := _button(footer, "Restaurar padrões da aba", _restore_tab_defaults)
	restore.theme_type_variation = "GhostButton"
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	var support := _button(footer, "Apoiar", open_support)
	support.theme_type_variation = "GhostButton"
	support.icon = Style.heart()
	support.tooltip_text = "Apoie o projeto no Ko-fi"
	var quit := _button(footer, "Sair do KRUXVOX", func() -> void: _quit_dialog.popup_centered())
	quit.theme_type_variation = "DangerButton"
	_back = _button(footer, "Voltar", close)
	_back.theme_type_variation = "PrimaryButton"
	_back.custom_minimum_size.x = 120

	_quit_dialog = ConfirmationDialog.new()
	_quit_dialog.title = "Sair"
	_quit_dialog.dialog_text = "Fechar o KRUXVOX?"
	_quit_dialog.ok_button_text = "Sair"
	_quit_dialog.cancel_button_text = "Cancelar"
	_quit_dialog.confirmed.connect(main.quit_app)
	add_child(_quit_dialog)

	_support = SupportDialog.new()
	add_child(_support)
	_support.setup()
	_support.closed.connect(_on_support_closed)


# --- Abrir / fechar ------------------------------------------------------------

func open() -> void:
	main.settings.video.window_mode = AppSettings.window_mode_index(get_window())
	_refresh_devices()
	refresh()
	visible = true
	_back.grab_focus()


## Modal "Apoie o projeto" (Ko-fi), sobre o menu.
func open_support() -> void:
	_support.open()


## Esc: fecha primeiro o modal de apoio, se aberto; senão, o menu.
func escape() -> void:
	if _support.visible:
		_support.close()
	else:
		close()


func _on_support_closed() -> void:
	if visible:
		_back.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	_quit_dialog.hide()
	_support.close()
	main.save_settings()


# --- Construção ----------------------------------------------------------------

func _add_tab(title: String, sections: PackedStringArray) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	_tabs.set_tab_title(_tabs.get_tab_count() - 1, title)
	_tab_sections.append(sections)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 2)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	return box


func _build_schema(parent: VBoxContainer, section: String, values: Dictionary) -> void:
	for p: Dictionary in AppSettings.schema(section):
		_row(parent, section, values, p)


func _build_audio(parent: VBoxContainer) -> void:
	_subtitle(parent, "DISPOSITIVOS")
	_device_row(parent, "output_device", "Saída de som")
	_device_row(parent, "input_device", "Entrada (microfone)")
	_subtitle(parent, "VOLUME")
	_build_schema(parent, "sound", main.settings.sound)
	_subtitle(parent, "ANÁLISE DO SOM (COMO O VISUAL REAGE)")
	_build_schema(parent, "analysis", main.audio)


## Versão atual, resultado da última consulta, "Procurar agora" e, se houver versão
## nova, o botão que abre a página da release.
func _build_updates(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	_update_text = Label.new()
	_update_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_update_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_update_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_update_text.add_theme_color_override("font_color", Style.ink(0.6))
	_update_text.add_theme_font_size_override("font_size", 13)
	row.add_child(_update_text)
	_update_get_btn = _button(row, "Ver novidades e baixar", func() -> void: main.updater.open_release_page())
	_update_get_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_update_check_btn = _button(row, "Procurar agora", func() -> void: main.updater.check())
	_update_check_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main.updater.changed.connect(_refresh_updates)
	_refresh_updates()


func _refresh_updates() -> void:
	var u: UpdateCheck = main.updater
	var text := tr("Versão %s") % UpdateCheck.current_version()
	match u.status:
		UpdateCheck.Status.CHECKING:
			text += "  ·  " + tr("procurando…")
		UpdateCheck.Status.UP_TO_DATE:
			text += "  ·  " + tr("você está na versão mais recente.")
		UpdateCheck.Status.AVAILABLE:
			text += "  ·  " + tr("KRUXVOX %s disponível") % u.latest
		UpdateCheck.Status.FAILED:
			text += "  ·  " + tr("não foi possível consultar o GitHub.")
	_update_text.text = text
	_update_get_btn.visible = u.status == UpdateCheck.Status.AVAILABLE
	_update_check_btn.disabled = u.status == UpdateCheck.Status.CHECKING or not UpdateCheck.allowed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _update_text:
		_refresh_updates()


func _subtitle(parent: Container, text: String) -> void:
	if parent.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = 10
		parent.add_child(gap)
	parent.add_child(Style.eyebrow(text, 0.45))   # já em maiúsculas: a chave é o texto exato


func _row(parent: Container, section: String, values: Dictionary, p: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = 30
	parent.add_child(row)
	var binding := {"section": section, "values": values, "p": p}
	var changed := func(v: Variant) -> void:
		values[p.id] = v
		_on_changed(section, p.id)
	match p.type:
		"float", "int":
			_label(row, p.label)
			var s := HSlider.new()
			s.min_value = p.min
			s.max_value = p.max
			s.step = 1.0 if p.type == "int" else (p.max - p.min) / 100.0
			s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(s)
			var val := Label.new()
			val.custom_minimum_size.x = 56
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			val.add_theme_font_override("font", Style.font(400, true))
			val.add_theme_font_size_override("font_size", 12)
			val.add_theme_color_override("font_color", Style.ink(0.55))
			row.add_child(val)
			s.value_changed.connect(func(v: float) -> void:
				val.text = _fmt(p, v)
				changed.call(int(v) if p.type == "int" else v))
			binding.control = s
			binding.value_label = val
		"bool":
			var cb := CheckButton.new()
			cb.text = p.label
			cb.toggled.connect(func(on: bool) -> void: changed.call(on))
			row.add_child(cb)
			binding.control = cb
		"enum":
			_label(row, p.label)
			var ob := OptionButton.new()
			ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for opt in p.options:
				ob.add_item(opt)
			ob.item_selected.connect(func(idx: int) -> void: changed.call(idx))
			row.add_child(ob)
			binding.control = ob
	if p.has("hint"):
		row.tooltip_text = p.hint
		for c in row.get_children():
			(c as Control).tooltip_text = p.hint
	_bindings.append(binding)


func _device_row(parent: Container, key: String, label: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	_label(row, label)
	var ob := OptionButton.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.clip_text = true
	ob.item_selected.connect(func(idx: int) -> void:
		main.settings.sound[key] = ob.get_item_text(idx)
		_on_changed("sound", key))
	row.add_child(ob)
	_devices[key] = ob


func _refresh_devices() -> void:
	var lists := {
		"output_device": AudioServer.get_output_device_list(),
		"input_device": AudioServer.get_input_device_list(),
	}
	for key: String in _devices:
		var ob: OptionButton = _devices[key]
		ob.clear()
		var current: String = main.settings.sound[key]
		for dev: String in lists[key]:
			ob.add_item(dev)
			if dev == current:
				ob.select(ob.item_count - 1)
		if ob.selected < 0 and ob.item_count > 0:
			ob.select(0)


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _label(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Style.ink(0.72))
	l.custom_minimum_size.x = LABEL_W
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(l)


func _fmt(p: Dictionary, v: float) -> String:
	match p.get("fmt", ""):
		"percent":
			return "%d%%" % roundi(v * 100.0)
		"percent100":
			return "%d%%" % roundi(v)
	if p.type == "int":
		return str(int(v))
	return "%.1f" % v if p.max - p.min > 3.0 else "%.2f" % v


# --- Mudanças ------------------------------------------------------------------

func _on_changed(section: String, key: String) -> void:
	if section == "analysis":
		main.panel.refresh()   # main copia main.audio para o analisador a cada frame
	else:
		AppSettings.apply(main, main.settings, section, key)
	_update_enabled()


func _restore_tab_defaults() -> void:
	for section: String in _tab_sections[_tabs.current_tab]:
		if section == "analysis":
			P.reset(S.audio_schema(), main.audio)
			main.panel.refresh()
			continue
		var values: Dictionary = main.settings[section]
		P.reset(AppSettings.schema(section), values)
		if section == "sound":
			values.output_device = AppSettings.DEFAULT_DEVICE
			values.input_device = AppSettings.DEFAULT_DEVICE
		for key: String in values:
			AppSettings.apply(main, main.settings, section, key)
	_refresh_devices()
	refresh()


func refresh() -> void:
	for b in _bindings:
		var p: Dictionary = b.p
		var v: Variant = b.values.get(p.id, p.default)
		match p.type:
			"float", "int":
				(b.control as HSlider).set_value_no_signal(v)
				(b.value_label as Label).text = _fmt(p, v)
			"bool":
				(b.control as BaseButton).set_pressed_no_signal(v)
			"enum":
				(b.control as OptionButton).select(int(v))
	_update_enabled()


## Desabilita o que não tem efeito na combinação atual.
func _update_enabled() -> void:
	var v: Dictionary = main.settings.video
	var g: Dictionary = main.settings.graphics
	for b in _bindings:
		var off := false
		match b.p.id:
			"resolution":
				off = v.window_mode != 0
			"fsr_sharpness":
				off = g.upscaler == 0
		if b.control is HSlider:
			(b.control as HSlider).editable = not off
		elif b.control is BaseButton:
			(b.control as BaseButton).disabled = off
