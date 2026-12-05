extends RefCounted
## Gera combinações a partir dos esquemas. Tudo usa o RandomNumberGenerator recebido,
## então a mesma seed (com as mesmas travas) reproduz a mesma cena.

const P := preload("res://scripts/params.gd")
const S := preload("res://scripts/scene_schema.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")

const SECTIONS := ["layers", "palette", "camera", "post", "env"]


## Paleta por harmonia de cores (análoga, complementar, tríade, complementar dividida, mono).
static func random_palette(rng: RandomNumberGenerator) -> Dictionary:
	var h := rng.randf()
	var hues: Array
	match rng.randi_range(0, 4):
		0:
			var step := rng.randf_range(0.05, 0.12)
			hues = [h, h + step, h + step * 2.0]
		1:
			hues = [h, h + 0.5, h + rng.randf_range(-0.06, 0.06)]
		2:
			hues = [h, h + 1.0 / 3.0, h + 2.0 / 3.0]
		3:
			hues = [h, h + 0.42, h + 0.58]
		_:
			hues = [h, h + 0.02, h - 0.02]
	var sat := rng.randf_range(0.55, 1.0)
	var cols := []
	for i in 3:
		var s := sat if i < 2 else rng.randf_range(0.0, sat)
		var v := rng.randf_range(0.8, 1.0)
		cols.append(Color.from_hsv(fposmod(hues[i], 1.0), s, v))
	return {"a": cols[0], "b": cols[1], "c": cols[2]}


static func randomize_state(main: Node, rng: RandomNumberGenerator, locks: Dictionary) -> void:
	if not locks.get("layers", false):
		_random_layers(main, rng)
	if not locks.get("palette", false):
		main.state.palette.merge(random_palette(rng), true)
	# Cada seção volta ao padrão antes do sorteio, para que a mesma seed sempre gere a
	# mesma cena, independentemente do estado anterior.
	if not locks.get("camera", false):
		P.reset(CameraRig.schema(), main.state.camera)
		P.randomize_into(CameraRig.schema(), main.state.camera, rng)
		if rng.randf() < 0.15:
			main.state.camera.mode = CameraRig.DRIFT
	if not locks.get("post", false):
		P.reset(S.post_schema(), main.state.post)
		P.randomize_into(S.post_schema(), main.state.post, rng)
		_fix_post(main.state.post)
	if not locks.get("env", false):
		P.reset(S.env_schema(), main.state.env)
		P.randomize_into(S.env_schema(), main.state.env, rng)
	fix_compat(main, rng, not locks.get("camera", false))


static func randomize_section(main: Node, rng: RandomNumberGenerator, section: String) -> void:
	var locks := {}
	for s in SECTIONS:
		locks[s] = s != section
	randomize_state(main, rng, locks)


static func randomize_layer(main: Node, rng: RandomNumberGenerator, id: String) -> void:
	var v = main.visuals[id]
	var enabled: bool = v.cfg.enabled
	P.reset(v.full_schema(), v.cfg)
	P.randomize_into(v.full_schema(), v.cfg, rng)
	v.cfg.enabled = enabled
	fix_compat(main, rng, false)


static func mutate_state(main: Node, rng: RandomNumberGenerator, locks: Dictionary, amount: float) -> void:
	if not locks.get("layers", false):
		for id in main.layer_order:
			var v = main.visuals[id]
			if v.cfg.enabled:
				P.mutate_into(v.full_schema(), v.cfg, rng, amount)
	if not locks.get("palette", false):
		P.mutate_into(S.palette_schema(), main.state.palette, rng, amount * 0.5)
	if not locks.get("camera", false):
		var mode: int = main.state.camera.mode
		P.mutate_into(CameraRig.schema(), main.state.camera, rng, amount)
		main.state.camera.mode = mode
	if not locks.get("post", false):
		P.mutate_into(S.post_schema(), main.state.post, rng, amount)
		_fix_post(main.state.post)
	if not locks.get("env", false):
		P.mutate_into(S.env_schema(), main.state.env, rng, amount)


static func _random_layers(main: Node, rng: RandomNumberGenerator) -> void:
	var ids: Array = main.layer_order.duplicate()
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	var r := rng.randf()
	var count := 1 if r < 0.3 else (2 if r < 0.72 else (3 if r < 0.95 else 4))
	for idx in ids.size():
		var v = main.visuals[ids[idx]]
		var on := idx < count
		P.reset(v.full_schema(), v.cfg)
		if on:
			P.randomize_into(v.full_schema(), v.cfg, rng)
			# Resposta ao som: camadas entram em sequência conforme a complexidade cresce.
			v.cfg.appear_at = 0.0 if idx == 0 else clampf(idx * 0.6 / count + rng.randf_range(-0.05, 0.05), 0.0, 0.9)
		v.cfg.enabled = on
		v.cfg.offset_z = 0.0


static func _fix_post(post: Dictionary) -> void:
	# Soma com muito feedback satura em branco.
	if post.blend_mode == 1:
		post.feedback = minf(post.feedback, 0.6)


## Ajusta câmera e camadas para que funcionem juntas (ex.: túnel pede câmera "Voo").
static func fix_compat(main: Node, rng: RandomNumberGenerator, may_change_camera: bool) -> void:
	var cam: Dictionary = main.state.camera
	var tunnel: Dictionary = main.visuals["tunnel"].cfg
	var ray: Dictionary = main.visuals["raymarch"].cfg
	if may_change_camera:
		if tunnel.enabled and rng.randf() < 0.8:
			cam.mode = CameraRig.FLY
		elif ray.enabled and rng.randf() < 0.5:
			cam.mode = CameraRig.FLY
		elif cam.mode == CameraRig.FLY and not tunnel.enabled and not ray.enabled:
			cam.mode = CameraRig.ORBIT
	var fly: bool = cam.mode == CameraRig.FLY
	for id in main.layer_order:
		var v = main.visuals[id]
		if v.uses_transform:
			# No voo a câmera fica na origem olhando para -Z: põe as camadas à frente.
			if not fly:
				v.cfg.offset_z = 0.0
			elif v.cfg.offset_z > -10.0:
				v.cfg.offset_z = rng.randf_range(-35.0, -14.0)
	ray.corridor = fly or rng.randf() < 0.3
	ray.clear_radius = 0.0 if fly else cam.distance + 3.0 + rng.randf() * 8.0
