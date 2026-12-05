extends PanelContainer
## Painel lateral com todos os ajustes. As linhas de parâmetro são geradas a partir dos
## esquemas (params.gd) e escrevem direto nos dicionários de main.state / main.audio.
## refresh() sincroniza os controles depois de RANDOM, mutar, carregar cena etc.
## Clique direito em um slider volta ao valor padrão.
## Textos fixos se traduzem sozinhos (i18n.gd); os montados em código (cabeçalhos
## "+  título", lista de cenas, sufixo "batidas") são refeitos em _notification.

const P := preload("res://scripts/params.gd")
const S := preload("res://scripts/scene_schema.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const Presets := preload("res://scripts/presets.gd")
const AudioAnalyzer := preload("res://scripts/audio_analyzer.gd")

const WIDTH := 430.0
const LABEL_W := 165.0

var main: Node
var _bindings: Array[Dictionary] = []
var _seed_edit: LineEdit
var _scene_list: OptionButton
var _scene_name: LineEdit
var _status: Label
var _palette_pick: OptionButton
var _presence_bar: ProgressBar
var _complexity_bar: ProgressBar
var _response_info: Label
## Cabeçalhos recolhíveis: {"button", "title", "body"}.
var _folds: Array[Dictionary] = []
var _beats_spin: SpinBox


func setup(m: Node) -> void:
	main = m
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 1.0
	offset_left = -WIDTH
	offset_right = 0.0
	offset_top = 0.0
	offset_bottom = 0.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.04, 0.07, 0.9)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	add_theme_stylebox_override("panel", style)
	var th := Theme.new()
	th.default_font_size = 13
	theme = th

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 4)
	scroll.add_child(root)

	_build_random(root)
	_build_response(root)
	_build_scenes(root)
	_build_layers(root)
	_build_schema_section(root, "Câmera", "camera", main.state.camera, CameraRig.schema())
	_build_palette(root)
	_build_schema_section(root, "Pós-processamento (Hydra)", "post", main.state.post, S.post_schema())
	_build_schema_section(root, "Ambiente", "env", main.state.env, S.env_schema())
	_build_audio(root)
	refresh()


# --- Blocos --------------------------------------------------------------------

func _build_random(root: VBoxContainer) -> void:
	var title := Label.new()
	title.text = "GERADOR"
	title.add_theme_font_size_override("font_size", 16)
	root.add_child(title)

	var row := HBoxContainer.new()
	root.add_child(row)
	var rnd := _button(row, "RANDOM", Callable(main, "randomize_scene"))
	rnd.custom_minimum_size = Vector2(0, 42)
	rnd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rnd.size_flags_stretch_ratio = 2.0
	rnd.add_theme_font_size_override("font_size", 18)
	rnd.tooltip_text = "Nova combinação aleatória (R). Respeita as travas."
	var mut := _button(row, "Mutar", Callable(main, "mutate"))
	mut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mut.tooltip_text = "Pequena variação da cena atual (T)."
	var undo := _button(row, "Desfazer", func() -> void:
		main.undo()
		refresh())
	undo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	undo.tooltip_text = "Volta para a cena anterior (Z)."

	var seed_row := HBoxContainer.new()
	root.add_child(seed_row)
	_label(seed_row, "Seed", 50)
	_seed_edit = LineEdit.new()
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.tooltip_text = "Mesma seed + mesmas travas = mesma cena."
	_seed_edit.text_submitted.connect(func(_t: String) -> void: _apply_seed_from_edit())
	seed_row.add_child(_seed_edit)
	_button(seed_row, "Gerar desta seed", _apply_seed_from_edit)

	var lock_row := HFlowContainer.new()
	root.add_child(lock_row)
	_label(lock_row, "Travar:", 0)
	for pair in [["layers", "Camadas"], ["palette", "Paleta"], ["camera", "Câmera"], ["post", "Pós"], ["env", "Ambiente"]]:
		var cb := CheckButton.new()
		cb.text = pair[1]
		cb.focus_mode = Control.FOCUS_NONE
		cb.tooltip_text = "Travado: o RANDOM e o Mutar não mexem nesta parte."
		var key: String = pair[0]
		cb.toggled.connect(func(on: bool) -> void: main.locks[key] = on)
		lock_row.add_child(cb)
		_bindings.append({"kind": "lock", "key": key, "control": cb})

	var auto_row := HBoxContainer.new()
	root.add_child(auto_row)
	_label(auto_row, "Random automático a cada", 0)
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.max_value = 512
	spin.step = 8
	_beats_spin = spin
	spin.suffix = tr("batidas")
	spin.tooltip_text = "0 = desligado"
	spin.custom_minimum_size.x = 130
	spin.value_changed.connect(func(v: float) -> void: main.auto_random_beats = int(v))
	auto_row.add_child(spin)

	var amt := {"amount": main.mutate_amount}
	_param_row(root, amt, P.f("amount", "Força da mutação", 0.02, 0.5, main.mutate_amount),
		func(_id: String) -> void: main.mutate_amount = amt.amount)
	root.add_child(HSeparator.new())


func _build_response(root: VBoxContainer) -> void:
	var body := _section(root, "Resposta ao som", true)
	var hint := Label.new()
	hint.text = "Em silêncio nada aparece; quanto mais complexo o som, mais elementos surgem. Cada camada tem \"Surge com complexidade\" para entrar em sequência."
	hint.modulate = Color(1, 1, 1, 0.5)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(hint)
	for p in S.response_schema():
		_param_row(body, main.state.response, p, Callable())
	_presence_bar = _meter(body, "Presença")
	_complexity_bar = _meter(body, "Complexidade")
	_response_info = Label.new()
	_response_info.modulate = Color(1, 1, 1, 0.55)
	body.add_child(_response_info)
	_button(body, "Distribuir camadas ativas em sequência", func() -> void:
		var active := []
		for id in main.layer_order:
			if main.visuals[id].cfg.enabled:
				active.append(id)
		for i in active.size():
			main.visuals[active[i]].cfg.appear_at = 0.6 * i / maxf(active.size(), 1)
		refresh())


func _meter(parent: Container, text: String) -> ProgressBar:
	var row := HBoxContainer.new()
	parent.add_child(row)
	_label(row, text, LABEL_W)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.001
	bar.show_percentage = false
	bar.custom_minimum_size.y = 12
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	return bar


func _process(_delta: float) -> void:
	if not visible or _presence_bar == null or not _presence_bar.is_visible_in_tree():
		return
	var a = main.analyzer
	_presence_bar.value = main.presence
	_complexity_bar.value = a.complexity_raw
	_response_info.text = tr("espalhamento %.2f · bandas ativas %.2f · fluxo %.2f · batidas %.2f") % [
		a.spread, a.active_ratio, a.flux, a.beat_density]


func _build_scenes(root: VBoxContainer) -> void:
	var body := _section(root, "Cenas", false)
	var row := HBoxContainer.new()
	body.add_child(row)
	_scene_list = OptionButton.new()
	_scene_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scene_list.focus_mode = Control.FOCUS_NONE
	row.add_child(_scene_list)
	_button(row, "Carregar", _load_selected_scene)

	var save_row := HBoxContainer.new()
	body.add_child(save_row)
	_scene_name = LineEdit.new()
	_scene_name.placeholder_text = "nome da cena"
	_scene_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(_scene_name)
	_button(save_row, "Salvar", func() -> void:
		var n := _scene_name.text.strip_edges()
		if n == "":
			n = main.scene_label()
		_set_status(tr("Salva: %s") % n if main.save_current(n) else tr("Não foi possível salvar"))
		_refresh_scene_list())

	var tools := HBoxContainer.new()
	body.add_child(tools)
	_button(tools, "Excluir", func() -> void:
		var n := _selected_saved_name()
		if n != "":
			Presets.delete(n)
			_set_status(tr("Excluída: %s") % n)
			_refresh_scene_list())
	_button(tools, "Copiar JSON", func() -> void:
		main.copy_json()
		_set_status(tr("Receita copiada para a área de transferência")))
	_button(tools, "Colar JSON", func() -> void:
		_set_status(tr("Receita colada") if main.paste_json() else tr("A área de transferência não tem uma receita válida")))
	_status = Label.new()
	_status.modulate = Color(1, 1, 1, 0.6)
	body.add_child(_status)
	var hint := Label.new()
	hint.text = "Dica: arraste um .json de receita para a janela para carregá-lo."
	hint.modulate = Color(1, 1, 1, 0.45)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(hint)
	_refresh_scene_list()


func _build_layers(root: VBoxContainer) -> void:
	var body := _section(root, "Camadas 3D", true)
	for id in main.layer_order:
		var v = main.visuals[id]
		var header := HBoxContainer.new()
		body.add_child(header)
		var on := CheckButton.new()
		on.focus_mode = Control.FOCUS_NONE
		on.tooltip_text = "Ativar camada"
		header.add_child(on)
		var sub := VBoxContainer.new()
		sub.visible = false
		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 14)
		margin.add_child(sub)
		var expand := _fold_button(header, v.title, sub)
		expand.flat = true
		var layer_id: String = id
		var dice := _button(header, "Rnd", func() -> void: main.random_layer(layer_id))
		dice.tooltip_text = "Sortear só esta camada"
		var rst := _button(header, "Reset", func() -> void:
			main.push_history()
			var enabled: bool = v.cfg.enabled
			P.reset(v.full_schema(), v.cfg)
			v.cfg.enabled = enabled
			v.apply_config()
			refresh())
		rst.tooltip_text = "Voltar esta camada ao padrão"
		body.add_child(margin)

		on.toggled.connect(func(pressed: bool) -> void:
			v.cfg.enabled = pressed
			v.apply_config())
		_bindings.append({"kind": "param", "values": v.cfg, "p": {"id": "enabled", "type": "bool"}, "control": on})
		for p in v.full_schema():
			if p.id == "enabled":
				continue
			_param_row(sub, v.cfg, p, func(_pid: String) -> void: v.apply_config())


func _build_schema_section(root: VBoxContainer, title: String, section: String, values: Dictionary, schema: Array) -> void:
	var body := _section(root, title, false, section)
	for p in schema:
		_param_row(body, values, p, Callable())


func _build_palette(root: VBoxContainer) -> void:
	var body := _section(root, "Paleta", false, "palette")
	var row := HBoxContainer.new()
	body.add_child(row)
	_palette_pick = OptionButton.new()
	_palette_pick.focus_mode = Control.FOCUS_NONE
	_palette_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_palette_pick.add_item("— paletas prontas —")
	for p in S.PALETTES:
		_palette_pick.add_item(p.name)
	_palette_pick.item_selected.connect(func(idx: int) -> void:
		if idx == 0:
			return
		var p: Dictionary = S.PALETTES[idx - 1]
		main.state.palette.a = p.a
		main.state.palette.b = p.b
		main.state.palette.c = p.c
		_palette_pick.select(0)
		refresh())
	row.add_child(_palette_pick)
	for p in S.palette_schema():
		_param_row(body, main.state.palette, p, Callable())


func _build_audio(root: VBoxContainer) -> void:
	var body := _section(root, "Áudio", false)
	var row := HFlowContainer.new()
	body.add_child(row)
	_button(row, "Abrir arquivo", Callable(main, "open_file_dialog"))
	_button(row, "Saída do Windows", func() -> void: main.analyzer.toggle_source(AudioAnalyzer.Source.LOOPBACK))
	_button(row, "Microfone", func() -> void: main.analyzer.toggle_source(AudioAnalyzer.Source.MIC))
	_button(row, "Trocar entrada", Callable(main.analyzer, "next_input_device"))
	_button(row, "Play/Pause", Callable(main.analyzer, "toggle_pause"))
	for p in S.audio_schema():
		_param_row(body, main.audio, p, Callable())


# --- Construtores de controles -------------------------------------------------

## Cabeçalho recolhível. Com `section`, ganha um botão "Rnd" que sorteia só essa parte.
func _section(root: VBoxContainer, title: String, open: bool, section := "") -> VBoxContainer:
	var header := HBoxContainer.new()
	root.add_child(header)
	var body := VBoxContainer.new()
	body.visible = open
	var btn := _fold_button(header, title, body)
	btn.add_theme_font_size_override("font_size", 15)
	if section != "":
		var dice := _button(header, "Rnd", func() -> void: main.random_section(section))
		dice.tooltip_text = "Sortear só esta parte"
	root.add_child(body)
	return body


## Botão "+  título" / "-  título" que mostra/esconde `body`. O texto é montado aqui
## (tradução manual), então o auto-translate do botão fica desligado.
func _fold_button(parent: Control, title: String, body: Control) -> Button:
	var btn := Button.new()
	btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	parent.add_child(btn)
	var fold := {"button": btn, "title": title, "body": body}
	_folds.append(fold)
	_update_fold(fold)
	btn.pressed.connect(func() -> void:
		body.visible = not body.visible
		_update_fold(fold))
	return btn


func _update_fold(fold: Dictionary) -> void:
	(fold.button as Button).text = ("-  " if (fold.body as Control).visible else "+  ") + tr(fold.title)


func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or _scene_list == null:
		return
	for fold in _folds:
		_update_fold(fold)
	_beats_spin.suffix = tr("batidas")
	_refresh_scene_list()
	_status.text = ""


func _param_row(parent: Container, values: Dictionary, p: Dictionary, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var binding := {"kind": "param", "values": values, "p": p}
	match p.type:
		"float", "int":
			_label(row, p.label, LABEL_W)
			var s := HSlider.new()
			s.min_value = p.min
			s.max_value = p.max
			s.step = 1.0 if p.type == "int" else (p.max - p.min) / 1000.0
			s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			s.focus_mode = Control.FOCUS_NONE
			s.scrollable = false
			row.add_child(s)
			var val := Label.new()
			val.custom_minimum_size.x = 56
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(val)
			s.value_changed.connect(func(v: float) -> void:
				values[p.id] = int(v) if p.type == "int" else v
				val.text = _fmt(p, values[p.id])
				if on_change.is_valid():
					on_change.call(p.id))
			s.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
					s.value = p.default)
			binding.control = s
			binding.value_label = val
		"bool":
			var cb := CheckButton.new()
			cb.text = p.label
			cb.focus_mode = Control.FOCUS_NONE
			cb.toggled.connect(func(on: bool) -> void:
				values[p.id] = on
				if on_change.is_valid():
					on_change.call(p.id))
			row.add_child(cb)
			binding.control = cb
		"enum":
			_label(row, p.label, LABEL_W)
			var ob := OptionButton.new()
			ob.focus_mode = Control.FOCUS_NONE
			ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for opt in p.options:
				ob.add_item(opt)
			ob.item_selected.connect(func(idx: int) -> void:
				values[p.id] = idx
				if on_change.is_valid():
					on_change.call(p.id))
			row.add_child(ob)
			binding.control = ob
		"color":
			_label(row, p.label, LABEL_W)
			var cp := ColorPickerButton.new()
			cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cp.custom_minimum_size.y = 22
			cp.edit_alpha = false
			cp.focus_mode = Control.FOCUS_NONE
			cp.color_changed.connect(func(c: Color) -> void:
				values[p.id] = c
				if on_change.is_valid():
					on_change.call(p.id))
			row.add_child(cp)
			binding.control = cp
	_bindings.append(binding)


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if cb.is_valid():
		b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _label(parent: Control, text: String, width: float) -> Label:
	var l := Label.new()
	l.text = text
	if width > 0.0:
		l.custom_minimum_size.x = width
		l.clip_text = true
	l.tooltip_text = text
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(l)
	return l


func _fmt(p: Dictionary, v: Variant) -> String:
	if p.type == "int":
		return str(int(v))
	var span: float = p.max - p.min
	if span <= 0.25:
		return "%.4f" % v
	if span <= 3.0:
		return "%.2f" % v
	return "%.1f" % v


# --- Sincronização -------------------------------------------------------------

func refresh() -> void:
	for b in _bindings:
		var ctrl: Control = b.control
		if b.kind == "lock":
			(ctrl as BaseButton).set_pressed_no_signal(main.locks[b.key])
			continue
		var p: Dictionary = b.p
		var v: Variant = b.values.get(p.id, p.get("default"))
		match p.type:
			"float", "int":
				(ctrl as HSlider).set_value_no_signal(v)
				(b.value_label as Label).text = _fmt(p, v)
			"bool":
				(ctrl as BaseButton).set_pressed_no_signal(v)
			"enum":
				(ctrl as OptionButton).select(int(v))
			"color":
				(ctrl as ColorPickerButton).color = v
	if _seed_edit and not _seed_edit.has_focus():
		_seed_edit.text = str(main.seed_value)


func _apply_seed_from_edit() -> void:
	var t := _seed_edit.text.strip_edges()
	if t.is_valid_int():
		main.apply_seed(int(t))
	_seed_edit.release_focus()


func _refresh_scene_list() -> void:
	var selected := _scene_list.selected
	_scene_list.clear()
	var builtin := Presets.builtin()
	for i in builtin.size():
		_scene_list.add_item("[%d] %s" % [i + 1, tr(builtin[i].name)])
		_scene_list.set_item_metadata(_scene_list.item_count - 1, {"builtin": i})
	for n in Presets.list_saved():
		_scene_list.add_item(tr("Salva: %s") % n)
		_scene_list.set_item_metadata(_scene_list.item_count - 1, {"saved": n})
	if selected >= 0 and selected < _scene_list.item_count:
		_scene_list.select(selected)


func _selected_saved_name() -> String:
	if _scene_list.selected < 0:
		return ""
	var meta: Dictionary = _scene_list.get_item_metadata(_scene_list.selected)
	return meta.get("saved", "")


func _load_selected_scene() -> void:
	if _scene_list.selected < 0:
		return
	var meta: Dictionary = _scene_list.get_item_metadata(_scene_list.selected)
	if meta.has("builtin"):
		main.load_builtin(meta.builtin)
	else:
		main.load_saved(meta.saved)
	_scene_name.text = main.scene_label()
	refresh()


func _set_status(t: String) -> void:
	_status.text = t
