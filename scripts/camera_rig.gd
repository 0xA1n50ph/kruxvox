extends RefCounted
## Controla a câmera da cena a partir de main.state.camera.

const P := preload("res://scripts/params.gd")
const MODES := ["Órbita", "Frontal", "Voo", "Aérea", "Deriva"]
enum { ORBIT, FRONT, FLY, AERIAL, DRIFT }

var main: Node
var angle := 0.0
var roll := 0.0
var drift_t := 0.0


static func schema() -> Array:
	return [
		P.e("mode", "Modo", MODES, ORBIT),
		P.f("distance", "Distância", 1.0, 45.0, 13.0, {"rmin": 7.0, "rmax": 24.0}),
		P.f("height", "Altura", -15.0, 25.0, 3.5, {"rmin": -2.0, "rmax": 10.0}),
		P.f("target_y", "Altura do alvo", -10.0, 10.0, 0.0, {"p_default": 0.6, "rmin": -3.0, "rmax": 3.0}),
		P.f("speed", "Velocidade", 0.0, 3.0, 1.0, {"rmin": 0.2, "rmax": 1.6}),
		P.f("sway", "Balanço", 0.0, 8.0, 2.0, {"rmax": 4.0}),
		P.f("fov", "Campo de visão", 25.0, 130.0, 60.0, {"rmin": 45.0, "rmax": 95.0}),
		P.f("roll", "Rolagem", -2.0, 2.0, 0.0, {"p_default": 0.5, "rmin": -0.8, "rmax": 0.8}),
		P.f("shake", "Tremor na batida", 0.0, 1.5, 0.15, {"rmax": 0.5}),
		P.f("fov_kick", "Zoom na batida", -20.0, 40.0, 10.0, {"rmin": 0.0, "rmax": 18.0}),
		P.f("bass_push", "Aproximar nos graves", -4.0, 8.0, 2.0, {"rmin": 0.0, "rmax": 4.0}),
	]


func _init(m: Node) -> void:
	main = m


func update(delta: float) -> void:
	var c: Dictionary = main.state.camera
	var cam: Camera3D = main.camera
	var a = main.analyzer
	var t: float = main.elapsed
	var k: float = main.kick
	var dist: float = maxf(c.distance - a.bass * c.bass_push, 0.6)
	var speed: float = c.speed
	var sway: float = c.sway
	var target := Vector3(0.0, c.target_y, 0.0)
	angle += delta * speed * (0.12 + a.mid * 0.5)
	roll += delta * c.roll * (0.3 + a.mid)

	match int(c.mode):
		ORBIT:
			cam.position = Vector3(cos(angle) * dist, c.height + sin(t * 0.17) * sway, sin(angle) * dist)
			cam.look_at(target)
		FRONT:
			cam.position = Vector3(sin(t * 0.21 * speed) * sway * 0.75, c.height * 0.3 + cos(t * 0.17 * speed) * sway * 0.75, dist)
			cam.look_at(target)
		FLY:
			# Dentro do túnel / corredor do raymarch, olhando para -Z.
			var pos := Vector3(sin(t * 0.5 * speed) * sway * 0.4, c.target_y + cos(t * 0.37 * speed) * sway * 0.4, 0.0)
			cam.transform = Transform3D(Basis(), pos)
		AERIAL:
			cam.position = Vector3(cos(angle) * dist * 0.6, dist * 0.9 + c.height, sin(angle) * dist * 0.6)
			cam.look_at(target)
		DRIFT:
			drift_t += delta * speed
			var d := drift_t
			cam.position = Vector3(
				sin(d * 0.13) * cos(d * 0.071) * dist,
				c.height + sin(d * 0.097) * dist * 0.4,
				cos(d * 0.11) * dist)
			if cam.position.length() < 0.5:
				cam.position = Vector3(0, 0, 0.5)
			cam.look_at(target + Vector3(sin(d * 0.31), cos(d * 0.23), 0.0) * sway * 0.3)

	if c.roll != 0.0:
		cam.rotate_object_local(Vector3(0, 0, 1), roll)
	if c.shake > 0.0 and k > 0.01:
		cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * k * c.shake
	cam.fov = clampf(c.fov + k * c.fov_kick, 10.0, 170.0)
