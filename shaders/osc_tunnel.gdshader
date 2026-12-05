shader_type spatial;
render_mode unshaded, cull_front;
// Parede interna de um cilindro: osc() modulado por noise(), repetido ao redor do túnel.

#include "res://shaders/hydra.gdshaderinc"

uniform float t = 0.0;
uniform float travel = 0.0;
uniform float bass = 0.0;
uniform float mid = 0.0;
uniform float high = 0.0;
uniform float kick = 0.0;
uniform float intensity = 1.0;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 color_c : source_color;
uniform float sides = 6.0;
uniform float freq = 6.0;
uniform float offset = 2.1;
uniform float warp = 1.0;
uniform float stripes = 1.0;
uniform float twist = 0.35;
uniform float reveal = 1.0;

void fragment() {
	// UV.y = 0 na boca do túnel (perto da câmera); 200 unidades de comprimento.
	float dist = UV.y * 200.0 + travel;
	vec2 p = vec2(UV.x * sides, dist * 0.3);
	// Resposta ao som: a parede se materializa em manchas de ruído.
	if (reveal < 1.0 && hy_noise(p * 0.4 + 3.7) > reveal * 1.25 - 0.15) {
		discard;
	}
	vec2 warp_v = vec2(hy_noise(p * 1.3 + t * 0.3), hy_noise(p * 1.3 + 7.3 - t * 0.25)) - 0.5;
	vec2 q = p + warp_v * (0.5 + mid * 2.5) * warp;
	vec3 o = hy_osc(q.x + q.y * twist, freq, 1.2, offset, t);
	vec3 col = hy_palette(o, color_a, color_b, color_c);
	// Faixas escuras entre as listras (thresh), para contraste.
	col *= 0.15 + 0.85 * hy_thresh(o.r, 0.6, 0.06);
	// Listras horizontais binarizadas que passam pela câmera.
	float stripe = hy_thresh(sin(q.y * 3.0 - t * 2.0) * 0.5 + 0.5, 0.8 - high * 0.3, 0.04) * stripes;
	ALBEDO = (col * (0.2 + bass * 0.9 + kick * 0.6) + stripe * color_c * (0.05 + high * 0.6)) * intensity;
}
