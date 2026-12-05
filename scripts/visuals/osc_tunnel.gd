extends "res://scripts/visuals/visual.gd"
## Camada "Túnel Osc": cilindro ao longo do eixo Z (de +10 a -190) com paredes
## osc()+noise() e molduras poligonais que vêm na direção da câmera.
## Fica melhor com a câmera no modo "Voo" (dentro do túnel).

const TUNNEL_SHADER := preload("res://shaders/osc_tunnel.gdshader")
const FRAME_COUNT := 36
const FRAME_SPACING := 4.0

var tunnel: MeshInstance3D
var tunnel_mat: ShaderMaterial
var frames: MultiMeshInstance3D
var frame_torus: TorusMesh
var frame_z := PackedFloat32Array()
var travel := 0.0
var roll := 0.0


func schema() -> Array:
	return [
		P.f("radius", "Raio", 1.5, 14.0, 4.0, {"rmin": 2.5, "rmax": 8.0}),
		P.i("sides", "Repetições", 1, 16, 6, {"rmin": 2, "rmax": 10}),
		P.f("freq", "Frequência do osc", 0.5, 24.0, 4.0, {"rmin": 1.5, "rmax": 12.0}),
		P.f("warp", "Modulação (noise)", 0.0, 4.0, 1.0, {"rmax": 2.5}),
		P.f("twist", "Torção das listras", -2.0, 2.0, 0.35),
		P.f("stripes", "Listras claras", 0.0, 2.0, 1.0),
		P.f("speed", "Velocidade", 0.0, 4.0, 1.0, {"rmin": 0.3, "rmax": 2.0}),
		P.f("roll", "Rotação", -2.0, 2.0, 0.0, {"p_default": 0.5, "rmin": -0.6, "rmax": 0.6}),
		P.b("frames", "Molduras", true, {"p_true": 0.75}),
		P.i("frame_sides", "Lados das molduras", 3, 12, 6, {"rmax": 8}),
		P.f("frame_size", "Tamanho das molduras", 0.2, 1.2, 0.85, {"rmin": 0.5, "rmax": 1.0}),
	]


func _init() -> void:
	uses_transform = false


func _build() -> void:
	title = "Túnel Osc"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 4.0
	cyl.bottom_radius = 4.0
	cyl.height = 200.0
	cyl.radial_segments = 96
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	tunnel_mat = make_material(TUNNEL_SHADER)
	tunnel = MeshInstance3D.new()
	tunnel.mesh = cyl
	tunnel.material_override = tunnel_mat
	tunnel.rotation_degrees.x = 90.0
	tunnel.position.z = -90.0
	add_child(tunnel)

	frame_torus = TorusMesh.new()
	frame_torus.inner_radius = 3.3
	frame_torus.outer_radius = 3.45
	frame_torus.rings = 6
	frame_torus.ring_segments = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = frame_torus
	mm.instance_count = FRAME_COUNT
	frames = MultiMeshInstance3D.new()
	frames.multimesh = mm
	frames.material_override = make_glow_material(1.0)
	frames.custom_aabb = AABB(Vector3(-20, -20, -FRAME_COUNT * FRAME_SPACING - 4), Vector3(40, 40, FRAME_COUNT * FRAME_SPACING + 8))
	add_child(frames)
	for i in FRAME_COUNT:
		frame_z.append(-i * FRAME_SPACING)


func _apply() -> void:
	var r: float = cfg.radius
	tunnel.scale = Vector3(r / 4.0, 1.0, r / 4.0)
	frames.visible = cfg.frames
	if frame_torus.rings != cfg.frame_sides:
		frame_torus.rings = cfg.frame_sides


func _update(delta: float) -> void:
	var speed: float = (6.0 + level() * 30.0 + kick() * 15.0) * cfg.speed
	travel += delta * speed
	set_common_uniforms(tunnel_mat)
	tunnel_mat.set_shader_parameter("travel", travel)
	tunnel_mat.set_shader_parameter("freq", cfg.freq + mid() * 10.0)
	tunnel_mat.set_shader_parameter("sides", float(cfg.sides))
	tunnel_mat.set_shader_parameter("warp", cfg.warp)
	tunnel_mat.set_shader_parameter("twist", cfg.twist)
	tunnel_mat.set_shader_parameter("stripes", cfg.stripes)
	roll += delta * cfg.roll
	rotation.z = roll

	if not cfg.frames:
		return
	var mm := frames.multimesh
	var depth := FRAME_COUNT * FRAME_SPACING
	var size: float = cfg.radius * cfg.frame_size / 3.3
	for i in FRAME_COUNT:
		var z := frame_z[i] + delta * speed
		if z > 2.0:
			z -= depth
		frame_z[i] = z
		var b := (i * 7) % 64
		var e := band(b)
		var spin: float = main.elapsed * (0.3 + float(i % 5) * 0.15) * (1 if i % 2 == 0 else -1)
		var a := maxf(appear(clampf(-z / depth, 0.0, 1.0)), 0.0001)
		var basis := Basis(Vector3(0, 0, 1), spin) * Basis(Vector3(1, 0, 0), PI / 2) * Basis.from_scale(Vector3.ONE * size * (0.88 + e * 0.4) * a)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(0, 0, z)))
		mm.set_instance_color(i, main.band_color(float(b) / 64.0) * (0.2 + e * 3.0) * cfg.intensity)
