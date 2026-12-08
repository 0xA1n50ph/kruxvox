extends Node3D
## Orquestra o visualizador. Todo o visual é descrito por `state` (uma "receita"):
##   state.layers[id]  parâmetros de cada camada (scripts/visuals/*)
##   state.camera      camera_rig.gd
##   state.post        pós-processamento (feedback Hydra + cor final)
##   state.env         glow, névoa, fundo
##   state.palette     cores A/B/C
## A interface (ui/control_panel.gd), o RANDOM (randomizer.gd) e as cenas salvas
## (presets.gd) só leem/escrevem nesse dicionário.

const AudioAnalyzer := preload("res://scripts/audio_analyzer.gd")
const P := preload("res://scripts/params.gd")
const S := preload("res://scripts/scene_schema.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const Randomizer := preload("res://scripts/randomizer.gd")
const Presets := preload("res://scripts/presets.gd")
const ControlPanel := preload("res://scripts/ui/control_panel.gd")
const AppSettings := preload("res://scripts/app_settings.gd")
const I18n := preload("res://scripts/i18n.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const Intro := preload("res://scripts/ui/intro.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const UpdateCheck := preload("res://scripts/update_check.gd")
const VideoRender := preload("res://scripts/video_render.gd")
const RenderDialog := preload("res://scripts/ui/render_dialog.gd")
const POST_SHADER := preload("res://shaders/post_feedback.gdshader")
const COLOR_SHADER := preload("res://shaders/post_color.gdshader")

## [id, script, título]
const LAYERS := [
	["orb", preload("res://scripts/visuals/orb.gd"), "Orbe"],
	["tunnel", preload("res://scripts/visuals/osc_tunnel.gd"), "Túnel Osc"],
	["grid", preload("res://scripts/visuals/cube_grid.gd"), "Grade"],
	["shapes", preload("res://scripts/visuals/shapes.gd"), "Formas"],
	["terrain", preload("res://scripts/visuals/spectro_terrain.gd"), "Espectrograma"],
	["raymarch", preload("res://scripts/visuals/raymarch.gd"), "Raymarch"],
	["inst_a", preload("res://scripts/visuals/instances.gd"), "Instâncias A"],
	["inst_b", preload("res://scripts/visuals/instances.gd"), "Instâncias B"],
]
const HISTORY_MAX := 60

var analyzer: AudioAnalyzer
var camera: Camera3D
var rig: CameraRig
var scene_vp: SubViewport
var env: Environment
var visuals := {}
var layer_order: Array[String] = []

var state := {}
var audio := {}
## Configurações do app (menu ESC, app_settings.gd): vídeo, gráficos, som. Não entram nas receitas.
var settings := {}
var locks := {"layers": false, "palette": false, "camera": false, "post": false, "env": false}
var seed_value := 0
var scene_name := "Orbe"
var auto_random_beats := 0
var mutate_amount := 0.12
var history: Array[String] = []

var fb_vps: Array[SubViewport] = []
var fb_mats: Array[ShaderMaterial] = []
var fb_frame := 0
var display: TextureRect
var grade_rect: ColorRect
var display_mat: ShaderMaterial
var kaleid_rot := 0.0
var fb_shift_y := 0.0
## Fração da resolução da janela usada pelos buffers de feedback (configuração "Gráficos").
var post_scale := 1.0
## Tamanho fixo da imagem (renderização de vídeo); zero = acompanha a janela.
var render_size := Vector2i.ZERO

var bands_img: Image
var bands_tex: ImageTexture

var panel: ControlPanel
var settings_menu: SettingsMenu
## Splash + menu inicial; null depois de fechado (ou em --write-movie).
var intro: Intro
var hud: Hud
var hud_layer: CanvasLayer
var file_dialog: FileDialog
## Janela "Renderizar vídeo" (tecla G).
var render_dialog: RenderDialog
## Só no processo de renderização (--render=<job>): conduz a gravação do vídeo.
var video_render: VideoRender
## Aviso de nova versão (consulta a última release do GitHub).
var updater: UpdateCheck

var col_a := Color.WHITE
var col_b := Color.WHITE
var col_c := Color.WHITE
var beat_count := 0
var kick := 0.0
var elapsed := 0.0
## Modo "Resposta ao som": presença global suavizada (0 = silêncio, 1 = som complexo).
var presence := 0.0
var presence_target := 0.0


func _ready() -> void:
	analyzer = AudioAnalyzer.new()
	# Analisa antes do _process deste nó; senão os visuais usam o áudio do frame anterior.
	analyzer.process_priority = -100
	add_child(analyzer)
	analyzer.beat.connect(_on_beat)

	bands_img = Image.create(AudioAnalyzer.BAND_COUNT, 1, false, Image.FORMAT_RF)
	bands_tex = ImageTexture.create_from_image(bands_img)

	state = {
		"layers": {},
		"camera": P.defaults(CameraRig.schema()),
		"post": P.defaults(S.post_schema()),
		"env": P.defaults(S.env_schema()),
		"palette": P.defaults(S.palette_schema()),
		"response": P.defaults(S.response_schema()),
	}
	audio = P.defaults(S.audio_schema())
	settings = AppSettings.defaults()
	AppSettings.load_into(settings, audio)
	var render_job := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lang="):
			settings.general.language = 1 if arg.get_slice("=", 1).begins_with("pt") else 0
		elif arg.begins_with("--render="):
			render_job = VideoRender.load_job(arg.trim_prefix("--render="))
			settings.general.language = int(render_job.get("language", 0))
	# Antes de montar a interface, para os textos montados com tr() já saírem no idioma certo.
	I18n.set_language(settings.general.language)
	col_a = state.palette.a
	col_b = state.palette.b
	col_c = state.palette.c

	_build_viewports()
	_build_environment()
	rig = CameraRig.new(self)
	for def in LAYERS:
		var v = def[1].new()
		v.id = def[0]
		state.layers[def[0]] = {}
		scene_vp.add_child(v)
		v.setup(self, state.layers[def[0]])
		v.title = def[2]
		visuals[def[0]] = v
		layer_order.append(def[0])
	updater = UpdateCheck.new()
	add_child(updater)
	updater.changed.connect(_on_update_status)
	_build_ui()
	load_builtin(0, false)

	get_window().files_dropped.connect(_on_files_dropped)
	get_window().size_changed.connect(_resize)
	AppSettings.apply_all(self, settings)
	_resize()
	if AppSettings.is_render_process():
		_start_render(render_job)
		return

	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--scene="):
			load_builtin(int(arg.get_slice("=", 1)) - 1, false)
		elif arg.begins_with("--seed="):
			apply_seed(int(arg.get_slice("=", 1)))
		elif arg == "--panel":
			panel.visible = true
		elif arg == "--settings":
			settings_menu.open()
		elif arg == "--support":
			settings_menu.open()
			settings_menu.open_support()
		elif arg == "--video":
			render_dialog.open.call_deferred()
		elif arg == "--response":
			state.response.enabled = true
			panel.refresh()
	if (Engine.get_write_movie_path() == "" and not args.has("--no-intro")) or args.has("--intro"):
		_show_intro()
	if args.has("--loopback"):
		analyzer.start_loopback()
	elif not args.is_empty() and not args[0].begins_with("--"):
		analyzer.load_file(args[0])
	if settings.general.check_updates:
		updater.check()


# --- Construção ----------------------------------------------------------------

func _build_viewports() -> void:
	scene_vp = SubViewport.new()
	scene_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scene_vp.msaa_3d = Viewport.MSAA_2X
	add_child(scene_vp)

	camera = Camera3D.new()
	camera.far = 300.0
	scene_vp.add_child(camera)
	camera.make_current()

	for i in 2:
		var vp := SubViewport.new()
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var rect := ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		var mat := ShaderMaterial.new()
		mat.shader = POST_SHADER
		mat.set_shader_parameter("scene_tex", scene_vp.get_texture())
		rect.material = mat
		vp.add_child(rect)
		add_child(vp)
		fb_vps.append(vp)
		fb_mats.append(mat)
	# Cada buffer lê o frame anterior do outro.
	fb_mats[0].set_shader_parameter("prev_tex", fb_vps[1].get_texture())
	fb_mats[1].set_shader_parameter("prev_tex", fb_vps[0].get_texture())

	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	display = TextureRect.new()
	display.set_anchors_preset(Control.PRESET_FULL_RECT)
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(display)
	# Camada de cor final: lê a tela (com mipmaps para medir o brilho médio).
	var grade := ColorRect.new()
	grade.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display_mat = ShaderMaterial.new()
	display_mat.shader = COLOR_SHADER
	grade.material = display_mat
	layer.add_child(grade)
	grade_rect = grade


func _resize() -> void:
	var s := get_window().size
	if render_size != Vector2i.ZERO:
		s = render_size
	s = Vector2i(maxi(s.x, 16), maxi(s.y, 16))
	scene_vp.size = s
	var fb_size := Vector2i(maxi(roundi(s.x * post_scale), 16), maxi(roundi(s.y * post_scale), 16))
	for vp in fb_vps:
		vp.size = fb_size
	for m in fb_mats:
		m.set_shader_parameter("aspect", float(s.x) / s.y)


func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.15, 0.15, 0.25)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	scene_vp.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.4
	scene_vp.add_child(sun)


func _build_ui() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 1
	add_child(hud_layer)
	hud = Hud.new()
	hud_layer.add_child(hud)
	hud.setup()
	hud.update_opened.connect(updater.open_release_page)
	hud.update_dismissed.connect(func() -> void:
		settings.general.dismissed_update = updater.latest
		save_settings()
		hud.set_update(""))

	panel = ControlPanel.new()
	hud_layer.add_child(panel)
	panel.setup(self)
	panel.visible = false

	# Camada própria: continua visível mesmo com o HUD escondido (H).
	var menu_layer := CanvasLayer.new()
	menu_layer.layer = 10
	add_child(menu_layer)
	settings_menu = SettingsMenu.new()
	menu_layer.add_child(settings_menu)
	settings_menu.setup(self)
	render_dialog = RenderDialog.new()
	menu_layer.add_child(render_dialog)
	render_dialog.setup(self)

	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.filters = PackedStringArray(["*.wav, *.ogg, *.mp3 ; " + tr("Áudio")])
	file_dialog.use_native_dialog = true
	file_dialog.file_selected.connect(_load_file)
	add_child(file_dialog)


## Aviso no HUD quando há versão nova que a pessoa ainda não dispensou.
func _on_update_status() -> void:
	var available := updater.status == UpdateCheck.Status.AVAILABLE
	var dismissed: bool = updater.latest == settings.general.dismissed_update
	hud.set_update(updater.latest if available and not dismissed else "")


## Processo de renderização: aplica a cena e os ajustes da tarefa, renderiza na
## qualidade máxima (independente das configurações gráficas) e entrega a
## gravação a video_render.gd. Sem intro, HUD, atalhos nem configurações salvas.
func _start_render(job: Dictionary) -> void:
	hud_layer.visible = false
	panel.visible = false
	var win := get_window()
	win.title = "KRUXVOX — " + tr("Renderizando vídeo")
	win.mode = Window.MODE_WINDOWED
	win.size = Vector2i(1120, 630)
	win.move_to_center()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	video_render = VideoRender.new()
	add_child(video_render)
	if job.is_empty():
		video_render.fail_without_job()
		return
	if job.get("recipe_json") is String:
		apply_recipe(Presets.from_json(job.recipe_json), true)
	scene_name = str(job.get("scene_name", scene_name))
	if job.get("analysis") is Dictionary:
		audio.merge(job.analysis, true)
		P.coerce(S.audio_schema(), audio)
	render_size = Vector2i(int(job.width), int(job.height))
	scene_vp.scaling_3d_scale = 1.0
	scene_vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	scene_vp.msaa_3d = Viewport.MSAA_4X
	scene_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	scene_vp.use_taa = false
	post_scale = 1.0
	_resize()
	video_render.setup(self, job, display, grade_rect)


func _show_intro() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	intro = Intro.new()
	layer.add_child(intro)
	intro.setup()
	intro.finished.connect(func() -> void:
		intro = null
		layer.queue_free())


# --- Atualização por frame -----------------------------------------------------

func _process(delta: float) -> void:
	elapsed += delta
	_apply_audio_settings()
	kick *= exp(-delta * audio.kick_decay)

	var pal: Dictionary = state.palette
	var blend := 1.0 - exp(-delta * pal.transition)
	col_a = col_a.lerp(pal.a, blend)
	col_b = col_b.lerp(pal.b, blend)
	col_c = col_c.lerp(pal.c, blend)

	for i in AudioAnalyzer.BAND_COUNT:
		bands_img.set_pixel(i, 0, Color(analyzer.bands[i], 0, 0))
	bands_tex.update(bands_img)

	_apply_env()
	_update_presence(delta)
	var resp: Dictionary = state.response
	for id in layer_order:
		var v = visuals[id]
		if not v.cfg.enabled:
			continue
		if resp.enabled:
			var start: float = v.cfg.appear_at
			v.reveal = smoothstep(start, start + resp.span, presence)
		else:
			v.reveal = 1.0
		v.visible = v.reveal > 0.0
		if v.visible:
			v.update(delta)
	rig.update(delta)
	_update_post(delta)
	if hud_layer.visible:
		_update_hud()


## Presença: 0 em silêncio; com som, vai de `floor` até 1 conforme a complexidade.
## Sobe e desce em velocidade linear (grow/fade por segundo) para não piscar.
func _update_presence(delta: float) -> void:
	var r: Dictionary = state.response
	if analyzer.level_raw < r.silence:
		presence_target = 0.0
	else:
		presence_target = r.floor + (1.0 - r.floor) * clampf(analyzer.complexity_raw * r.gain, 0.0, 1.0)
	var speed: float = r.grow if presence_target > presence else r.fade
	presence = move_toward(presence, presence_target, speed * delta)


func _apply_audio_settings() -> void:
	analyzer.gain_db = audio.gain_db
	analyzer.beat_ratio = audio.beat_ratio
	analyzer.beat_floor = audio.beat_floor
	analyzer.attack_speed = audio.attack
	analyzer.release_speed = audio.release


func _apply_env() -> void:
	var e: Dictionary = state.env
	env.background_color = e.bg
	env.glow_intensity = e.glow
	env.glow_strength = e.glow_strength
	env.glow_bloom = e.bloom
	env.glow_hdr_threshold = e.threshold
	env.fog_density = e.fog
	env.fog_light_color = e.bg
	env.tonemap_exposure = e.exposure


func _update_post(delta: float) -> void:
	var p: Dictionary = state.post
	for k in ["auto_gain", "gain_target", "posterize", "brightness", "contrast", "saturation", "invert", "vignette"]:
		display_mat.set_shader_parameter(k, p[k])
	if not p.enabled:
		display.texture = scene_vp.get_texture()
		return
	var a := analyzer
	kaleid_rot += delta * p.kaleid_speed * (1.0 + a.mid * 3.0)
	var cur := fb_frame % 2
	fb_frame += 1
	var m := fb_mats[cur]
	m.set_shader_parameter("time", elapsed)
	m.set_shader_parameter("feedback", p.feedback)
	m.set_shader_parameter("fb_zoom", p.fb_zoom + a.bass * p.zoom_bass)
	m.set_shader_parameter("fb_rotate", p.fb_rotate * (1.0 + a.mid * 2.0))
	m.set_shader_parameter("fb_hue", p.fb_hue)
	m.set_shader_parameter("fb_modulate", p.fb_modulate)
	m.set_shader_parameter("fb_shift", Vector2(0.0, p.fb_drift))
	m.set_shader_parameter("kaleid", int(p.kaleid))
	m.set_shader_parameter("kaleid_rot", kaleid_rot)
	m.set_shader_parameter("mirror", int(p.mirror))
	m.set_shader_parameter("modulate", p.modulate + a.high * p.modulate_high)
	m.set_shader_parameter("mod_freq", p.mod_freq)
	m.set_shader_parameter("pixelate", p.pixelate)
	m.set_shader_parameter("chroma", p.chroma + kick * p.chroma_kick)
	m.set_shader_parameter("blend_mode", int(p.blend_mode))
	fb_vps[cur].render_target_update_mode = SubViewport.UPDATE_ONCE
	display.texture = fb_vps[cur].get_texture()


func band_color(t: float) -> Color:
	return col_a.lerp(col_b, t * 2.0) if t < 0.5 else col_b.lerp(col_c, (t - 0.5) * 2.0)


func _update_hud() -> void:
	var source: String
	if analyzer.source == AudioAnalyzer.Source.LOOPBACK:
		source = tr("AO VIVO: saída do Windows")
		if not analyzer.is_helper_running():
			source += tr("  — helper de captura parou (pressione M de novo)")
		elif not analyzer.is_loopback_receiving():
			source += tr("  — aguardando som...")
	elif analyzer.source == AudioAnalyzer.Source.MIC:
		source = tr("AO VIVO: entrada %s") % AudioServer.input_device
	elif analyzer.current_file != "":
		source = "%s  %s / %s%s" % [
			analyzer.current_file.get_file(),
			_fmt_time(analyzer.get_position()),
			_fmt_time(analyzer.get_length()),
			tr("  [pausado]") if analyzer.is_paused() else "",
		]
	else:
		source = tr("Nenhum áudio — pressione M para usar o que está tocando no PC, ou arraste um .wav/.ogg/.mp3")
	var active := PackedStringArray()
	for id in layer_order:
		if visuals[id].cfg.enabled:
			active.append(tr(visuals[id].title))
	var meta := tr("CENA %s   ·   CAMADAS %s   ·   CÂMERA %s") % [
		scene_label(), ", ".join(active) if not active.is_empty() else tr("nenhuma"),
		tr(CameraRig.MODES[int(state.camera.mode)]),
	]
	var response := -1.0
	var response_text := ""
	if state.response.enabled:
		response = presence
		response_text = tr("%.2f  ·  complexidade %.2f") % [presence, analyzer.complexity_raw]
		if presence_target <= 0.0:
			response_text += "  ·  " + tr("silêncio: nada a mostrar")
	hud.set_info(source, meta, Vector3(analyzer.bass, analyzer.mid, analyzer.high),
		Engine.get_frames_per_second(), response, response_text,
		tr("ERRO: %s") % analyzer.last_error if analyzer.last_error != "" else "",
		not panel.visible)


## Nome da cena atual no idioma da interface. `scene_name` guarda a chave em português
## ("Orbe", "colada"), com os sufixos "*" (mutada) e " (desfeito)" acumulados.
func scene_label() -> String:
	var core := scene_name
	var tail := ""
	while true:
		if core.ends_with("*"):
			core = core.trim_suffix("*")
			tail = "*" + tail
		elif core.ends_with(" (desfeito)"):
			core = core.trim_suffix(" (desfeito)")
			tail = tr(" (desfeito)") + tail
		else:
			break
	return tr(core) + tail


func _fmt_time(sec: float) -> String:
	return "%d:%02d" % [int(sec) / 60, int(sec) % 60]


# --- Estado: cenas, random, histórico ------------------------------------------

func section_schema(section: String) -> Array:
	match section:
		"camera":
			return CameraRig.schema()
		"post":
			return S.post_schema()
		"env":
			return S.env_schema()
		"palette":
			return S.palette_schema()
		"response":
			return S.response_schema()
	return []


## Aplica uma receita. Com reset, o que não estiver na receita volta ao padrão
## (paleta e resposta ao som só mudam se a receita trouxer).
func apply_recipe(recipe: Dictionary, reset := true) -> void:
	for section in ["camera", "post", "env", "palette", "response"]:
		var sch := section_schema(section)
		if reset and section != "palette" and section != "response":
			P.reset(sch, state[section])
		if recipe.get(section) is Dictionary:
			state[section].merge(recipe[section], true)
			P.coerce(sch, state[section])
	var layers: Dictionary = recipe.get("layers", {}) if recipe.get("layers") is Dictionary else {}
	for id in layer_order:
		var v = visuals[id]
		if reset:
			P.reset(v.full_schema(), v.cfg)
		if layers.get(id) is Dictionary:
			v.cfg.merge(layers[id], true)
			P.coerce(v.full_schema(), v.cfg)
		v.apply_config()
	if panel:
		panel.refresh()


func apply_layers_config() -> void:
	for id in layer_order:
		visuals[id].apply_config()
	if panel:
		panel.refresh()


func push_history() -> void:
	history.append(Presets.to_json(state))
	if history.size() > HISTORY_MAX:
		history.pop_front()


func undo() -> void:
	if history.is_empty():
		return
	apply_recipe(Presets.from_json(history.pop_back()), true)
	scene_name += " (desfeito)"


func load_builtin(idx: int, record := true) -> void:
	var list := Presets.builtin()
	if idx < 0 or idx >= list.size():
		return
	if record:
		push_history()
	apply_recipe(list[idx].recipe, true)
	scene_name = list[idx].name


func load_saved(name: String) -> bool:
	var recipe := Presets.load_saved(name)
	if recipe.is_empty():
		return false
	push_history()
	apply_recipe(recipe, true)
	scene_name = name
	return true


func save_current(name: String) -> bool:
	if Presets.save(name, state):
		scene_name = name
		return true
	return false


func copy_json() -> void:
	DisplayServer.clipboard_set(Presets.to_json(state))


func paste_json() -> bool:
	var recipe := Presets.from_json(DisplayServer.clipboard_get())
	if recipe.is_empty():
		return false
	push_history()
	apply_recipe(recipe, true)
	scene_name = "colada"
	return true


func make_rng(s: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(s)
	return rng


## RANDOM: nova seed e nova combinação (respeitando as travas).
func randomize_scene() -> void:
	apply_seed(randi() % 1000000)


func apply_seed(s: int) -> void:
	push_history()
	seed_value = s
	Randomizer.randomize_state(self, make_rng(s), locks)
	scene_name = "seed %d" % s
	apply_layers_config()


func mutate() -> void:
	push_history()
	Randomizer.mutate_state(self, make_rng(randi()), locks, mutate_amount)
	scene_name = "%s*" % scene_name.trim_suffix("*")
	apply_layers_config()


func random_section(section: String) -> void:
	push_history()
	Randomizer.randomize_section(self, make_rng(randi()), section)
	apply_layers_config()


func random_layer(id: String) -> void:
	push_history()
	Randomizer.randomize_layer(self, make_rng(randi()), id)
	apply_layers_config()


func next_palette() -> void:
	var names := S.PALETTES
	var idx := 0
	for i in names.size():
		if names[i].a.is_equal_approx(state.palette.a):
			idx = i + 1
	var p: Dictionary = names[idx % names.size()]
	state.palette.a = p.a
	state.palette.b = p.b
	state.palette.c = p.c
	panel.refresh()


# --- Eventos -------------------------------------------------------------------

func _on_beat(strength: float) -> void:
	kick = clampf(0.6 + strength * 2.0, 0.0, 1.0)
	for id in layer_order:
		if visuals[id].cfg.enabled:
			visuals[id].on_beat(strength)
	beat_count += 1
	if auto_random_beats > 0 and beat_count % auto_random_beats == 0:
		randomize_scene()


func _load_file(path: String) -> void:
	analyzer.load_file(path)


func open_file_dialog() -> void:
	file_dialog.popup_centered_ratio(0.6)


func _on_files_dropped(files: PackedStringArray) -> void:
	if files.is_empty():
		return
	if files[0].get_extension().to_lower() == "json":
		var recipe := Presets.from_json(FileAccess.get_file_as_string(files[0]))
		if not recipe.is_empty():
			push_history()
			apply_recipe(recipe, true)
			scene_name = files[0].get_file().get_basename()
		return
	_load_file(files[0])


func save_settings() -> void:
	settings.video.window_mode = AppSettings.window_mode_index(get_window())
	settings.video.hud = hud_layer.visible
	settings.sound.output_device = AudioServer.output_device
	settings.sound.input_device = AudioServer.input_device
	AppSettings.save(settings, audio)


func quit_app() -> void:
	get_tree().quit()


func _exit_tree() -> void:
	save_settings()


func _unhandled_input(event: InputEvent) -> void:
	if intro or video_render:
		return   # a intro trata as próprias teclas; a renderização não tem atalhos
	if render_dialog.visible:
		var rk := event as InputEventKey
		if rk and rk.pressed and not rk.echo and rk.keycode == KEY_ESCAPE:
			render_dialog.close()
			get_viewport().set_input_as_handled()
		return
	if settings_menu.visible:
		# Com o menu aberto, os atalhos do visualizador ficam desligados.
		var k := event as InputEventKey
		if k and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			settings_menu.escape()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().gui_release_focus()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode >= KEY_1 and key.keycode <= KEY_9:
		load_builtin(key.keycode - KEY_1)
		return
	match key.keycode:
		KEY_TAB:
			# O painel vive na camada do HUD: com a interface escondida (H), Tab a reexibe
			# já com o painel aberto.
			if not hud_layer.visible:
				hud_layer.visible = true
				settings.video.hud = true
				panel.visible = true
			else:
				panel.visible = not panel.visible
		KEY_R:
			randomize_scene()
		KEY_T:
			mutate()
		KEY_Z:
			undo()
		KEY_P:
			state.post.enabled = not state.post.enabled
			panel.refresh()
		KEY_V:
			state.response.enabled = not state.response.enabled
			panel.refresh()
		KEY_O:
			open_file_dialog()
		KEY_G:
			render_dialog.open()
		KEY_SPACE:
			analyzer.toggle_pause()
		KEY_LEFT:
			analyzer.seek(-5.0)
		KEY_RIGHT:
			analyzer.seek(5.0)
		KEY_M:
			analyzer.toggle_source(AudioAnalyzer.Source.LOOPBACK)
		KEY_N:
			analyzer.toggle_source(AudioAnalyzer.Source.MIC)
		KEY_D:
			analyzer.next_input_device()
		KEY_C:
			next_palette()
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			audio.gain_db = minf(audio.gain_db + 3.0, 30.0)
			panel.refresh()
		KEY_MINUS, KEY_KP_SUBTRACT:
			audio.gain_db = maxf(audio.gain_db - 3.0, -30.0)
			panel.refresh()
		KEY_H:
			hud_layer.visible = not hud_layer.visible
			settings.video.hud = hud_layer.visible
		KEY_F:
			var full := get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
			settings.video.window_mode = 0 if full else 2
			AppSettings.apply(self, settings, "video", "window_mode")
		KEY_ESCAPE:
			settings_menu.open()
