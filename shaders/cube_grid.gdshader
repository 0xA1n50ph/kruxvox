shader_type spatial;
render_mode unshaded;
// Cubos de uma grade (MultiMesh). A altura vem do espectro somado a ondas e noise();
// a cor é um osc() em espaço de mundo.

#include "res://shaders/hydra.gdshaderinc"

uniform sampler2D bands_tex : filter_linear, repeat_disable;
uniform float t = 0.0;
uniform float mid = 0.0;
uniform float high = 0.0;
uniform float kick = 0.0;
uniform float react = 1.0;
uniform float intensity = 1.0;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 color_c : source_color;
uniform float grid_radius = 14.0;
uniform float height = 5.0;
uniform float wave_freq = 14.0;
uniform float wave_speed = 3.0;
uniform float noise_amp = 1.0;
uniform float noise_scale = 0.25;
uniform float osc_freq = 6.0;
uniform int map_mode = 0; // 0 graves no centro, 1 agudos no centro, 2 linear em X, 3 ângulo
uniform float reveal = 1.0;

varying float v_h;
varying float v_y;
varying vec2 v_cell;

void vertex() {
	vec2 cell = INSTANCE_CUSTOM.xy;
	float d = length(cell) / grid_radius;
	float coord = d;
	if (map_mode == 1) {
		coord = 1.0 - d;
	} else if (map_mode == 2) {
		coord = cell.x / grid_radius * 0.5 + 0.5;
	} else if (map_mode == 3) {
		coord = abs(atan(cell.y, cell.x)) / PI;
	}
	float band = texture(bands_tex, vec2(clamp(coord, 0.0, 1.0) * 0.96 + 0.02, 0.5)).r * react;
	float wave = sin(d * wave_freq - t * wave_speed) * 0.5 + 0.5;
	float n = hy_noise(cell * noise_scale + vec2(t * 0.3, t * 0.17));
	float h = 0.12 + band * height * (0.55 + 0.45 * wave) + n * (0.3 + mid * 2.5) * noise_amp + kick * 1.2 * wave;
	v_h = h;
	v_y = VERTEX.y + 0.5;
	v_cell = cell;
	VERTEX.y = (VERTEX.y + 0.5) * h;
	// Resposta ao som: cubos surgem do centro para fora.
	VERTEX *= clamp((reveal * 1.15 - INSTANCE_CUSTOM.z) / 0.15, 0.0, 1.0);
}

void fragment() {
	vec3 o = hy_osc((v_cell.x + v_cell.y) * 0.08 + v_h * 0.2, osc_freq, 1.5, 2.0, t);
	vec3 col = hy_palette(o, color_a, color_b, color_c);
	col = mix(col, color_c, smoothstep(2.5, 6.0, v_h));
	float top = smoothstep(0.9, 1.0, v_y);
	ALBEDO = col * (0.03 + v_y * min(v_h, 4.0) * 0.07 + top * (0.3 + high * 1.5 + kick * 0.6)) * intensity;
}
