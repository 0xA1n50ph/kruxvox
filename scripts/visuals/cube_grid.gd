extends "res://scripts/visuals/visual.gd"
## Camada "Grade": campo de cubos; a altura é calculada no shader a partir do espectro.

const GRID_SHADER := preload("res://shaders/cube_grid.gdshader")

var mat: ShaderMaterial
var inst: MultiMeshInstance3D
var box: BoxMesh
var _built := ""


func schema() -> Array:
	return [
		P.i("cells", "Cubos por lado", 8, 80, 48, {"rmin": 16, "rmax": 64}),
		P.f("spacing", "Espaçamento", 0.2, 1.5, 0.6, {"rmin": 0.3, "rmax": 1.0}),
		P.f("gap", "Tamanho do cubo", 0.1, 1.0, 0.82, {"rmin": 0.3, "rmax": 1.0}),
		P.e("map_mode", "Mapa do espectro", ["Graves no centro", "Agudos no centro", "Esquerda→direita", "Ângulo"], 0),
		P.f("height", "Altura", 0.0, 14.0, 5.0, {"rmin": 2.0, "rmax": 9.0}),
		P.f("wave_freq", "Frequência da onda", 0.0, 40.0, 14.0),
		P.f("wave_speed", "Velocidade da onda", -8.0, 8.0, 3.0),
		P.f("noise_amp", "Ruído", 0.0, 4.0, 1.0, {"rmax": 2.5}),
		P.f("noise_scale", "Escala do ruído", 0.02, 1.0, 0.25, {"rmin": 0.05, "rmax": 0.6}),
		P.f("osc_freq", "Frequência do osc", 0.5, 24.0, 6.0, {"rmin": 1.0, "rmax": 14.0}),
	]


func _build() -> void:
	title = "Grade"
	box = BoxMesh.new()
	mat = make_material(GRID_SHADER)
	inst = MultiMeshInstance3D.new()
	inst.material_override = mat
	add_child(inst)


func _apply() -> void:
	var spacing: float = cfg.spacing
	box.size = Vector3(spacing * cfg.gap, 1.0, spacing * cfg.gap)
	var sig := "%d|%.3f" % [cfg.cells, spacing]
	if sig == _built:
		return
	_built = sig
	var cells: int = cfg.cells
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = box
	mm.instance_count = cells * cells
	var half := (cells - 1) * spacing * 0.5
	for z in cells:
		for x in cells:
			var i := z * cells + x
			var pos := Vector3(x * spacing - half, 0.0, z * spacing - half)
			mm.set_instance_transform(i, Transform3D(Basis(), pos))
			# z = ordem de surgimento no modo "Resposta ao som" (centro primeiro).
			mm.set_instance_custom_data(i, Color(pos.x, pos.z, Vector2(pos.x, pos.z).length() / maxf(half * 1.415, 0.001), 0))
	inst.multimesh = mm
	inst.custom_aabb = AABB(Vector3(-half - 1, -1, -half - 1), Vector3(half * 2 + 2, 16, half * 2 + 2))
	mat.set_shader_parameter("grid_radius", maxf(half * 1.1, 0.5))


func _update(_delta: float) -> void:
	set_common_uniforms(mat)
	for k in ["height", "wave_freq", "wave_speed", "noise_amp", "noise_scale", "osc_freq"]:
		mat.set_shader_parameter(k, cfg[k])
	mat.set_shader_parameter("map_mode", int(cfg.map_mode))
