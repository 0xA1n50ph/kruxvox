extends "res://scripts/visuals/visual.gd"
## Camada "Orbe": esfera deformada por ruído, anéis, anel de barras do espectro,
## nuvem de fragmentos, poeira e explosões de partículas nas batidas.

const BLOB_SHADER := preload("res://shaders/blob.gdshader")
const PARTICLE_SHADER := preload("res://shaders/particle.gdshader")
const BAND_COUNT := 64
const BAR_COUNT := BAND_COUNT * 2
const SHARD_COUNT := 400
const BURST_EMITTERS := 3

var blob: MeshInstance3D
var blob_mat: ShaderMaterial
var bars: MultiMeshInstance3D
var bar_box: BoxMesh
var shards: MultiMeshInstance3D
var shard_data: Array[Dictionary] = []
var rings_root: Node3D
var rings: Array[MeshInstance3D] = []
var ring_axes: Array[Vector3] = []
var bursts: Array[GPUParticles3D] = []
var burst_index := 0
var dust: GPUParticles3D
var dust_mat: ParticleProcessMaterial
var core_light: OmniLight3D
var noise_time := 0.0


func schema() -> Array:
	return [
		P.b("blob", "Esfera", true, {"p_true": 0.75}),
		P.f("blob_size", "Tamanho da esfera", 0.3, 3.0, 1.0, {"rmin": 0.5, "rmax": 1.8}),
		P.f("noise_amp", "Deformação", 0.0, 3.0, 1.0, {"rmin": 0.3, "rmax": 2.0}),
		P.f("noise_freq", "Detalhe do ruído", 0.2, 4.0, 1.0, {"rmin": 0.5, "rmax": 2.5}),
		P.b("rings", "Anéis", true),
		P.b("bars", "Barras do espectro", true),
		P.f("bar_height", "Altura das barras", 0.0, 12.0, 5.0, {"rmin": 2.0, "rmax": 9.0}),
		P.f("bar_radius", "Raio das barras", 1.5, 14.0, 5.5, {"rmin": 3.0, "rmax": 10.0}),
		P.f("bar_width", "Largura das barras", 0.02, 0.6, 0.14, {"rmin": 0.05, "rmax": 0.35}),
		P.b("shards", "Fragmentos", true),
		P.f("shard_radius", "Raio dos fragmentos", 3.0, 30.0, 11.0, {"rmin": 6.0, "rmax": 18.0}),
		P.b("bursts", "Explosões na batida", true, {"p_true": 0.7}),
		P.b("dust", "Poeira", true),
	]


func _build() -> void:
	id = "orb"
	title = "Orbe"
	core_light = OmniLight3D.new()
	core_light.omni_range = 14.0
	add_child(core_light)
	_build_blob()
	_build_rings()
	_build_bars()
	_build_shards()
	_build_particles()


func _apply() -> void:
	blob.visible = cfg.blob
	core_light.visible = cfg.blob
	rings_root.visible = cfg.rings
	bars.visible = cfg.bars
	shards.visible = cfg.shards
	dust.visible = cfg.dust
	for p in bursts:
		p.visible = cfg.bursts
	bar_box.size = Vector3(cfg.bar_width, 1.0, cfg.bar_width)


# --- Construção ----------------------------------------------------------------

func _build_blob() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.6
	sphere.height = 3.2
	sphere.radial_segments = 192
	sphere.rings = 96
	blob_mat = make_material(BLOB_SHADER)
	blob = MeshInstance3D.new()
	blob.mesh = sphere
	blob.material_override = blob_mat
	blob.custom_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
	add_child(blob)


func _build_rings() -> void:
	rings_root = Node3D.new()
	add_child(rings_root)
	for i in 3:
		var torus := TorusMesh.new()
		var r := 2.5 + i * 0.45
		torus.inner_radius = r
		torus.outer_radius = r + 0.05
		torus.rings = 128
		torus.ring_segments = 8
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.material_override = make_glow_material(1.0)
		ring.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		rings_root.add_child(ring)
		rings.append(ring)
		ring_axes.append(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized())


func _build_bars() -> void:
	bar_box = BoxMesh.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bar_box
	mm.instance_count = BAR_COUNT
	bars = MultiMeshInstance3D.new()
	bars.multimesh = mm
	bars.material_override = make_glow_material(1.0)
	bars.custom_aabb = AABB(Vector3(-16, -14, -16), Vector3(32, 28, 32))
	add_child(bars)


func _build_shards() -> void:
	var prism := PrismMesh.new()
	prism.size = Vector3(0.25, 0.5, 0.08)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = prism
	mm.instance_count = SHARD_COUNT
	shards = MultiMeshInstance3D.new()
	shards.multimesh = mm
	shards.material_override = make_glow_material(1.0)
	shards.custom_aabb = AABB(Vector3(-45, -45, -45), Vector3(90, 90, 90))
	add_child(shards)
	for i in SHARD_COUNT:
		var dir := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		shard_data.append({
			"dir": dir,
			"radius": randf_range(0.73, 1.27),
			# Banda ligada à altura: agudos no topo, graves embaixo.
			"band": clampi(int((dir.y * 0.5 + 0.5) * BAND_COUNT), 0, BAND_COUNT - 1),
			"axis": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(),
			"spin": randf_range(0.5, 3.0),
			"phase": randf() * TAU,
		})


func _make_particle_mesh(size: float) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = make_material(PARTICLE_SHADER)
	return quad


func _build_particles() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	var fade_tex := GradientTexture1D.new()
	fade_tex.gradient = fade

	for i in BURST_EMITTERS:
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 1.6
		pm.direction = Vector3.UP
		pm.spread = 180.0
		pm.initial_velocity_min = 6.0
		pm.initial_velocity_max = 18.0
		pm.gravity = Vector3.ZERO
		pm.damping_min = 5.0
		pm.damping_max = 10.0
		pm.scale_min = 0.5
		pm.scale_max = 1.6
		pm.color_ramp = fade_tex
		var p := GPUParticles3D.new()
		p.amount = 400
		p.lifetime = 1.6
		p.one_shot = true
		p.explosiveness = 1.0
		p.emitting = false
		p.process_material = pm
		p.draw_pass_1 = _make_particle_mesh(0.1)
		p.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
		add_child(p)
		bursts.append(p)

	dust_mat = ParticleProcessMaterial.new()
	dust_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dust_mat.emission_box_extents = Vector3(35, 18, 35)
	dust_mat.direction = Vector3.UP
	dust_mat.spread = 180.0
	dust_mat.initial_velocity_min = 0.1
	dust_mat.initial_velocity_max = 0.6
	dust_mat.gravity = Vector3.ZERO
	dust_mat.scale_min = 0.3
	dust_mat.scale_max = 1.0
	var dust_fade := Gradient.new()
	dust_fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	dust_fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var dust_tex := GradientTexture1D.new()
	dust_tex.gradient = dust_fade
	dust_mat.color_ramp = dust_tex
	dust = GPUParticles3D.new()
	dust.amount = 2000
	dust.lifetime = 10.0
	dust.preprocess = 10.0
	dust.process_material = dust_mat
	dust.draw_pass_1 = _make_particle_mesh(0.08)
	dust.visibility_aabb = AABB(Vector3(-40, -25, -40), Vector3(80, 50, 80))
	add_child(dust)


# --- Atualização ---------------------------------------------------------------

func _update(delta: float) -> void:
	noise_time += delta * (0.3 + mid() * 1.5 + high())
	var inten: float = cfg.intensity
	# Ordem de surgimento: esfera -> anéis -> barras (graves primeiro) -> fragmentos.
	var blob_a := appear(0.0, 0.3)
	blob.visible = cfg.blob and blob_a > 0.0
	core_light.visible = blob.visible
	dust.amount_ratio = clampf(reveal * 1.5 - 0.5, 0.0, 1.0)
	if blob.visible:
		set_common_uniforms(blob_mat)
		blob_mat.set_shader_parameter("t", noise_time)
		blob_mat.set_shader_parameter("amp", cfg.noise_amp)
		blob_mat.set_shader_parameter("freq", cfg.noise_freq)
		blob.rotate_y(delta * (0.1 + mid() * 0.5))
		blob.rotate_x(delta * 0.04)
		blob.scale = Vector3.ONE * cfg.blob_size * (1.0 + bass() * 0.2 + kick() * 0.12) * maxf(blob_a, 0.001)
		core_light.light_color = main.col_a
		core_light.light_energy = (0.5 + bass() * 6.0 + kick() * 4.0) * inten * blob_a
	if cfg.rings:
		_update_rings(delta, inten)
	if cfg.bars:
		_update_bars(inten)
	if cfg.shards:
		_update_shards(delta, inten)
	if cfg.dust:
		dust.speed_scale = 0.4 + level() * 4.0
		dust_mat.color = main.col_c.lerp(main.col_a, 0.5) * (0.3 + high() * 1.5) * inten


func _update_rings(delta: float, inten: float) -> void:
	var energies := [bass(), mid(), high()]
	var colors := [main.col_a, main.col_b, main.col_c]
	for i in rings.size():
		var e: float = energies[i]
		rings[i].rotate(ring_axes[i], delta * (0.3 + e * 2.5 + kick()))
		var c: Color = colors[i]
		(rings[i].material_override as ShaderMaterial).set_shader_parameter("tint", c * (0.3 + e * 3.0 + kick() * 1.5) * inten)
		var a := appear(0.15 + i * 0.1)
		rings[i].visible = a > 0.0
		rings[i].scale = Vector3.ONE * cfg.blob_size * (1.0 + e * 0.25) * maxf(a, 0.001)


func _update_bars(inten: float) -> void:
	var mm := bars.multimesh
	var radius: float = cfg.bar_radius
	var height: float = cfg.bar_height
	for i in BAR_COUNT:
		# Espelhado: graves em 0°, agudos se encontram em 180°.
		var b := i if i < BAND_COUNT else BAR_COUNT - 1 - i
		var e := band(b)
		var ang := TAU * float(i) / BAR_COUNT
		var a := maxf(appear(0.2 + 0.6 * float(b) / BAND_COUNT), 0.0001)
		var basis := Basis(Vector3.UP, -ang) * Basis.from_scale(Vector3(a, (0.08 + e * height) * a, a))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(cos(ang), 0.0, sin(ang)) * radius))
		mm.set_instance_color(i, main.band_color(float(b) / BAND_COUNT) * (0.25 + e * 2.0) * inten)


func _update_shards(delta: float, inten: float) -> void:
	var mm := shards.multimesh
	var radius: float = cfg.shard_radius
	shards.rotate_y(delta * (0.04 + level() * 0.3))
	for i in SHARD_COUNT:
		var d: Dictionary = shard_data[i]
		var b: int = d.band
		var e := band(b)
		var rot := Basis(d.axis, d.phase + main.elapsed * d.spin)
		var pos: Vector3 = d.dir * (d.radius * radius + e * 1.5 + kick() * 0.8)
		var a := maxf(appear(0.4 + 0.6 * float(i) / SHARD_COUNT), 0.0001)
		mm.set_instance_transform(i, Transform3D(rot * Basis.from_scale(Vector3.ONE * (0.4 + e * 1.8) * a), pos))
		mm.set_instance_color(i, main.band_color(float(b) / BAND_COUNT) * (0.15 + e * 2.5) * inten)


func on_beat(_strength: float) -> void:
	if not cfg.bursts or reveal < 0.5:
		return
	var p := bursts[burst_index]
	burst_index = (burst_index + 1) % bursts.size()
	var colors := [main.col_a, main.col_b, main.col_c]
	(p.process_material as ParticleProcessMaterial).color = colors[randi() % 3] * cfg.intensity
	p.restart()
	(p.process_material as ParticleProcessMaterial).emission_sphere_radius = 1.6 * cfg.blob_size
