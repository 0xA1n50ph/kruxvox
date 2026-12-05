// Funções no espírito das fontes/transformações do Hydra (https://hydra.ojack.xyz/).

float hy_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// noise(): ruído de valor suave, saída 0..1.
float hy_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hy_hash(i);
	float b = hy_hash(i + vec2(1.0, 0.0));
	float c = hy_hash(i + vec2(0.0, 1.0));
	float d = hy_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// osc(frequency, sync, offset): listras senoidais com canais RGB defasados.
vec3 hy_osc(float x, float freq, float sync, float offset, float time) {
	float ph = x * freq + time * sync;
	return 0.5 + 0.5 * sin(vec3(ph, ph + offset, ph + offset * 2.0));
}

mat2 hy_rot(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

// Mapeia as três componentes do osc para a paleta atual: o canal dominante escolhe a cor
// (contraste alto, como as listras do Hydra) e o maior valor define o brilho (<= 1).
vec3 hy_palette(vec3 o, vec3 a, vec3 b, vec3 c) {
	vec3 w = o * o * o;
	vec3 hue = (w.r * a + w.g * b + w.b * c) / (w.r + w.g + w.b + 0.0001);
	return hue * max(o.r, max(o.g, o.b));
}

// thresh(): binariza com borda suave.
float hy_thresh(float v, float th, float soft) {
	return smoothstep(th - soft, th + soft, v);
}
