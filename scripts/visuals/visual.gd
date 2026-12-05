extends Node3D
## Base das camadas visuais. Várias camadas podem estar ativas ao mesmo tempo; a câmera
## é controlada por camera_rig.gd, não pelas camadas.
##
## Cada camada declara schema() (ver params.gd); os valores ficam em `cfg`, que é o mesmo
## dicionário de main.state.layers[id] — a interface e o random escrevem direto nele.
## apply_config() é chamado após mudanças: deve ser barato e só reconstruir malhas quando
## a "assinatura" estrutural mudar.

const P := preload("res://scripts/params.gd")
const GLOW_SHADER := preload("res://shaders/glow.gdshader")

var main: Node
var id := ""
var title := "Camada"
var cfg: Dictionary = {}
## false para camadas posicionadas no shader/câmera (túnel, raymarch).
var uses_transform := true
## 0..1, definido por main.gd a cada quadro. 1 = camada inteira visível; no modo
## "Resposta ao som" cresce com a complexidade do áudio e cada camada revela seus
## elementos progressivamente (ver appear()).
var reveal := 1.0


func common_schema() -> Array:
	var s := [
		P.b("enabled", "Ativa", false, {"no_random": true}),
		P.f("intensity", "Intensidade", 0.0, 3.0, 1.0, {"rmin": 0.6, "rmax": 1.6}),
		P.f("react", "Reatividade", 0.0, 3.0, 1.0, {"rmin": 0.6, "rmax": 2.0}),
		P.f("appear_at", "Surge com complexidade", 0.0, 0.95, 0.0, {"no_random": true}),
	]
	if uses_transform:
		s += [
			P.f("scale", "Escala", 0.1, 3.0, 1.0, {"rmin": 0.6, "rmax": 1.5}),
			P.f("offset_y", "Posição Y", -15.0, 15.0, 0.0, {"p_default": 0.6, "rmin": -5.0, "rmax": 5.0}),
			P.f("offset_z", "Posição Z", -60.0, 15.0, 0.0, {"no_random": true}),
			P.f("spin", "Giro", -1.5, 1.5, 0.0, {"p_default": 0.5, "rmin": -0.4, "rmax": 0.4}),
			P.f("tilt", "Inclinação", -90.0, 90.0, 0.0, {"p_default": 0.7}),
		]
	return s


## Parâmetros específicos da camada.
func schema() -> Array:
	return []


func full_schema() -> Array:
	return common_schema() + schema()


func setup(m: Node, values: Dictionary) -> void:
	main = m
	cfg = values
	P.fill_missing(full_schema(), cfg)
	_build()
	apply_config()


func apply_config() -> void:
	visible = cfg.enabled
	if uses_transform:
		scale = Vector3.ONE * cfg.scale
		position = Vector3(0.0, cfg.offset_y, cfg.offset_z)
		rotation.x = deg_to_rad(cfg.tilt)
	_apply()


func update(delta: float) -> void:
	if uses_transform and cfg.spin != 0.0:
		rotate_object_local(Vector3.UP, delta * cfg.spin)
	_update(delta)


func on_beat(_strength: float) -> void:
	pass


func _build() -> void:
	pass


func _apply() -> void:
	pass


func _update(_delta: float) -> void:
	pass


## Quanto um elemento na posição `u` (0 = primeiro a surgir, 1 = último) está visível,
## dado o reveal atual. Transição suave de largura `soft`. Mesmo cálculo dos shaders.
func appear(u: float, soft := 0.15) -> float:
	return clampf((reveal * (1.0 + soft) - u) / soft, 0.0, 1.0)


# --- Áudio já multiplicado pela reatividade da camada --------------------------

func bass() -> float:
	return main.analyzer.bass * cfg.react


func mid() -> float:
	return main.analyzer.mid * cfg.react


func high() -> float:
	return main.analyzer.high * cfg.react


func level() -> float:
	return main.analyzer.level * cfg.react


func band(i: int) -> float:
	return main.analyzer.bands[i] * cfg.react


func kick() -> float:
	return main.kick * cfg.react


# --- Materiais -----------------------------------------------------------------

func make_glow_material(strength := 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GLOW_SHADER
	mat.set_shader_parameter("strength", strength)
	return mat


func make_material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


## Uniforms comuns: t, bass, mid, high, level, kick, react, intensity, color_a/b/c,
## bg_color, bands_tex (shaders ignoram os que não declaram).
func set_common_uniforms(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("t", main.elapsed)
	mat.set_shader_parameter("bass", bass())
	mat.set_shader_parameter("mid", mid())
	mat.set_shader_parameter("high", high())
	mat.set_shader_parameter("level", level())
	mat.set_shader_parameter("kick", kick())
	mat.set_shader_parameter("react", cfg.react)
	mat.set_shader_parameter("intensity", cfg.intensity)
	mat.set_shader_parameter("reveal", reveal)
	mat.set_shader_parameter("color_a", main.col_a)
	mat.set_shader_parameter("color_b", main.col_b)
	mat.set_shader_parameter("color_c", main.col_c)
	mat.set_shader_parameter("bg_color", main.state.env.bg)
	mat.set_shader_parameter("bands_tex", main.bands_tex)
