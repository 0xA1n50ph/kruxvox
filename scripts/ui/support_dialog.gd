extends Control
## "Apoie o projeto": modal sobre o menu de configurações (botão "Apoiar" no rodapé).
## O Godot não tem navegador embutido, então o painel do Ko-fi não roda aqui: o modal
## mostra o perfil (o mesmo do Libram) e abre a página no navegador do sistema, onde
## o pagamento acontece. Nada é enviado pelo app.

signal closed

const Style := preload("res://scripts/ui/style.gd")

const KOFI_PAGE := "https://ko-fi.com/ainsoph"
const KOFI_HANDLE := "ko-fi.com/ainsoph"
const PANEL_W := 520.0

var _open_btn: Button
var _copy_btn: Button
var _tween: Tween


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(Style.BG.darkened(0.6), 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_W, 0)
	panel.add_theme_stylebox_override("panel", Style.box(Style.BG, Style.ink(0.12), 1, Style.RADIUS + 2, 32, 28))
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	panel.add_child(root)

	# Cabeçalho: rótulo técnico + título; tecla Esc à direita (como nas Configurações).
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 6)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	var eyebrow := Style.eyebrow("Ko-fi", 0.45)
	eyebrow.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	titles.add_child(eyebrow)
	var title := Label.new()
	title.text = "Apoie o projeto"
	title.add_theme_font_override("font", Style.font(500, false, -1))
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Style.INK)
	titles.add_child(title)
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

	var body := Label.new()
	body.text = ("O KRUXVOX é gratuito e de código aberto. Se ele faz parte do seu trabalho "
		+ "e você quiser contribuir, qualquer valor ajuda.")
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", Style.ink(0.72))
	body.add_theme_constant_override("line_spacing", 4)
	root.add_child(body)

	root.add_child(_profile_card())

	var note := Label.new()
	note.text = ("O pagamento acontece no site do Ko-fi, no seu navegador. "
		+ "O KRUXVOX não recebe nenhum dado seu.")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Style.ink(0.4))
	note.add_theme_font_size_override("font_size", 12)
	root.add_child(note)

	root.add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	footer.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(footer)
	var close_btn := Button.new()
	close_btn.text = "Fechar"
	close_btn.theme_type_variation = "GhostButton"
	close_btn.pressed.connect(close)
	footer.add_child(close_btn)
	_open_btn = Button.new()
	_open_btn.text = "Abrir no navegador"
	_open_btn.theme_type_variation = "PrimaryButton"
	_open_btn.pressed.connect(_open_page)
	footer.add_child(_open_btn)

	gui_input.connect(_on_gui_input)


## Cartão do perfil: a marca do Ko-fi não é reproduzida; só o endereço, em mono.
func _profile_card() -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.box(Style.SURFACE, Style.ink(0.08), 1, Style.RADIUS, 16, 12))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var icon := TextureRect.new()
	icon.texture = Style.heart(14, Style.ink(0.6))
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.custom_minimum_size = Vector2(16, 16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var name_label := Label.new()
	name_label.text = "ainsoph"
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_label.add_theme_font_override("font", Style.font(500))
	name_label.add_theme_color_override("font_color", Style.INK)
	col.add_child(name_label)
	var url := Label.new()
	url.text = KOFI_HANDLE
	url.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	url.add_theme_font_override("font", Style.font(400, true))
	url.add_theme_font_size_override("font_size", 12)
	url.add_theme_color_override("font_color", Style.ink(0.5))
	col.add_child(url)
	_copy_btn = Button.new()
	_copy_btn.text = "Copiar link"
	_copy_btn.theme_type_variation = "ChipButton"
	_copy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_copy_btn.pressed.connect(_copy_link)
	row.add_child(_copy_btn)
	return card


# --- Abrir / fechar ------------------------------------------------------------

func open() -> void:
	_copy_btn.text = "Copiar link"
	visible = true
	modulate.a = 0.0
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	_open_btn.grab_focus()


func close() -> void:
	if not visible:
		return
	_kill_tween()
	visible = false
	closed.emit()



func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()


func _open_page() -> void:
	OS.shell_open(KOFI_PAGE)


func _copy_link() -> void:
	DisplayServer.clipboard_set(KOFI_PAGE)
	_copy_btn.text = "Copiado"


## Clique fora do painel fecha (o painel consome os próprios cliques).
func _on_gui_input(event: InputEvent) -> void:
	# Só clique fecha: a roda do mouse que sobra da rolagem (no fim da lista) também
	# chega aqui como InputEventMouseButton e não deve fechar o modal.
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		close()
		accept_event()
