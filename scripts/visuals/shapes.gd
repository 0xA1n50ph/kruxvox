extends "res://scripts/visuals/visual.gd"
## Camada "Formas": shape() do Hydra em 3D — toros poligonais concêntricos girando em
## sentidos alternados, com um núcleo facetado.

var layers: Array[MeshInstance3D] = []
var layer_data: Array[Dictionary] = []
var holder: Node3D
var core: MeshInstance3D
var core_mat: ShaderMaterial
var _built := ""


func schema() -> Array:
	return [
		P.i("count", "Quantidade", 2, 48, 20, {"rmin": 5, "rmax": 32}),
		P.f("step", "Distância entre anéis", 0.05, 1.5, 0.5, {"rmin": 0.15, "rmax": 0.9}),
		P.f("thickness", "Espessura", 0.01, 0.5, 0.08, {"rmin": 0.02, "rmax": 0.25}),
		P.i("min_sides", "Lados (mín.)", 3, 12, 3, {"rmax": 6}),
		P.i("max_sides", "Lados (máx.)", 3, 12, 8, {"rmin": 3, "rmax": 10}),
		P.i("seed", "Semente das formas", 0, 9999, 1),
		P.e("orient", "Orientação", ["De frente (Z)", "Deitado (Y)"], 0),
		P.f("spin_speed", "Velocidade de giro", 0.0, 4.0, 1.0, {"rmin": 0.2, "rmax": 2.0}),
		P.f("wobble", "Balanço", 0.0, 2.0, 0.6, {"rmax": 1.2}),
		P.f("depth", "Profundidade", -1.0, 1.0, -0.15, {"rmin": -0.5, "rmax": 0.5}),
		P.b("core", "Núcleo", true),
		P.f("core_size", "Tamanho do núcleo", 0.1, 4.0, 1.0, {"rmin": 0.4, "rmax": 2.0}),
	]


func _build() -> void:
	title = "Formas"
	holder = Node3D.new()
	add_child(holder)
	var gem := SphereMesh.new()
	gem.radius = 0.45
	gem.height = 0.9
	gem.radial_segments = 6
	gem.rings = 3
	core_mat = make_glow_material(1.0)
	core = MeshInstance3D.new()
	core.mesh = gem
	core.material_override = core_mat
	add_child(core)


func _apply() -> void:
	core.visible = cfg.core
	holder.rotation_degrees.x = 0.0 if cfg.orient == 0 else 90.0
	var sig := "%d|%.3f|%.3f|%d|%d|%d" % [cfg.count, cfg.step, cfg.thickness, cfg.min_sides, cfg.max_sides, cfg.seed]
	if sig == _built:
		return
	_built = sig
	for m in layers:
		m.queue_free()
	layers.clear()
	layer_data.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = cfg.seed
	var lo: int = mini(cfg.min_sides, cfg.max_sides)
	var hi: int = maxi(cfg.min_sides, cfg.max_sides)
	var count: int = cfg.count
	for i in count:
		var r: float = 0.9 + i * cfg.step
		var torus := TorusMesh.new()
		torus.inner_radius = r
		torus.outer_radius = r + cfg.thickness * (1.0 + 0.5 * (i % 3))
		torus.rings = rng.randi_range(lo, hi)
		torus.ring_segments = 4
		var m := MeshInstance3D.new()
		m.mesh = torus
		m.material_override = make_glow_material(1.0)
		holder.add_child(m)
		layers.append(m)
		layer_data.append({
			"band": int(float(i) / count * 64.0),
			"speed": rng.randf_range(0.2, 0.9) * (1.0 if i % 2 == 0 else -1.0),
			"angle": rng.randf() * TAU,
			"tilt_phase": rng.randf() * TAU,
		})


func _update(delta: float) -> void:
	var count := layers.size()
	for i in count:
		var d: Dictionary = layer_data[i]
		var e := band(d.band)
		d.angle += delta * d.speed * cfg.spin_speed * (1.0 + e * 4.0 + kick() * 2.0)
		var tilt: float = sin(main.elapsed * 0.4 + d.tilt_phase) * (0.15 + mid() * 0.6) * cfg.wobble
		var basis := Basis(Vector3(0, 0, 1), d.angle) * Basis(Vector3(1, 0, 0), PI / 2 + tilt)
		var a := appear(0.1 + 0.9 * float(i) / count)
		layers[i].visible = a > 0.0
		layers[i].transform = Transform3D(basis.scaled(Vector3.ONE * (1.0 + e * 0.25) * maxf(a, 0.001)), Vector3(0, 0, i * cfg.depth))
		var c: Color = main.band_color(float(i) / count)
		(layers[i].material_override as ShaderMaterial).set_shader_parameter("tint", c * (0.35 + e * 3.0) * cfg.intensity)

	core.rotate(Vector3(0.3, 1, 0.2).normalized(), delta * (0.5 + high() * 4.0))
	var core_a := appear(0.0, 0.3)
	core.visible = cfg.core and core_a > 0.0
	core.scale = Vector3.ONE * cfg.core_size * (1.0 + bass() * 1.2 + kick() * 0.6) * maxf(core_a, 0.001)
	core_mat.set_shader_parameter("tint", main.col_c * (0.2 + bass() * 0.8 + kick() * 0.8) * cfg.intensity)
