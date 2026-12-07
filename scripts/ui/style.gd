extends RefCounted
## Identidade visual do KRUXVOX: cores, fontes, o Theme global e peças reutilizadas
## (marca, rótulos "eyebrow", teclas). Cada raiz de interface faz `theme = Style.theme(n)`;
## seus filhos e popups herdam daqui.
##
## Direção: minimalista e técnica, como painel de equipamento de áudio. Chão grafite
## neutro (sem matiz), texto branco em opacidades e um único acento laranja de
## sinalização (paleta "graphite-safety-orange"); Geist para interface, Geist Mono
## para números, teclas e rótulos. Cantos quase retos, linhas de 1 px, sem brilho/neon.
## O acento marca só estado e ação (botão principal, slider, toggle ligado, aba ativa).
## Sem sombras em cartões: a sombra do StyleBoxFlat é um retângulo inteiro e aparece
## como ponta quadrada atrás dos cantos arredondados.

const BG := Color("18191b")
const SURFACE := Color("222427")
const INK := Color("ffffff")
const ACCENT := Color("ff4a1f")
const ACCENT_INK := Color("111214")   # texto sobre o acento
const DANGER := Color("ff6b6b")
const RADIUS := 3

const SANS := preload("res://fonts/Geist.ttf")
const MONO := preload("res://fonts/GeistMono.ttf")

static var _fonts := {}
static var _themes := {}


## Tema da interface, com o tamanho de fonte padrão pedido (em cache). Cada raiz de
## interface (painel, HUD, menu, abertura) aplica o seu: a herança de Theme não
## atravessa CanvasLayer, então definir só na janela não basta.
static func theme(font_size := 13) -> Theme:
	if not _themes.has(font_size):
		var t := build_theme()
		t.default_font_size = font_size
		_themes[font_size] = t
	return _themes[font_size]


static func ink(alpha: float) -> Color:
	return Color(INK, alpha)


## Fonte com peso (eixo wght) e espaçamento entre letras, em cache.
static func font(weight := 400, mono := false, spacing := 0) -> FontVariation:
	var key := "%d|%s|%d" % [weight, mono, spacing]
	if _fonts.has(key):
		return _fonts[key]
	var f := FontVariation.new()
	f.base_font = MONO if mono else SANS
	var ts := TextServerManager.get_primary_interface()
	f.variation_opentype = {ts.name_to_tag("wght"): weight}
	f.spacing_glyph = spacing
	_fonts[key] = f
	return f


static func box(bg: Color, border := Color(0, 0, 0, 0), border_w := 0, radius := RADIUS,
		pad_x := 10.0, pad_y := 6.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.anti_aliasing = radius > 0
	return sb


static func empty(pad_x := 0.0, pad_y := 0.0) -> StyleBoxEmpty:
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


# --- Theme ---------------------------------------------------------------------

static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(400)
	t.default_font_size = 13

	t.set_color("font_color", "Label", ink(0.82))

	_buttons(t)
	_toggles(t)
	_sliders(t)
	_fields(t)
	_popups(t)
	_tabs(t)
	_scroll(t)

	t.set_stylebox("panel", "PanelContainer", box(Color(BG, 0.94), ink(0.08), 1, RADIUS + 1, 0, 0))
	t.set_stylebox("panel", "Panel", box(Color(BG, 0.94), ink(0.08), 1, RADIUS + 1, 0, 0))
	var sep := StyleBoxLine.new()
	sep.color = ink(0.08)
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 1)
	return t


static func _button_colors(t: Theme, type: String, normal: Color, hover: Color, pressed: Color) -> void:
	t.set_color("font_color", type, normal)
	t.set_color("font_hover_color", type, hover)
	t.set_color("font_focus_color", type, normal)
	t.set_color("font_pressed_color", type, pressed)
	t.set_color("font_hover_pressed_color", type, pressed)
	t.set_color("font_disabled_color", type, ink(0.28))
	t.set_color("icon_normal_color", type, normal)
	t.set_color("icon_hover_color", type, hover)
	t.set_color("icon_pressed_color", type, pressed)
	t.set_color("icon_hover_pressed_color", type, pressed)
	t.set_color("icon_focus_color", type, normal)


static func _buttons(t: Theme) -> void:
	# Botão padrão: tonal, borda de 1 px que acende no hover.
	var focus := box(Color(0, 0, 0, 0), Color(ACCENT, 0.7), 1)
	focus.draw_center = false
	for type in ["Button", "OptionButton", "ColorPickerButton", "MenuButton"]:
		t.set_stylebox("normal", type, box(ink(0.04), ink(0.09), 1))
		t.set_stylebox("hover", type, box(ink(0.08), ink(0.2), 1))
		t.set_stylebox("pressed", type, box(Color(ACCENT, 0.14), Color(ACCENT, 0.55), 1))
		t.set_stylebox("hover_pressed", type, box(Color(ACCENT, 0.18), Color(ACCENT, 0.7), 1))
		t.set_stylebox("disabled", type, box(ink(0.02), ink(0.05), 1))
		t.set_stylebox("focus", type, focus)
		_button_colors(t, type, ink(0.86), INK, ACCENT)
		t.set_font("font", type, font(500))
	t.set_icon("arrow", "OptionButton", chevron(ink(0.5)))
	t.set_constant("arrow_margin", "OptionButton", 8)
	t.set_constant("h_separation", "Button", 8)

	# Principal: preenchido com o acento. Um por tela.
	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", box(ACCENT, Color(0, 0, 0, 0), 0, RADIUS, 16, 8))
	t.set_stylebox("hover", "PrimaryButton", box(ACCENT.lightened(0.1), Color(0, 0, 0, 0), 0, RADIUS, 16, 8))
	t.set_stylebox("pressed", "PrimaryButton", box(ACCENT.darkened(0.12), Color(0, 0, 0, 0), 0, RADIUS, 16, 8))
	t.set_stylebox("hover_pressed", "PrimaryButton", box(ACCENT.darkened(0.12), Color(0, 0, 0, 0), 0, RADIUS, 16, 8))
	t.set_stylebox("disabled", "PrimaryButton", box(Color(ACCENT, 0.3), Color(0, 0, 0, 0), 0, RADIUS, 16, 8))
	var pfocus := box(Color(0, 0, 0, 0), ink(0.3), 1)
	pfocus.draw_center = false
	pfocus.expand_margin_left = 2
	pfocus.expand_margin_right = 2
	pfocus.expand_margin_top = 2
	pfocus.expand_margin_bottom = 2
	t.set_stylebox("focus", "PrimaryButton", pfocus)
	_button_colors(t, "PrimaryButton", ACCENT_INK, ACCENT_INK, ACCENT_INK)
	t.set_font("font", "PrimaryButton", font(600))

	# Fantasma: só texto, fundo aparece no hover (ações secundárias, cabeçalhos).
	t.set_type_variation("GhostButton", "Button")
	t.set_stylebox("normal", "GhostButton", empty(10, 6))
	t.set_stylebox("hover", "GhostButton", box(ink(0.06), Color(0, 0, 0, 0), 0, RADIUS, 10, 6))
	t.set_stylebox("pressed", "GhostButton", box(ink(0.1), Color(0, 0, 0, 0), 0, RADIUS, 10, 6))
	t.set_stylebox("hover_pressed", "GhostButton", box(ink(0.1), Color(0, 0, 0, 0), 0, RADIUS, 10, 6))
	t.set_stylebox("disabled", "GhostButton", empty(10, 6))
	_button_colors(t, "GhostButton", ink(0.7), INK, INK)

	# Perigo: fantasma em coral suave (Sair).
	t.set_type_variation("DangerButton", "GhostButton")
	_button_colors(t, "DangerButton", ink(0.6), DANGER, DANGER)

	# Cabeçalho de seção recolhível: mono, maiúsculas, largura total.
	t.set_type_variation("FoldButton", "GhostButton")
	t.set_stylebox("normal", "FoldButton", empty(4, 10))
	t.set_stylebox("hover", "FoldButton", box(ink(0.04), Color(0, 0, 0, 0), 0, RADIUS, 4, 10))
	t.set_stylebox("pressed", "FoldButton", box(ink(0.06), Color(0, 0, 0, 0), 0, RADIUS, 4, 10))
	t.set_stylebox("hover_pressed", "FoldButton", box(ink(0.06), Color(0, 0, 0, 0), 0, RADIUS, 4, 10))
	t.set_font("font", "FoldButton", font(500, true, 1))
	t.set_font_size("font_size", "FoldButton", 11)
	_button_colors(t, "FoldButton", ink(0.62), INK, INK)

	# Chip: botões pequenos de ferramenta (Rnd, Reset), em mono.
	t.set_type_variation("ChipButton", "Button")
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb: StyleBoxFlat = (t.get_stylebox(st, "Button") as StyleBoxFlat).duplicate()
		sb.content_margin_left = 7
		sb.content_margin_right = 7
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		t.set_stylebox(st, "ChipButton", sb)
	t.set_font("font", "ChipButton", font(500, true))
	t.set_font_size("font_size", "ChipButton", 10)
	_button_colors(t, "ChipButton", ink(0.6), INK, ACCENT)


static func _toggles(t: Theme) -> void:
	for type in ["CheckButton", "CheckBox"]:
		t.set_stylebox("normal", type, empty(2, 4))
		t.set_stylebox("hover", type, empty(2, 4))
		t.set_stylebox("pressed", type, empty(2, 4))
		t.set_stylebox("hover_pressed", type, empty(2, 4))
		t.set_stylebox("disabled", type, empty(2, 4))
		var f := box(Color(0, 0, 0, 0), Color(ACCENT, 0.6), 1)
		f.draw_center = false
		t.set_stylebox("focus", type, f)
		_button_colors(t, type, ink(0.78), INK, INK)
		t.set_constant("h_separation", type, 8)
	t.set_icon("checked", "CheckButton", toggle(true, true))
	t.set_icon("unchecked", "CheckButton", toggle(false, true))
	t.set_icon("checked_disabled", "CheckButton", toggle(true, false))
	t.set_icon("unchecked_disabled", "CheckButton", toggle(false, false))
	t.set_icon("checked_mirrored", "CheckButton", toggle(true, true))
	t.set_icon("unchecked_mirrored", "CheckButton", toggle(false, true))


static func _sliders(t: Theme) -> void:
	var track := box(ink(0.12), Color(0, 0, 0, 0), 0, 1, 0, 1)
	var fill := box(Color(ACCENT, 0.85), Color(0, 0, 0, 0), 0, 1, 0, 1)
	var fill_hi := box(ACCENT, Color(0, 0, 0, 0), 0, 1, 0, 1)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
	t.set_icon("grabber", "HSlider", dot(10, INK))
	t.set_icon("grabber_highlight", "HSlider", dot(12, ACCENT))
	t.set_icon("grabber_disabled", "HSlider", dot(10, ink(0.3)))
	t.set_icon("tick", "HSlider", ImageTexture.new())

	t.set_stylebox("background", "ProgressBar", box(ink(0.08), Color(0, 0, 0, 0), 0, 1, 0, 2))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, Color(0, 0, 0, 0), 0, 1, 0, 2))


static func _fields(t: Theme) -> void:
	t.set_stylebox("normal", "LineEdit", box(Color(0, 0, 0, 0.28), ink(0.1), 1, RADIUS, 9, 6))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), Color(ACCENT, 0.7), 1, RADIUS, 9, 6))
	t.set_stylebox("read_only", "LineEdit", box(Color(0, 0, 0, 0.15), ink(0.05), 1, RADIUS, 9, 6))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", ink(0.32))
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("selection_color", "LineEdit", Color(ACCENT, 0.28))
	t.set_color("font_selected_color", "LineEdit", INK)
	t.set_font("font", "LineEdit", font(400, true))
	t.set_font_size("font_size", "LineEdit", 12)


static func _popups(t: Theme) -> void:
	var pop := box(BG, ink(0.12), 1, RADIUS + 1, 4, 4)
	t.set_stylebox("panel", "PopupMenu", pop)
	t.set_stylebox("hover", "PopupMenu", box(ink(0.07), Color(0, 0, 0, 0), 0, RADIUS, 8, 4))
	t.set_color("font_color", "PopupMenu", ink(0.82))
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_color("font_accelerator_color", "PopupMenu", ink(0.4))
	t.set_color("font_disabled_color", "PopupMenu", ink(0.3))
	t.set_color("font_separator_color", "PopupMenu", ink(0.4))
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_constant("item_start_padding", "PopupMenu", 8)
	t.set_constant("item_end_padding", "PopupMenu", 12)
	t.set_icon("radio_checked", "PopupMenu", dot(6, ACCENT))
	t.set_icon("radio_unchecked", "PopupMenu", ImageTexture.new())
	t.set_icon("checked", "PopupMenu", dot(6, ACCENT))
	t.set_icon("unchecked", "PopupMenu", ImageTexture.new())

	var tip := box(BG, ink(0.14), 1, RADIUS, 9, 6)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", ink(0.86))
	t.set_font_size("font_size", "TooltipLabel", 12)

	# Diálogos (confirmação de saída): mesmo cartão do menu.
	var win := box(BG, ink(0.12), 1, RADIUS + 1, 0, 0)
	win.expand_margin_top = 34
	win.expand_margin_left = 1
	win.expand_margin_right = 1
	win.expand_margin_bottom = 1
	t.set_stylebox("embedded_border", "Window", win)
	t.set_stylebox("embedded_unfocused_border", "Window", win)
	t.set_font("title_font", "Window", font(500))
	t.set_font_size("title_font_size", "Window", 13)
	t.set_color("title_color", "Window", ink(0.7))
	t.set_constant("title_height", "Window", 34)
	t.set_stylebox("panel", "AcceptDialog", box(BG, Color(0, 0, 0, 0), 0, 0, 20, 16))
	t.set_constant("buttons_separation", "AcceptDialog", 8)


static func _tabs(t: Theme) -> void:
	var sel := box(Color(0, 0, 0, 0), ACCENT, 0, 0, 14, 10)
	sel.border_width_bottom = 2
	var unsel := box(Color(0, 0, 0, 0), ink(0.0), 0, 0, 14, 10)
	unsel.border_width_bottom = 2
	var hov := box(Color(0, 0, 0, 0), ink(0.2), 0, 0, 14, 10)
	hov.border_width_bottom = 2
	for type in ["TabContainer", "TabBar"]:
		t.set_stylebox("tab_selected", type, sel)
		t.set_stylebox("tab_unselected", type, unsel)
		t.set_stylebox("tab_hovered", type, hov)
		t.set_stylebox("tab_disabled", type, unsel)
		t.set_stylebox("tab_focus", type, empty())
		t.set_color("font_selected_color", type, INK)
		t.set_color("font_unselected_color", type, ink(0.5))
		t.set_color("font_hovered_color", type, ink(0.85))
		t.set_color("font_disabled_color", type, ink(0.25))
		t.set_font("font", type, font(500))
		t.set_font_size("font_size", type, 14)
	var panel := box(Color(0, 0, 0, 0), ink(0.08), 0, 0, 0, 0)
	panel.border_width_top = 1
	t.set_stylebox("panel", "TabContainer", panel)
	t.set_stylebox("tabbar_background", "TabContainer", empty())
	t.set_constant("side_margin", "TabContainer", 0)


static func _scroll(t: Theme) -> void:
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, empty(3, 3))
		t.set_stylebox("scroll_focus", type, empty(3, 3))
		t.set_stylebox("grabber", type, box(ink(0.12), Color(0, 0, 0, 0), 0, 2, 2, 2))
		t.set_stylebox("grabber_highlight", type, box(ink(0.24), Color(0, 0, 0, 0), 0, 2, 2, 2))
		t.set_stylebox("grabber_pressed", type, box(Color(ACCENT, 0.6), Color(0, 0, 0, 0), 0, 2, 2, 2))
		for ic in ["increment", "increment_highlight", "increment_pressed", "decrement", "decrement_highlight", "decrement_pressed"]:
			t.set_icon(ic, type, ImageTexture.new())


# --- Texturas geradas (sem arquivos de imagem) ---------------------------------
# Desenhadas por distância com 1 px de suavização; escala 2× para telas de alta densidade.

static func _raster(w: int, h: int, sdf: Callable, color: Callable) -> ImageTexture:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var c: Color = color.call(p)
			c.a *= clampf(0.5 - float(sdf.call(p)), 0.0, 1.0)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _capsule(p: Vector2, a: Vector2, b: Vector2, r: float) -> float:
	var pa := p - a
	var ba := b - a
	var hh := clampf(pa.dot(ba) / maxf(ba.dot(ba), 1e-6), 0.0, 1.0)
	return (pa - ba * hh).length() - r


## Círculo cheio (pegador do slider, marcador de item).
static func dot(d: int, c: Color) -> ImageTexture:
	var r := d * 0.5
	return _raster(d, d, func(p: Vector2) -> float: return p.distance_to(Vector2(r, r)) - (r - 0.5),
		func(_p: Vector2) -> Color: return c)


## Coração cheio (botão "Apoiar"): dois círculos e um V. Branco por padrão, para o
## botão tingir com icon_*_color.
static func heart(s := 12, c := Color.WHITE) -> ImageTexture:
	var k := s / 12.0
	var c1 := Vector2(3.9, 4.4) * k
	var c2 := Vector2(8.1, 4.4) * k
	var r := 2.5 * k
	var tip := 10.6 * k
	var slope := 4.6 / 6.2
	var sdf := func(p: Vector2) -> float:
		var v := maxf(c1.y - p.y, (absf(p.x - s * 0.5) - (tip - p.y) * slope) / sqrt(1.0 + slope * slope))
		return minf(minf(p.distance_to(c1) - r, p.distance_to(c2) - r), v)
	return _raster(s, s, sdf, func(_p: Vector2) -> Color: return c)


## Chave liga/desliga em pílula. Ligada: trilho no acento, botão escuro à direita.
static func toggle(on: bool, enabled: bool) -> ImageTexture:
	var w := 28
	var h := 16
	var r := h * 0.5
	var knob_x := w - r if on else r
	var a := 1.0 if enabled else 0.35
	var track := Color(ACCENT, a) if on else ink(0.16 * a)
	var knob := ink(a) if on else ink(0.75 * a)
	var kr := r - 3.0
	var sdf := func(p: Vector2) -> float:
		return _capsule(p, Vector2(r, r), Vector2(w - r, r), r - 0.5)
	var col := func(p: Vector2) -> Color:
		var k := clampf(0.5 - (p.distance_to(Vector2(knob_x, r)) - kr), 0.0, 1.0)
		return track.lerp(knob, k)
	return _raster(w, h, sdf, col)


## Chevron para baixo (OptionButton) ou para a direita (seção fechada).
static func chevron(c: Color, right := false) -> ImageTexture:
	var s := 10
	var pts := [Vector2(2.0, 3.5), Vector2(5.0, 6.5), Vector2(8.0, 3.5)]
	if right:
		pts = [Vector2(3.5, 2.0), Vector2(6.5, 5.0), Vector2(3.5, 8.0)]
	var sdf := func(p: Vector2) -> float:
		return minf(_capsule(p, pts[0], pts[1], 0.75), _capsule(p, pts[1], pts[2], 0.75))
	return _raster(s, s, sdf, func(_p: Vector2) -> Color: return c)


# --- Peças ---------------------------------------------------------------------

## Rótulo técnico: mono, maiúsculas, espaçado, discreto.
static func eyebrow(text: String, alpha := 0.45, size := 10) -> Label:
	var l := Label.new()
	l.text = text
	l.uppercase = true
	l.add_theme_font_override("font", font(500, true, 2))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink(alpha))
	return l


## Tecla (Esc, Tab, R...) em mono dentro de uma caixa de 1 px.
static func keycap(key: String) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", box(Color(BG, 0.6), ink(0.22), 1, RADIUS, 6, 2))
	var l := Label.new()
	l.text = key
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font(500, true))
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", ink(0.9))
	pc.add_child(l)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc


## Wordmark "KRUXVOX": Geist médio, maiúsculas bem espaçadas.
static func wordmark(size: int, alpha := 1.0) -> Label:
	var l := Label.new()
	l.text = "KRUXVOX"
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_override("font", font(500, false, int(size * 0.32)))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink(alpha))
	return l


## A marca: cinco barras de espectro cujo contorno forma um losango (o X de KRUXVOX).
## A barra central é a única no acento. `levels` (0..1) anima as alturas; `grow`
## (0..1) é a entrada da abertura.
class Mark extends Control:
	const HEIGHTS := [0.38, 0.7, 1.0, 0.7, 0.38]
	var levels := [0.0, 0.0, 0.0, 0.0, 0.0]
	var grow := 1.0:
		set(v):
			grow = v
			queue_redraw()
	var color := Color.WHITE
	var accent := ACCENT

	func _init(px := 40.0) -> void:
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_levels(v: Array) -> void:
		levels = v
		queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := (size - Vector2(s, s)) * 0.5
		var n := HEIGHTS.size()
		var gap := s * 0.1
		var bw := (s - gap * (n - 1)) / n
		for i in n:
			var stagger := clampf(grow * 1.6 - absf(i - 2) * 0.3, 0.0, 1.0)
			stagger = 1.0 - pow(1.0 - stagger, 3.0)
			var hgt: float = s * HEIGHTS[i] * (0.82 + 0.18 * float(levels[i])) * stagger
			hgt = maxf(hgt, bw * stagger)
			var x := o.x + i * (bw + gap)
			var y := o.y + (s - hgt) * 0.5
			draw_rect(Rect2(x, y, bw, hgt), accent if i == 2 else color)
