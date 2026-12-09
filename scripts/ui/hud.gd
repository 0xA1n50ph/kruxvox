extends Control
## Informações na tela (tecla H). Canto superior esquerdo: fonte de áudio, cena /
## camadas / câmera, níveis B·M·H com FPS e, com "Resposta ao som", a presença.
## Rodapé: os atalhos como teclas (some quando o painel está aberto).
## Canto superior direito: aviso discreto de nova versão (update_check.gd), também
## escondido com o painel aberto; "Ver novidades" abre a release, × dispensa a versão.
## main._update_hud monta os textos (já traduzidos) e chama set_info a cada frame.

signal update_opened
signal update_dismissed

const Style := preload("res://scripts/ui/style.gd")

## Atalhos do rodapé: [tecla, rótulo] (rótulo traduzido pelo próprio Label).
const KEYS := [
	["Esc", "Configurações"],
	["Tab", "Painel"],
	["R", "Random"],
	["T", "Mutar"],
	["Z", "Desfazer"],
	["V", "Resposta ao som"],
	["G", "Vídeo"],
	["1–9", "Cenas"],
	["H", "Esconder"],
]

var _source: Label
var _meta: Label
var _levels: Levels
var _fps: Label
var _response_row: HBoxContainer
var _response_bar: ProgressBar
var _response_text: Label
var _error: Label
var _keys: HBoxContainer
var _keys_scrim: TextureRect
var _notice: PanelContainer
var _notice_text: Label
var _notice_version := ""
var _notice_wanted := false


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Style.theme(13)

	# Véus em gradiente no topo e no rodapé: o texto fica legível sobre qualquer visual
	# sem caixas por cima da imagem.
	_scrim(false, 190.0, 0.62)
	_keys_scrim = _scrim(true, 120.0, 0.6)

	var info := VBoxContainer.new()
	info.position = Vector2(24, 20)
	info.add_theme_constant_override("separation", 6)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(info)

	_source = _text(info, Style.font(500), 14, Style.ink(0.92))
	_meta = _text(info, Style.font(400, true, 1), 11, Style.ink(0.72))

	var lv := HBoxContainer.new()
	lv.add_theme_constant_override("separation", 14)
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(lv)
	_levels = Levels.new()
	lv.add_child(_levels)
	_fps = _text(lv, Style.font(400, true, 1), 11, Style.ink(0.55))

	_response_row = HBoxContainer.new()
	_response_row.add_theme_constant_override("separation", 10)
	_response_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(_response_row)
	var rl := _text(_response_row, Style.font(500, true, 2), 10, Style.ink(0.7))
	rl.text = tr("Resposta ao som").to_upper()
	rl.set_meta("key", "Resposta ao som")
	_response_bar = ProgressBar.new()
	_response_bar.max_value = 1.0
	_response_bar.step = 0.001
	_response_bar.show_percentage = false
	_response_bar.custom_minimum_size = Vector2(120, 3)
	_response_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_response_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_response_row.add_child(_response_bar)
	_response_text = _text(_response_row, Style.font(400, true), 11, Style.ink(0.65))

	_error = _text(info, Style.font(500), 13, Style.DANGER)

	# Rodapé de atalhos.
	_keys = HBoxContainer.new()
	_keys.add_theme_constant_override("separation", 18)
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.anchor_top = 1.0
	_keys.anchor_bottom = 1.0
	_keys.offset_left = 24
	_keys.offset_top = -44
	_keys.offset_bottom = -20
	add_child(_keys)
	for pair: Array in KEYS:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 7)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(Style.keycap(pair[0]))
		var l := _text(item, Style.font(400), 12, Style.ink(0.75))
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_INHERIT
		l.text = pair[1]
		_keys.add_child(item)

	_build_notice()


func _build_notice() -> void:
	_notice = PanelContainer.new()
	_notice.add_theme_stylebox_override("panel", Style.box(Color(Style.BG, 0.92), Style.ink(0.1), 1, Style.RADIUS, 14, 10))
	_notice.anchor_left = 1.0
	_notice.anchor_right = 1.0
	_notice.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notice.offset_right = -24
	_notice.offset_left = -24
	_notice.offset_top = 20
	_notice.visible = false
	add_child(_notice)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_notice.add_child(row)
	var dot := TextureRect.new()
	dot.texture = Style.dot(6, Style.ACCENT)
	dot.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(dot)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	row.add_child(col)
	col.add_child(Style.eyebrow("Nova versão", 0.45))
	_notice_text = Label.new()
	_notice_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_notice_text.add_theme_font_override("font", Style.font(500))
	_notice_text.add_theme_color_override("font_color", Style.ink(0.92))
	col.add_child(_notice_text)
	var open := Button.new()
	open.text = "Ver novidades"
	open.theme_type_variation = "GhostButton"
	open.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	open.focus_mode = Control.FOCUS_NONE
	open.pressed.connect(func() -> void: update_opened.emit())
	row.add_child(open)
	var close := Button.new()
	close.text = "×"
	close.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	close.tooltip_text = "Dispensar este aviso"
	close.theme_type_variation = "GhostButton"
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 16)
	close.pressed.connect(func() -> void: update_dismissed.emit())
	row.add_child(close)


## Mostra (versão não vazia) ou esconde o aviso de nova versão.
func set_update(version: String) -> void:
	_notice_version = version
	_notice_wanted = version != ""
	_notice_text.text = tr("KRUXVOX %s disponível") % version
	if not _notice_wanted:
		_notice.visible = false


func set_info(source: String, meta: String, bands: Vector3, fps: int, response: float,
		response_text: String, error: String, show_keys: bool) -> void:
	_source.text = source
	_meta.text = meta
	_levels.set_values(bands)
	_fps.text = "%d FPS" % fps
	_response_row.visible = response >= 0.0
	if response >= 0.0:
		_response_bar.value = response
		_response_text.text = response_text
	_error.visible = error != ""
	_error.text = error
	_keys.visible = show_keys
	_keys_scrim.visible = show_keys
	_notice.visible = _notice_wanted and show_keys


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _response_row:
		var rl: Label = _response_row.get_child(0)
		rl.text = tr(rl.get_meta("key")).to_upper()
		_notice_text.text = tr("KRUXVOX %s disponível") % _notice_version


func _scrim(bottom: bool, height: float, alpha: float) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(Style.BG.darkened(0.7), alpha))
	g.set_color(1, Color(Style.BG.darkened(0.7), 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 4
	tex.height = 64
	tex.fill_from = Vector2(0, 1) if bottom else Vector2(0, 0)
	tex.fill_to = Vector2(0, 0) if bottom else Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_right = 1.0
	if bottom:
		r.anchor_top = 1.0
		r.anchor_bottom = 1.0
		r.offset_top = -height
	else:
		r.offset_bottom = height
	add_child(r)
	return r


## Label legível sobre qualquer visual: sombra escura suave em vez de contorno.
func _text(parent: Control, f: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 6)
	parent.add_child(l)
	return l


## Três medidores finos: grave, médio e agudo.
class Levels extends Control:
	const NAMES := ["B", "M", "H"]
	const BAR_W := 40.0
	var values := Vector3.ZERO

	func _init() -> void:
		custom_minimum_size = Vector2(3 * (12 + BAR_W) + 2 * 12, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(v: Vector3) -> void:
		values = v
		queue_redraw()

	func _draw() -> void:
		var f := Style.font(500, true)
		var x := 0.0
		var cy := size.y * 0.5
		for i in 3:
			draw_string(f, Vector2(x, cy + 4), NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Style.ink(0.45))
			x += 12
			draw_rect(Rect2(x, cy - 1, BAR_W, 2), Style.ink(0.14))
			draw_rect(Rect2(x, cy - 1, BAR_W * clampf(values[i], 0.0, 1.0), 2), Style.ink(0.85))
			x += BAR_W + 12
