extends RefCounted
## Esquemas das seções globais da cena: pós-processamento, ambiente e paleta.

const P := preload("res://scripts/params.gd")

const PALETTES := [
	{"name": "Neon", "a": Color(0.1, 0.9, 1.0), "b": Color(0.95, 0.1, 1.0), "c": Color(1.0, 0.8, 0.25)},
	{"name": "Sunset", "a": Color(1.0, 0.35, 0.1), "b": Color(1.0, 0.1, 0.5), "c": Color(1.0, 0.85, 0.45)},
	{"name": "Toxic", "a": Color(0.35, 1.0, 0.2), "b": Color(0.0, 0.55, 1.0), "c": Color(0.9, 1.0, 0.6)},
	{"name": "Ice", "a": Color(0.55, 0.85, 1.0), "b": Color(0.25, 0.3, 1.0), "c": Color(1.0, 1.0, 1.0)},
	{"name": "Lava", "a": Color(1.0, 0.15, 0.05), "b": Color(1.0, 0.55, 0.0), "c": Color(1.0, 0.95, 0.7)},
	{"name": "Vaporwave", "a": Color(1.0, 0.45, 0.8), "b": Color(0.35, 0.85, 1.0), "c": Color(0.75, 0.55, 1.0)},
	{"name": "Mono", "a": Color(0.9, 0.9, 0.95), "b": Color(0.45, 0.45, 0.55), "c": Color(1.0, 1.0, 1.0)},
]


static func post_schema() -> Array:
	return [
		P.b("enabled", "Pós-processamento ativo", true, {"no_random": true}),
		P.f("feedback", "Feedback (rastro)", 0.0, 0.97, 0.5, {"rmin": 0.2, "rmax": 0.85}),
		P.f("fb_zoom", "Zoom do rastro", 0.9, 1.1, 1.0, {"rmin": 0.97, "rmax": 1.04}),
		P.f("zoom_bass", "Zoom pelos graves", -0.1, 0.1, 0.0, {"rmin": -0.03, "rmax": 0.05}),
		P.f("fb_rotate", "Giro do rastro", -0.06, 0.06, 0.0, {"p_default": 0.3, "rmin": -0.02, "rmax": 0.02}),
		P.f("fb_hue", "Matiz do rastro", -0.2, 0.2, 0.0, {"p_default": 0.4, "rmin": -0.06, "rmax": 0.06}),
		P.f("fb_modulate", "Auto-modulação do rastro", 0.0, 2.0, 0.0, {"p_default": 0.5, "rmax": 1.0}),
		P.f("fb_drift", "Deriva vertical", -0.01, 0.01, 0.0, {"p_default": 0.75, "rmin": -0.004, "rmax": 0.004}),
		P.e("blend_mode", "Mistura do rastro", ["Máximo", "Soma", "Diferença"], 0, {"p_default": 0.5}),
		P.i("kaleid", "Caleidoscópio (lados)", 0, 16, 0, {"p_default": 0.5, "rmin": 2, "rmax": 10}),
		P.f("kaleid_speed", "Giro do caleidoscópio", -1.0, 1.0, 0.0, {"rmin": -0.25, "rmax": 0.25}),
		P.e("mirror", "Espelho", ["Nenhum", "Horizontal", "Vertical", "Ambos"], 0, {"p_default": 0.7}),
		P.f("modulate", "Modulação", 0.0, 1.0, 0.0, {"p_default": 0.4, "rmax": 0.3}),
		P.f("modulate_high", "Modulação pelos agudos", 0.0, 2.0, 0.0, {"rmax": 1.0}),
		P.f("mod_freq", "Frequência da modulação", 1.0, 40.0, 8.0, {"rmin": 3.0, "rmax": 20.0}),
		P.f("pixelate", "Pixelizar (células)", 0.0, 400.0, 0.0, {"p_default": 0.8, "rmin": 60.0, "rmax": 240.0}),
		P.f("chroma", "Separação RGB", 0.0, 0.02, 0.0, {"rmax": 0.006}),
		P.f("chroma_kick", "Separação na batida", 0.0, 0.02, 0.004, {"rmax": 0.01}),
		P.b("auto_gain", "Anti-estouro (brilho automático)", true, {"no_random": true}),
		P.f("gain_target", "Nível do anti-estouro", 0.1, 0.9, 0.4, {"no_random": true}),
		P.f("posterize", "Posterizar (níveis)", 0.0, 16.0, 0.0, {"p_default": 0.8, "rmin": 3.0, "rmax": 8.0}),
		P.f("brightness", "Brilho", -0.5, 0.5, 0.0, {"p_default": 0.6, "rmin": -0.08, "rmax": 0.04}),
		P.f("contrast", "Contraste", 0.3, 2.5, 1.0, {"rmin": 0.9, "rmax": 1.4}),
		P.f("saturation", "Saturação", 0.0, 2.5, 1.0, {"rmin": 0.8, "rmax": 1.5}),
		P.f("invert", "Inverter", 0.0, 1.0, 0.0, {"p_default": 0.93, "rmin": 1.0, "rmax": 1.0}),
		P.f("vignette", "Vinheta", 0.0, 1.5, 0.3, {"rmax": 0.8}),
	]


static func env_schema() -> Array:
	return [
		P.c("bg", "Cor de fundo", Color(0.008, 0.008, 0.02), {"dark": true}),
		P.f("glow", "Glow", 0.0, 3.0, 1.0, {"rmin": 0.5, "rmax": 1.3}),
		P.f("glow_strength", "Força do glow", 0.2, 2.0, 1.1, {"rmin": 0.8, "rmax": 1.2}),
		P.f("bloom", "Bloom", 0.0, 0.5, 0.05, {"rmax": 0.1}),
		P.f("threshold", "Limiar do glow", 0.2, 2.0, 0.9, {"rmin": 0.85, "rmax": 1.3}),
		P.f("fog", "Névoa", 0.0, 0.1, 0.015, {"rmax": 0.04}),
		P.f("exposure", "Exposição", 0.3, 3.0, 1.0, {"rmin": 0.8, "rmax": 1.1}),
	]


static func palette_schema() -> Array:
	return [
		P.c("a", "Cor A", PALETTES[0].a),
		P.c("b", "Cor B", PALETTES[0].b),
		P.c("c", "Cor C (destaque)", PALETTES[0].c),
		P.f("transition", "Velocidade da transição", 0.2, 20.0, 2.0, {"no_random": true}),
	]


## Modo "Resposta ao som": em silêncio nada aparece; quanto mais complexo o som, mais
## elementos surgem. Não é sorteado pelo RANDOM nem resetado ao carregar cenas que não
## o definem (é um modo global, como a paleta).
static func response_schema() -> Array:
	return [
		P.b("enabled", "Ativar resposta ao som", false, {"no_random": true}),
		P.f("silence", "Limiar de silêncio", 0.0, 0.3, 0.03, {"no_random": true}),
		P.f("gain", "Sensibilidade", 0.2, 4.0, 1.3, {"no_random": true}),
		P.f("floor", "Presença mínima", 0.0, 0.6, 0.12, {"no_random": true}),
		P.f("grow", "Vel. de surgimento", 0.05, 4.0, 0.6, {"no_random": true}),
		P.f("fade", "Vel. de desaparecer", 0.05, 4.0, 0.35, {"no_random": true}),
		P.f("span", "Faixa por camada", 0.05, 1.0, 0.4, {"no_random": true}),
	]


static func audio_schema() -> Array:
	return [
		P.f("gain_db", "Ganho (dB)", -30.0, 30.0, 0.0),
		P.f("beat_ratio", "Sensibilidade da batida", 1.05, 2.5, 1.3),
		P.f("beat_floor", "Nível mínimo da batida", 0.0, 0.8, 0.15),
		P.f("attack", "Ataque", 2.0, 120.0, 60.0),
		P.f("release", "Decaimento", 0.5, 20.0, 6.0),
		P.f("kick_decay", "Duração do impacto", 1.0, 12.0, 4.0),
	]
