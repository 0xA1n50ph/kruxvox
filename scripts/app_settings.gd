extends RefCounted
## Configurações do aplicativo (menu ESC): geral (idioma), vídeo, gráficos e áudio.
## Não fazem parte das receitas: ficam em user://settings.cfg e valem para qualquer cena.
## Cada seção é descrita por um esquema (params.gd), como o resto do projeto; o menu
## (ui/settings_menu.gd) é gerado a partir deles. A seção "analysis" é o próprio
## dicionário main.audio (esquema em scene_schema.gd), também persistido aqui.
## Dispositivos de áudio são guardados pelo nome (a ordem da lista muda entre sessões).

const P := preload("res://scripts/params.gd")
const S := preload("res://scripts/scene_schema.gd")
const I18n := preload("res://scripts/i18n.gd")

const PATH := "user://settings.cfg"
const SECTIONS := ["general", "video", "graphics", "sound"]

const WINDOW_MODES := ["Janela", "Janela maximizada", "Tela cheia", "Tela cheia exclusiva"]
const RESOLUTIONS := [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3840, 2160),
]
const FPS_LIMITS := [0, 30, 60, 120, 144, 165, 240]
const DEFAULT_DEVICE := "Default"

## Argumentos de linha de comando que já definem a janela: respeitados, não sobrescritos.
const WINDOW_ARGS := ["--resolution", "--fullscreen", "--maximized", "--windowed", "--position", "--screen"]


static func general_schema() -> Array:
	return [
		P.e("language", "Idioma", I18n.LANGUAGES, 0),
		P.b("check_updates", "Procurar atualizações ao abrir", true,
			{"hint": "Consulta o GitHub uma vez ao abrir para ver se há versão nova. Nada além disso é enviado."}),
	]


static func video_schema() -> Array:
	var res := []
	for r: Vector2i in RESOLUTIONS:
		res.append("%d × %d" % [r.x, r.y])
	var monitors := ["Automático"]
	for i in DisplayServer.get_screen_count():
		monitors.append("Monitor %d" % (i + 1))
	var fps := ["Sem limite"]
	for f: int in FPS_LIMITS.slice(1):
		fps.append("%d FPS" % f)
	return [
		P.e("window_mode", "Modo de exibição", WINDOW_MODES, 0),
		P.e("resolution", "Resolução da janela", res, 1, {"hint": "Usada no modo Janela."}),
		P.e("monitor", "Monitor", monitors, 0),
		P.e("vsync", "Sincronização vertical", ["Desligada", "Ligada", "Adaptativa", "Mailbox"], 1,
			{"hint": "Ligada evita cortes na imagem; Desligada reduz a latência."}),
		P.e("max_fps", "Limite de FPS", fps, 0),
		P.b("hud", "Mostrar informações na tela (H)", true),
	]


static func graphics_schema() -> Array:
	return [
		P.f("render_scale", "Escala da renderização 3D", 0.5, 1.0, 1.0,
			{"fmt": "percent", "hint": "Abaixo de 100% renderiza a cena 3D em menos pixels e amplia."}),
		P.e("upscaler", "Ampliação", ["Bilinear", "AMD FSR 1.0", "AMD FSR 2.2"], 0,
			{"hint": "Como a escala abaixo de 100% é ampliada."}),
		P.f("fsr_sharpness", "Nitidez do FSR", 0.0, 2.0, 0.2,
			{"hint": "0 = mais nítido, 2 = mais suave."}),
		P.e("msaa", "Antisserrilhado MSAA", ["Desligado", "2×", "4×", "8×"], 1),
		P.e("screen_aa", "Antisserrilhado de tela", ["Desligado", "FXAA", "SMAA"], 0),
		P.b("taa", "Antisserrilhado temporal (TAA)", false),
		P.f("post_scale", "Resolução do pós-processamento", 0.5, 1.0, 1.0,
			{"fmt": "percent", "hint": "Resolução do feedback / caleidoscópio. Menos = mais leve."}),
	]


static func sound_schema() -> Array:
	return [
		P.f("volume", "Volume geral", 0.0, 100.0, 100.0,
			{"fmt": "percent100", "hint": "Só o som tocado; o visual continua reagindo igual."}),
		P.b("mute", "Sem som (o visual continua reagindo)", false),
	]


static func schema(section: String) -> Array:
	match section:
		"general":
			return general_schema()
		"video":
			return video_schema()
		"graphics":
			return graphics_schema()
		"sound":
			return sound_schema()
		"analysis":
			return S.audio_schema()
	return []


static func defaults() -> Dictionary:
	var d := {}
	for section: String in SECTIONS:
		d[section] = P.defaults(schema(section))
	d.sound.output_device = DEFAULT_DEVICE
	d.sound.input_device = DEFAULT_DEVICE
	d.general.dismissed_update = ""   # versão cujo aviso foi fechado (não volta a aparecer)
	# Últimas escolhas da janela "Renderizar vídeo" (índices em video_render.gd).
	# format = proporção (ASPECTS); vcodec/acodec/keyint/audio_kbps também são índices;
	# bitrate_mbps é o bitrate manual; advanced = acordeão "Opções avançadas" aberto.
	d.render = {"format": 0, "resolution": 1, "fps": 1, "quality": 1, "folder": "",
		"container": 0, "vcodec": 0, "encoder": 0, "bitrate_mode": 0, "bitrate_mbps": 50,
		"keyint": 1, "acodec": 0, "audio_kbps": 3, "advanced": 0}
	return d


## Em --write-movie e no processo de renderização de vídeo as configurações salvas
## são ignoradas (frames reproduzíveis) e nada é gravado.
static func persistence_enabled() -> bool:
	return Engine.get_write_movie_path() == "" and not is_render_process()


## Processo aberto por video_render.gd para gravar um vídeo (--render=<job>).
static func is_render_process() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--render="):
			return true
	return false


# --- Arquivo -------------------------------------------------------------------

## Preenche `settings` (seções video/graphics/sound) e `analysis` (main.audio) a partir do arquivo.
static func load_into(settings: Dictionary, analysis: Dictionary) -> void:
	if not persistence_enabled():
		return
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for section: String in SECTIONS:
		_read_section(cfg, section, settings[section], schema(section))
	_read_section(cfg, "analysis", analysis, schema("analysis"))
	for key in ["output_device", "input_device"]:
		settings.sound[key] = str(cfg.get_value("sound", key, DEFAULT_DEVICE))
	settings.general.dismissed_update = str(cfg.get_value("general", "dismissed_update", ""))
	for key: String in settings.render:
		var v: Variant = cfg.get_value("render", key, settings.render[key])
		settings.render[key] = str(v) if key == "folder" else int(v)


static func _read_section(cfg: ConfigFile, section: String, values: Dictionary, sch: Array) -> void:
	if not cfg.has_section(section):
		return
	for p: Dictionary in sch:
		if cfg.has_section_key(section, p.id):
			values[p.id] = cfg.get_value(section, p.id)
	P.coerce(sch, values)
	for p: Dictionary in sch:
		match p.type:
			"float":
				values[p.id] = clampf(values[p.id], p.min, p.max)
			"int":
				values[p.id] = clampi(values[p.id], int(p.min), int(p.max))
			"enum":
				values[p.id] = clampi(values[p.id], 0, p.options.size() - 1)


static func save(settings: Dictionary, analysis: Dictionary) -> void:
	if not persistence_enabled():
		return
	var cfg := ConfigFile.new()
	for section: String in SECTIONS:
		for key: String in settings[section]:
			cfg.set_value(section, key, settings[section][key])
	for key: String in analysis:
		cfg.set_value("analysis", key, analysis[key])
	for key: String in settings.render:
		cfg.set_value("render", key, settings.render[key])
	cfg.save(PATH)


# --- Aplicação -----------------------------------------------------------------

static func window_args_given() -> bool:
	for arg in OS.get_cmdline_args():
		for w: String in WINDOW_ARGS:
			if arg == w or arg.begins_with(w + "="):
				return true
	return false


static func apply_all(main: Node, settings: Dictionary) -> void:
	var window_too := persistence_enabled() and not window_args_given()
	for section: String in SECTIONS:
		for p: Dictionary in schema(section):
			if not window_too and p.id in ["window_mode", "resolution", "monitor"]:
				continue
			apply(main, settings, section, p.id)
	apply(main, settings, "sound", "output_device")
	apply(main, settings, "sound", "input_device")


## Aplica um único ajuste (o menu chama isto a cada mudança).
static func apply(main: Node, settings: Dictionary, section: String, key: String) -> void:
	var v: Dictionary = settings[section]
	var win: Window = main.get_window()
	match key:
		"language":
			I18n.set_language(v.language)
		"window_mode":
			_apply_window_mode(win, v)
		"resolution":
			if win.mode == Window.MODE_WINDOWED:
				_apply_window_size(win, v)
		"monitor":
			if v.monitor > 0 and v.monitor - 1 < DisplayServer.get_screen_count():
				win.current_screen = v.monitor - 1
				if win.mode == Window.MODE_WINDOWED:
					win.move_to_center()
		"vsync":
			var modes := [DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_ENABLED,
				DisplayServer.VSYNC_ADAPTIVE, DisplayServer.VSYNC_MAILBOX]
			DisplayServer.window_set_vsync_mode(modes[v.vsync])
		"max_fps":
			Engine.max_fps = FPS_LIMITS[v.max_fps]
		"hud":
			main.hud_layer.visible = v.hud
		"render_scale", "upscaler", "fsr_sharpness":
			var vp: SubViewport = main.scene_vp
			vp.scaling_3d_scale = v.render_scale
			var modes := [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2]
			vp.scaling_3d_mode = modes[v.upscaler]
			vp.fsr_sharpness = v.fsr_sharpness
		"msaa":
			var modes := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
			main.scene_vp.msaa_3d = modes[v.msaa]
		"screen_aa":
			var modes := [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA]
			main.scene_vp.screen_space_aa = modes[v.screen_aa]
		"taa":
			main.scene_vp.use_taa = v.taa
		"post_scale":
			main.post_scale = v.post_scale
			main._resize()
		"volume", "mute":
			AudioServer.set_bus_volume_db(0, linear_to_db(v.volume / 100.0) if v.volume > 0.0 else -80.0)
			AudioServer.set_bus_mute(0, v.mute or v.volume <= 0.0)
		"output_device":
			if v.output_device in AudioServer.get_output_device_list():
				AudioServer.output_device = v.output_device
		"input_device":
			if v.input_device in AudioServer.get_input_device_list():
				main.analyzer.set_input_device(v.input_device)


static func _apply_window_mode(win: Window, v: Dictionary) -> void:
	match v.window_mode:
		0:
			win.mode = Window.MODE_WINDOWED
			_apply_window_size(win, v)
		1:
			win.mode = Window.MODE_MAXIMIZED
		2:
			win.mode = Window.MODE_FULLSCREEN
		3:
			win.mode = Window.MODE_EXCLUSIVE_FULLSCREEN


static func _apply_window_size(win: Window, v: Dictionary) -> void:
	var target: Vector2i = RESOLUTIONS[v.resolution]
	var usable := DisplayServer.screen_get_usable_rect(win.current_screen).size
	if usable.x > 0 and usable.y > 0:
		target = Vector2i(mini(target.x, usable.x), mini(target.y, usable.y))
	win.size = target
	win.move_to_center()


## Índice do modo de exibição atual (para sincronizar com a tecla F, por exemplo).
static func window_mode_index(win: Window) -> int:
	match win.mode:
		Window.MODE_MAXIMIZED:
			return 1
		Window.MODE_FULLSCREEN:
			return 2
		Window.MODE_EXCLUSIVE_FULLSCREEN:
			return 3
	return 0
