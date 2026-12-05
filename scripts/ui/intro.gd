extends Control
## Abertura: splash com fade in/out e, em seguida, o menu inicial (modal) com logo,
## título e um resumo do KRUXVOX. Clicar no botão ou fora do painel fecha o menu com
## uma animação e libera o visualizador. O boot splash do Godot fica só preto
## (project.godot: boot_splash/show_image=false), porque ele não tem fade.

signal finished

const SPLASH := preload("res://splash.png")
const ACCENT := Color(0.62, 0.36, 1.0)

const SPLASH_IN := 0.9
const SPLASH_HOLD := 1.5
const SPLASH_OUT := 0.8
const MENU_IN := 0.6
const MENU_OUT := 0.45
const DIM_ALPHA := 0.62

## Regiões de splash.png (1600×900) usadas no menu.
const EMBLEM_REGION := Rect2(615, 115, 370, 370)
const WORDMARK_REGION := Rect2(270, 535, 1060, 250)

enum Phase { SPLASH, MENU, CLOSING }

var phase := Phase.SPLASH
var _bg: ColorRect
var _splash: TextureRect
var _menu: Control
var _panel: PanelContainer
var _start: Button
var _tween: Tween


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var th := Theme.new()
	th.default_font_size = 16
	theme = th

	# Fundo: preto opaco no splash, depois vira o escurecimento atrás do modal.
	_bg = ColorRect.new()
	_bg.color = Color.BLACK
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_splash = TextureRect.new()
	_splash.texture = SPLASH
	_splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_splash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_splash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash.modulate.a = 0.0
	add_child(_splash)

	_build_menu()
	gui_input.connect(_on_gui_input)

	_tween = create_tween()
	_tween.tween_interval(0.15)
	_tween.tween_property(_splash, "modulate:a", 1.0, SPLASH_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(SPLASH_HOLD)
	_tween.tween_callback(_splash_out)


# --- Construção ----------------------------------------------------------------

func _build_menu() -> void:
	_menu = CenterContainer.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.visible = false
	add_child(_menu)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(660, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.025, 0.055, 0.96)
	style.border_color = Color(ACCENT, 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 40
	style.content_margin_right = 40
	style.content_margin_top = 30
	style.content_margin_bottom = 30
	style.shadow_color = Color(ACCENT, 0.22)
	style.shadow_size = 30
	_panel.add_theme_stylebox_override("panel", style)
	_panel.resized.connect(func() -> void: _panel.pivot_offset = _panel.size * 0.5)
	_menu.add_child(_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	_panel.add_child(root)

	# Logo e título recortados do splash; mistura aditiva some com o preto da imagem.
	root.add_child(_logo_piece(EMBLEM_REGION, Vector2(170, 170)))
	root.add_child(_logo_piece(WORDMARK_REGION, Vector2(500, 118)))

	var line := ColorRect.new()
	line.color = Color(ACCENT, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	root.add_child(line)

	_text(root, "KRUXVOX é um oscilador de vídeo 3D procedural guiado pelo som. "
		+ "Cada frequência da música vira forma, luz e movimento em tempo real: "
		+ "orbes que respiram com o grave, túneis que pulsam no bumbo, terrenos "
		+ "esculpidos pelo espectro e estruturas em raymarch que surgem conforme a "
		+ "música fica mais densa.", Color(1, 1, 1, 0.88), 16)
	_text(root, "Arraste um .wav/.ogg/.mp3 para a janela ou pressione M para usar o que "
		+ "está tocando no PC.  R gera uma cena aleatória, Tab abre o painel de controle "
		+ "e Esc, as configurações.", Color(0.86, 0.7, 1.0, 0.75), 14)

	var buttons := CenterContainer.new()
	root.add_child(buttons)
	_start = Button.new()
	_start.text = "COMEÇAR"
	_start.custom_minimum_size = Vector2(220, 44)
	_start.add_theme_font_size_override("font_size", 17)
	var fills := {"normal": 0.22, "hover": 0.4, "pressed": 0.55, "focus": 0.22}
	for state: String in fills:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(ACCENT, fills[state])
		sb.border_color = Color(ACCENT, 0.95 if state != "normal" else 0.7)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		_start.add_theme_stylebox_override(state, sb)
	_start.pressed.connect(close)
	buttons.add_child(_start)

	var hint := Label.new()
	hint.text = "ou clique em qualquer lugar fora do painel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.35))
	root.add_child(hint)


func _logo_piece(region: Rect2, size: Vector2) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = SPLASH
	atlas.region = region
	var tr := TextureRect.new()
	tr.texture = atlas
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = size
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	tr.material = mat
	return tr


func _text(parent: Container, text: String, color: Color, size: int) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("line_spacing", 4)
	parent.add_child(l)


# --- Sequência -----------------------------------------------------------------

func _splash_out() -> void:
	if phase != Phase.SPLASH:
		return
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_splash, "modulate:a", 0.0, SPLASH_OUT * _splash.modulate.a).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_show_menu)


func _show_menu() -> void:
	phase = Phase.MENU
	_splash.queue_free()
	_menu.visible = true
	_menu.modulate.a = 0.0
	_panel.scale = Vector2(0.94, 0.94)
	_kill_tween()
	_tween = create_tween().set_parallel()
	# O preto clareia até o escurecimento, revelando o visualizador atrás do modal.
	_tween.tween_property(_bg, "color:a", DIM_ALPHA, MENU_IN * 1.4).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_menu, "modulate:a", 1.0, MENU_IN).set_delay(0.1)
	_tween.tween_property(_panel, "scale", Vector2.ONE, MENU_IN).set_delay(0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_start.grab_focus()


## Fecha o menu: o painel cresce levemente e some junto com o escurecimento.
func close() -> void:
	if phase != Phase.MENU:
		return
	phase = Phase.CLOSING
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_start.disabled = true
	_kill_tween()
	_tween = create_tween().set_parallel()
	_tween.tween_property(_menu, "modulate:a", 0.0, MENU_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_property(_panel, "scale", Vector2(1.06, 1.06), MENU_OUT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(_bg, "color:a", 0.0, MENU_OUT * 1.3).set_trans(Tween.TRANS_SINE)
	_tween.chain().tween_callback(func() -> void:
		finished.emit()
		queue_free())


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()


# --- Entrada -------------------------------------------------------------------

## Cliques no fundo (fora do painel): no splash pulam para o menu; no menu, fecham.
func _on_gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed:
		_advance()
		accept_event()


## Teclas: Esc/Enter/Espaço avançam; as demais não chegam aos atalhos do visualizador.
func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_advance()
	get_viewport().set_input_as_handled()


func _advance() -> void:
	match phase:
		Phase.SPLASH:
			_splash_out()
		Phase.MENU:
			close()
