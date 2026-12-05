shader_type spatial;
render_mode unshaded, cull_disabled;
// Terreno-espectrograma: X = frequência, Z = tempo. history_tex é um buffer circular
// (64 bandas x rows linhas); a linha mais nova fica na borda +Z. Malha em arame com
// cores osc() pela altura.

#include "res://shaders/hydra.gdshaderinc"

uniform sampler2D history_tex : filter_linear, repeat_enable;
uniform float write_row = 0.0;
uniform float rows = 128.0;
uniform float t = 0.0;
uniform float high = 0.0;
uniform float kick = 0.0;
uniform float react = 1.0;
uniform float intensity = 1.0;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 color_c : source_color;
uniform float height = 6.0;
uniform float grid = 96.0;
uniform float osc_freq = 5.0;
uniform float fill = 0.25;
uniform float relief = 0.05;
uniform int mirror = 1; // 1 graves no centro, 0 graves à esquerda
uniform float reveal = 1.0;

varying float v_h;

float sample_height(vec2 uv) {
	float freq = mirror == 1 ? abs(uv.x - 0.5) * 2.0 : uv.x;
	float age = 1.0 - uv.y;
	float row = (write_row - age * (rows - 1.0) + 0.5) / rows;
	return texture(history_tex, vec2(freq * 0.96 + 0.02, row)).r * react;
}

void vertex() {
	float h = sample_height(UV);
	// Leve relevo de noise() para o terreno não ficar plano no silêncio.
	h += hy_noise(UV * 12.0 + vec2(0.0, t * 0.2)) * relief;
	v_h = h;
	VERTEX.y += h * height;
}

void fragment() {
	// Resposta ao som: o terreno se espalha a partir dos graves.
	float freq = mirror == 1 ? abs(UV.x - 0.5) * 2.0 : UV.x;
	if (freq > reveal * 1.1 - 0.05) {
		discard;
	}
	vec2 g = UV * grid;
	vec2 w = fwidth(g);
	vec2 lines = abs(fract(g - 0.5) - 0.5) / max(w, vec2(0.0001));
	float line = 1.0 - min(min(lines.x, lines.y), 1.0);
	vec3 o = hy_osc(v_h * 2.0 - UV.y * 0.5, osc_freq, 2.0, 2.2, t);
	vec3 col = hy_palette(o, color_a, color_b, color_c);
	float glow = 0.6 + v_h * 3.0 + high * 1.5 + kick;
	ALBEDO = col * (0.03 + v_h * fill + line * glow) * intensity;
}
