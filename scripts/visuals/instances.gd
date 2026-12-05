extends "res://scripts/visuals/visual.gd"
## Camada "Instâncias": um primitivo do Godot repetido em um padrão geométrico.
## As posições são geradas na CPU só quando a estrutura muda; o movimento é no shader.
## Usada duas vezes (Instâncias A e B) para multiplicar as combinações.

const INST_SHADER := preload("res://shaders/instances.gdshader")
const PRIMS := ["Cubo", "Esfera", "Prisma", "Toro", "Cilindro", "Cápsula", "Cone", "Placa"]
const PATTERNS := ["Esfera", "Anel", "Espiral", "Grade 3D", "Hélice dupla", "Tornado", "Caos", "Cubo oco", "Flor"]
const BAND_MAPS := ["Por altura", "Por ângulo", "Aleatório", "Por distância", "Por ordem"]

var mat: ShaderMaterial
var inst: MultiMeshInstance3D
var _built := ""


func schema() -> Array:
	return [
		P.e("prim", "Primitivo", PRIMS, 0),
		P.e("pattern", "Padrão", PATTERNS, 0),
		P.i("count", "Quantidade", 4, 4000, 400, {"rmin": 60, "rmax": 2000}),
		P.f("radius", "Raio", 0.5, 40.0, 9.0, {"rmin": 3.0, "rmax": 18.0}),
		P.f("twist", "Voltas / torção", 0.0, 12.0, 3.0, {"rmax": 8.0}),
		P.f("jitter", "Desordem", 0.0, 1.0, 0.0, {"p_default": 0.5, "rmax": 0.5}),
		P.i("seed", "Semente", 0, 9999, 7),
		P.e("band_map", "Banda por", BAND_MAPS, 0),
		P.f("size", "Tamanho", 0.01, 2.0, 0.25, {"rmin": 0.05, "rmax": 0.6}),
		P.f("size_react", "Pulso pelo som", 0.0, 5.0, 1.5, {"rmax": 3.0}),
		P.f("stretch", "Alongar pelo som", 0.0, 8.0, 0.0, {"p_default": 0.5, "rmax": 5.0}),
		P.f("spin_speed", "Giro das peças", 0.0, 6.0, 1.0, {"rmax": 3.0}),
		P.f("flicker", "Piscar", 0.0, 1.0, 0.0, {"p_default": 0.7}),
		P.f("color_cycle", "Ciclo de cor", -4.0, 4.0, 0.0, {"p_default": 0.5, "rmin": -2.0, "rmax": 2.0}),
	]


func _build() -> void:
	title = "Instâncias"
	mat = make_material(INST_SHADER)
	inst = MultiMeshInstance3D.new()
	inst.material_override = mat
	add_child(inst)


func _make_mesh(kind: int) -> Mesh:
	match kind:
		1:
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 12
			s.rings = 6
			return s
		2:
			return PrismMesh.new()
		3:
			var t := TorusMesh.new()
			t.inner_radius = 0.3
			t.outer_radius = 0.5
			t.rings = 16
			t.ring_segments = 8
			return t
		4:
			var c := CylinderMesh.new()
			c.top_radius = 0.3
			c.bottom_radius = 0.3
			c.radial_segments = 10
			return c
		5:
			var cap := CapsuleMesh.new()
			cap.radius = 0.25
			cap.height = 1.0
			cap.radial_segments = 10
			cap.rings = 4
			return cap
		6:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.45
			cone.radial_segments = 10
			return cone
		7:
			var plate := BoxMesh.new()
			plate.size = Vector3(1.0, 0.06, 1.0)
			return plate
	return BoxMesh.new()


func _apply() -> void:
	var sig := "%d|%d|%d|%.3f|%.3f|%.3f|%d|%d" % [cfg.prim, cfg.pattern, cfg.count, cfg.radius, cfg.twist, cfg.jitter, cfg.seed, cfg.band_map]
	if sig == _built:
		return
	_built = sig
	var rng := RandomNumberGenerator.new()
	rng.seed = cfg.seed
	var n: int = cfg.count
	var radius: float = cfg.radius
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _make_mesh(cfg.prim)
	mm.instance_count = n
	for i in n:
		var u := float(i) / maxf(n - 1, 1)
		var pos := _pattern_pos(cfg.pattern, i, n, u, radius, rng)
		pos += Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * cfg.jitter * radius * 0.25
		var basis := Basis(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf() * TAU)
		mm.set_instance_transform(i, Transform3D(basis, pos))
		var band_coord := _band_coord(cfg.band_map, pos, u, radius, rng)
		# w = ordem de surgimento (resposta ao som): cresce ao longo do padrão.
		mm.set_instance_custom_data(i, Color(band_coord, rng.randf(), band_coord, u))
	inst.multimesh = mm
	var ext := radius * 2.5 + 4.0
	inst.custom_aabb = AABB(Vector3(-ext, -ext, -ext), Vector3(ext * 2, ext * 2, ext * 2))


func _pattern_pos(pattern: int, i: int, n: int, u: float, r: float, rng: RandomNumberGenerator) -> Vector3:
	var twist: float = cfg.twist
	match pattern:
		0:  # esfera (Fibonacci)
			var y := 1.0 - 2.0 * u
			var rr := sqrt(maxf(0.0, 1.0 - y * y))
			var phi := i * 2.39996
			return Vector3(cos(phi) * rr, y, sin(phi) * rr) * r
		1:  # anel (com camadas de altura pela torção)
			var a := u * TAU * maxf(1.0, round(twist))
			return Vector3(cos(a) * r, sin(u * TAU * twist * 2.0) * r * 0.08, sin(a) * r)
		2:  # espiral plana (galáxia)
			var a2 := u * TAU * twist
			var rr2 := r * sqrt(u)
			return Vector3(cos(a2) * rr2, (rng.randf() - 0.5) * r * 0.05, sin(a2) * rr2)
		3:  # grade 3D
			var side := maxi(1, int(ceil(pow(n, 1.0 / 3.0))))
			var x := i % side
			var y2 := (i / side) % side
			var z := i / (side * side)
			return (Vector3(x, y2, z) / maxf(side - 1, 1) - Vector3.ONE * 0.5) * r * 2.0
		4:  # hélice dupla
			var strand := float(i % 2)
			var a3 := u * TAU * twist + strand * PI
			return Vector3(cos(a3) * r * 0.35, (u - 0.5) * r * 2.0, sin(a3) * r * 0.35)
		5:  # tornado
			var a4 := u * TAU * twist * 3.0
			var rr4 := r * (0.1 + u * 0.9)
			return Vector3(cos(a4) * rr4, (u - 0.5) * r * 1.6, sin(a4) * rr4)
		6:  # caos (bolha gaussiana)
			return Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * r * 0.5
		7:  # cubo oco (pontos nas faces)
			var p := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			var axis := rng.randi_range(0, 2)
			p[axis] = 1.0 if rng.randf() < 0.5 else -1.0
			return p * r
		8:  # flor (rosácea)
			var a5 := u * TAU * 3.0
			var petals := maxf(2.0, round(twist))
			var rr5 := r * absf(cos(petals * a5 * 0.5))
			return Vector3(cos(a5) * rr5, sin(a5 * 2.0) * r * 0.1, sin(a5) * rr5)
	return Vector3.ZERO


func _band_coord(mode: int, pos: Vector3, u: float, r: float, rng: RandomNumberGenerator) -> float:
	match mode:
		0:
			return clampf(pos.y / (r * 2.0) + 0.5, 0.0, 1.0)
		1:
			return (atan2(pos.z, pos.x) + PI) / TAU
		2:
			return rng.randf()
		3:
			return clampf(pos.length() / (r * 1.2), 0.0, 1.0)
	return u


func _update(_delta: float) -> void:
	set_common_uniforms(mat)
	mat.set_shader_parameter("base_size", cfg.size)
	for k in ["size_react", "spin_speed", "stretch", "flicker", "color_cycle"]:
		mat.set_shader_parameter(k, cfg[k])
