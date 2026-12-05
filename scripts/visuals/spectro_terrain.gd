extends "res://scripts/visuals/visual.gd"
## Camada "Espectrograma": o espectro vira relevo e "escorre" em direção ao horizonte.

const TERRAIN_SHADER := preload("res://shaders/spectro_terrain.gdshader")
const ROWS := 160
const BANDS := 64

var mat: ShaderMaterial
var plane: PlaneMesh
var terrain: MeshInstance3D
var history: Image
var history_tex: ImageTexture
var write_row := 0
var row_accum := 0.0


func schema() -> Array:
	return [
		P.f("height", "Altura", 0.0, 16.0, 6.0, {"rmin": 2.0, "rmax": 10.0}),
		P.f("width", "Largura", 5.0, 100.0, 40.0, {"rmin": 20.0, "rmax": 70.0}),
		P.f("length", "Comprimento", 10.0, 140.0, 60.0, {"rmin": 30.0, "rmax": 100.0}),
		P.f("rate", "Velocidade (linhas/s)", 5.0, 150.0, 50.0, {"rmin": 20.0, "rmax": 100.0}),
		P.f("lines", "Densidade da malha", 8.0, 256.0, 96.0, {"rmin": 24.0, "rmax": 160.0}),
		P.f("fill", "Preenchimento", 0.0, 1.0, 0.25, {"rmax": 0.6}),
		P.f("relief", "Relevo de ruído", 0.0, 0.5, 0.05, {"rmax": 0.2}),
		P.f("osc_freq", "Frequência do osc", 0.5, 20.0, 5.0, {"rmin": 1.0, "rmax": 12.0}),
		P.e("mirror", "Mapa", ["Graves à esquerda", "Graves no centro"], 1),
	]


func _build() -> void:
	title = "Espectrograma"
	history = Image.create(BANDS, ROWS, false, Image.FORMAT_RF)
	history_tex = ImageTexture.create_from_image(history)
	plane = PlaneMesh.new()
	plane.subdivide_width = 191
	plane.subdivide_depth = 255
	mat = make_material(TERRAIN_SHADER)
	mat.set_shader_parameter("history_tex", history_tex)
	mat.set_shader_parameter("rows", float(ROWS))
	terrain = MeshInstance3D.new()
	terrain.mesh = plane
	terrain.material_override = mat
	add_child(terrain)


func _apply() -> void:
	var size := Vector2(cfg.width, cfg.length)
	if plane.size != size:
		plane.size = size
	terrain.custom_aabb = AABB(Vector3(-size.x / 2, -1, -size.y / 2), Vector3(size.x, 20, size.y))


func _update(delta: float) -> void:
	row_accum += delta * cfg.rate
	var wrote := false
	while row_accum >= 1.0:
		row_accum -= 1.0
		write_row = (write_row + 1) % ROWS
		for i in BANDS:
			history.set_pixel(i, write_row, Color(main.analyzer.bands[i], 0, 0))
		wrote = true
	if wrote:
		history_tex.update(history)

	set_common_uniforms(mat)
	mat.set_shader_parameter("write_row", float(write_row))
	for k in ["height", "fill", "relief", "osc_freq"]:
		mat.set_shader_parameter(k, cfg[k])
	mat.set_shader_parameter("grid", cfg.lines)
	mat.set_shader_parameter("mirror", int(cfg.mirror))
