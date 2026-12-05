shader_type spatial;
render_mode unshaded;
// Instâncias de um primitivo (MultiMesh). INSTANCE_CUSTOM: x = coordenada da banda,
// y = fase aleatória, z = posição na paleta. Escala e rotação de cada instância
// reagem à sua banda do espectro, tudo na GPU.

#include "res://shaders/hydra.gdshaderinc"

uniform sampler2D bands_tex : filter_linear, repeat_disable;
uniform float t = 0.0;
uniform float kick = 0.0;
uniform float high = 0.0;
uniform float react = 1.0;
uniform float intensity = 1.0;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 color_c : source_color;
uniform float base_size = 0.25;
uniform float size_react = 1.5;
uniform float spin_speed = 1.0;
uniform float stretch = 0.0;   // alonga no eixo Y local com a banda
uniform float flicker = 0.0;   // pisca pelos agudos
uniform float color_cycle = 0.0;
uniform float reveal = 1.0;

varying float v_band;
varying float v_col;
varying float v_phase;

vec3 grad(float x) {
	x = fract(x);
	return x < 0.5 ? mix(color_a, color_b, x * 2.0) : mix(color_b, color_c, (x - 0.5) * 2.0);
}

void vertex() {
	float band = texture(bands_tex, vec2(INSTANCE_CUSTOM.x * 0.96 + 0.02, 0.5)).r * react;
	float ph = INSTANCE_CUSTOM.y;
	float a = t * spin_speed * (0.5 + ph) + ph * 6.2831;
	VERTEX.xz = hy_rot(a) * VERTEX.xz;
	VERTEX.xy = hy_rot(a * 0.7) * VERTEX.xy;
	VERTEX *= base_size * (1.0 + band * size_react + kick * 0.3 * size_react);
	VERTEX.y *= 1.0 + band * stretch;
	// Resposta ao som: as instâncias surgem em ordem ao longo do padrão.
	VERTEX *= clamp((reveal * 1.15 - INSTANCE_CUSTOM.w) / 0.15, 0.0, 1.0);
	v_band = band;
	v_col = INSTANCE_CUSTOM.z;
	v_phase = ph;
}

void fragment() {
	vec3 col = grad(v_col + t * color_cycle * 0.05);
	float fl = 1.0 - flicker * step(0.5, fract(v_phase * 13.0 + t * (2.0 + high * 8.0)));
	ALBEDO = col * (0.1 + v_band * 1.2 + kick * 0.3) * fl * intensity;
}
