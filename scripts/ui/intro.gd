extends Control
## Abertura: a marca (cinco barras) cresce, o wordmark e a linha de apoio aparecem e
## somem; em seguida, o menu inicial (modal) com marca, resumo, o aviso de fotossensibilidade
## e os atalhos principais.
## Clicar no botão ou fora do painel fecha o menu com uma animação e libera o
## visualizador. O boot splash do Godot fica só preto (project.godot:
## boot_splash/show_image=false), porque ele não tem fade.

signal finished

const Style := preload("res://scripts/ui/style.gd")

const SPLASH_IN := 1.1
const SPLASH_HOLD := 1.2
const SPLASH_OUT := 0.7
const MENU_IN := 0.55
const MENU_OUT := 0.4
const DIM_ALPHA := 0.7
const SPLASH_BG := Color("0c0d0e")

## Atalhos mostrados no menu: [tecla, descrição].
const KEYS := [
	["M", "Usar o som que está tocando no PC"],
	["O", "Abrir um arquivo de áudio, ou arraste para a janela"],
	["R", "Gerar uma cena aleatória"],
	["G", "Gravar a música num vídeo MP4"],
	["Tab", "Painel de controle"],
	["Esc", "Configurações"],
]

enum Phase { SPLASH, MENU, CLOSING }

var phase := Phase.SPLASH
var _bg: ColorRect
var _splash: Control
var _splash_mark: Style.Mark
var _splash_words: Control
var _menu: Control
var _panel: PanelContainer
var _start: Button
var _tween: Tween


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Style.theme(15)

	# Fundo: opaco no splash, depois vira o escurecimento atrás do modal.
	_bg = ColorRect.new()
	_bg.color = SPLASH_BG
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_build_splash()
	_build_menu()
	gui_input.connect(_on_gui_input)

	_tween = create_tween()
	_tween.tween_interval(0.2)
	_tween.tween_property(_splash_mark, "grow", 1.0, SPLASH_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_splash_words, "modulate:a", 1.0, SPLASH_IN * 0.8).set_delay(SPLASH_IN * 0.45)
	_tween.tween_interval(SPLASH_HOLD)
	_tween.tween_callback(_splash_out)


# --- Construção ----------------------------------------------------------------

func _build_splash() -> void:
	_splash = CenterContainer.new()
	_splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_splash)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 36)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	_splash.add_child(col)
	_splash_mark = Style.Mark.new(88.0)
	_splash_mark.grow = 0.0
	_splash_mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_splash_mark)

	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 14)
	words.modulate.a = 0.0
	col.add_child(words)
	_splash_words = words
	var wm := Style.wordmark(34)
	wm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(wm)
	var tag := _tagline()
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(tag)


func _build_menu() -> void:
	_menu = CenterContainer.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.visible = false
	add_child(_menu)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(600, 0)
	var style := Style.box(Style.BG, Style.ink(0.1), 1, Style.RADIUS + 2, 40, 36)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.resized.connect(func() -> void: _panel.pivot_offset = _panel.size * 0.5)
	_menu.add_child(_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 22)
	_panel.add_child(root)

	# Marca + wordmark, linha de apoio em mono.
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 14)
	root.add_child(brand)
	var mark := Style.Mark.new(30.0)
	brand.add_child(mark)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 4)
	brand.add_child(titles)
	titles.add_child(Style.wordmark(20))
	titles.add_child(_tagline())

	var about := Label.new()
	about.text = ("KRUXVOX é um oscilador de vídeo 3D procedural guiado pelo som. "
		+ "Cada frequência da música vira forma, luz e movimento em tempo real: "
		+ "orbes que respiram com o grave, túneis que pulsam no bumbo, terrenos "
		+ "esculpidos pelo espectro e estruturas em raymarch que surgem conforme a "
		+ "música fica mais densa.")
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.add_theme_color_override("font_color", Style.ink(0.72))
	about.add_theme_constant_override("line_spacing", 5)
	root.add_child(about)

	root.add_child(_photosensitivity_warning())

	root.add_child(HSeparator.new())

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)
	for pair: Array in KEYS:
		var cell := CenterContainer.new()
		cell.custom_minimum_size.x = 40
		cell.add_child(Style.keycap(pair[0]))
		grid.add_child(cell)
		var l := Label.new()
		l.text = pair[1]
		l.add_theme_color_override("font_color", Style.ink(0.7))
		l.add_theme_font_size_override("font_size", 14)
		grid.add_child(l)

	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	root.add_child(gap)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	root.add_child(bottom)
	var hint := Label.new()
	hint.text = "ou clique em qualquer lugar fora do painel"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Style.ink(0.34))
	bottom.add_child(hint)
	_start = Button.new()
	_start.text = "Começar"
	_start.theme_type_variation = "PrimaryButton"
	_start.custom_minimum_size = Vector2(160, 42)
	_start.add_theme_font_size_override("font_size", 15)
	_start.pressed.connect(close)
	bottom.add_child(_start)


## Aviso de fotossensibilidade: em destaque, na cor de alerta, logo depois da descrição.
func _photosensitivity_warning() -> Control:
	var box := PanelContainer.new()
	var sb := Style.box(Color(Style.DANGER, 0.07), Color(Style.DANGER, 0.55), 1, Style.RADIUS, 16, 14)
	sb.border_width_left = 3
	box.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var icon := WarningIcon.new()
	icon.custom_minimum_size = Vector2(22, 20)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	row.add_child(col)
	var title := Style.eyebrow("Aviso de fotossensibilidade", 1.0, 11)
	title.add_theme_color_override("font_color", Style.DANGER)
	col.add_child(title)
	var main_text := Label.new()
	main_text.text = ("O KRUXVOX mostra luzes que piscam e padrões que mudam rápido, que podem "
		+ "provocar crises em pessoas com epilepsia fotossensível.")
	main_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main_text.add_theme_color_override("font_color", Style.ink(0.95))
	main_text.add_theme_font_size_override("font_size", 15)
	main_text.add_theme_constant_override("line_spacing", 4)
	col.add_child(main_text)
	var advice := Label.new()
	advice.text = ("Se você ou alguém que vai assistir tem epilepsia ou já teve convulsões, consulte "
		+ "um médico antes de usar. Pare imediatamente se sentir tontura, visão alterada, espasmos "
		+ "nos olhos ou nos músculos, ou desorientação.")
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	advice.add_theme_color_override("font_color", Style.ink(0.7))
	advice.add_theme_font_size_override("font_size", 13)
	advice.add_theme_constant_override("line_spacing", 3)
	col.add_child(advice)
	return box


## Triângulo de alerta com exclamação, desenhado (a fonte da interface não tem o glifo).
class WarningIcon extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c := Color("ff6b6b")  # Style.DANGER
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5, 0.0), Vector2(w, h), Vector2(0.0, h)]), c)
		var ink := Color("18191b")
		draw_line(Vector2(w * 0.5, h * 0.34), Vector2(w * 0.5, h * 0.66), ink, 2.0)
		draw_rect(Rect2(w * 0.5 - 1.0, h * 0.76, 2.0, 2.0), ink)


## Linha de apoio da marca: sempre em inglês (faz parte do logotipo).
func _tagline() -> Label:
	var l := Style.eyebrow("Audio  ·  Reactive  ·  Visuals", 0.45, 10)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_override("font", Style.font(500, true, 4))
	return l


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
	_panel.scale = Vector2(0.97, 0.97)
	_kill_tween()
	_tween = create_tween().set_parallel()
	# O fundo clareia até o escurecimento, revelando o visualizador atrás do modal.
	_tween.tween_property(_bg, "color", Color(SPLASH_BG, DIM_ALPHA), MENU_IN * 1.4).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_menu, "modulate:a", 1.0, MENU_IN).set_delay(0.1)
	_tween.tween_property(_panel, "scale", Vector2.ONE, MENU_IN).set_delay(0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_start.grab_focus()


## Fecha o menu: o painel encolhe levemente e some junto com o escurecimento.
func close() -> void:
	if phase != Phase.MENU:
		return
	phase = Phase.CLOSING
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_start.disabled = true
	_kill_tween()
	_tween = create_tween().set_parallel()
	_tween.tween_property(_menu, "modulate:a", 0.0, MENU_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_property(_panel, "scale", Vector2(0.98, 0.98), MENU_OUT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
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
	if mb and mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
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
