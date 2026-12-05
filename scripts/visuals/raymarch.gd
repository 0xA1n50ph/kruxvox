extends "res://scripts/visuals/visual.gd"
## Camada "Raymarch": campo infinito de SDFs (raymarching em um quad de tela cheia).
## Escreve profundidade, então pode ser combinada com outras camadas. Com a câmera em
## "Voo" use o corredor; com câmeras orbitais use a zona livre (raio) ao redor da origem.

const RAYMARCH_SHADER := preload("res://shaders/raymarch.gdshader")

var mat: ShaderMaterial
var travel := 0.0
var morph := 0.0


func _init() -> void:
	uses_transform = false


func schema() -> Array:
	return [
		P.e("shape_mode", "Forma", ["Auto (médios)", "Toro", "Caixa", "Esfera", "Octaedro", "Cruz"], 0),
		P.f("cell", "Tamanho da célula", 2.5, 14.0, 5.0, {"rmin": 3.5, "rmax": 9.0}),
		P.f("density", "Densidade", 0.0, 1.0, 0.55, {"rmin": 0.25, "rmax": 0.9}),
		P.f("size", "Tamanho das formas", 0.2, 2.0, 1.0, {"rmin": 0.5, "rmax": 1.4}),
		P.f("twist", "Rotação", 0.0, 4.0, 1.0, {"rmax": 2.5}),
		P.f("displace", "Ondulação", 0.0, 0.3, 0.04, {"rmax": 0.12}),
		P.f("glow", "Brilho de borda", 0.0, 0.05, 0.012, {"rmax": 0.025}),
		P.f("fog", "Névoa", 0.0, 0.2, 0.05, {"rmin": 0.02, "rmax": 0.1}),
		P.f("speed", "Velocidade do voo", 0.0, 4.0, 1.0, {"rmax": 2.0}),
		P.b("corridor", "Corredor central livre", true, {"no_random": true}),
		P.f("clear_radius", "Zona livre (raio)", 0.0, 50.0, 0.0, {"no_random": true}),
	]


func _build() -> void:
	title = "Raymarch"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mat = make_material(RAYMARCH_SHADER)
	var screen := MeshInstance3D.new()
	screen.mesh = quad
	screen.material_override = mat
	# O quad é posicionado no shader; nunca deve ser descartado pelo frustum culling.
	screen.extra_cull_margin = 16384.0
	add_child(screen)


func _update(delta: float) -> void:
	var cell: float = cfg.cell
	travel += delta * (3.0 + level() * 14.0 + kick() * 8.0) * cfg.speed
	# Volta a cada período da repetição para manter a precisão numérica.
	travel = fmod(travel, cell * 1024.0)
	morph = lerpf(morph, clampf(mid() * 2.5, 0.0, 1.0), 1.0 - exp(-delta * 3.0))
	set_common_uniforms(mat)
	mat.set_shader_parameter("travel", travel)
	mat.set_shader_parameter("morph", morph)
	mat.set_shader_parameter("cell", cell)
	mat.set_shader_parameter("shape_mode", int(cfg.shape_mode))
	for k in ["size", "twist", "displace", "fog", "corridor", "clear_radius"]:
		mat.set_shader_parameter(k, cfg[k])
	# Resposta ao som: mais células ocupadas conforme a complexidade.
	mat.set_shader_parameter("density", cfg.density * reveal)
	mat.set_shader_parameter("glow_amount", cfg.glow)
