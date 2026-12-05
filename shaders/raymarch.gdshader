shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, skip_vertex_transform;
// Quad de tela cheia que faz raymarching de SDFs repetidos no espaço. Escreve DEPTH,
// então se combina corretamente com as outras camadas 3D. O campo se desloca em Z
// (travel), dando a sensação de voo.

#include "res://shaders/hydra.gdshaderinc"

uniform float t = 0.0;
uniform float bass = 0.0;
uniform float mid = 0.0;
uniform float high = 0.0;
uniform float kick = 0.0;
uniform float intensity = 1.0;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 color_c : source_color;
uniform float cell = 5.0;
uniform float travel = 0.0;
uniform float morph = 0.0;
uniform int shape_mode = 0; // 0 auto (toro<->caixa), 1 toro, 2 caixa, 3 esfera, 4 octaedro, 5 cruz
uniform float size = 1.0;
uniform float density = 0.55;
uniform float twist = 1.0;
uniform float displace = 0.04;
uniform float glow_amount = 0.012;
uniform float fog = 0.05;
uniform bool corridor = true;
uniform float clear_radius = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float sd_torus(vec3 p, vec2 tt) {
	vec2 q = vec2(length(p.xz) - tt.x, p.y);
	return length(q) - tt.y;
}

float sd_box(vec3 p, vec3 b) {
	vec3 q = abs(p) - b;
	return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}

float sd_octa(vec3 p, float s) {
	p = abs(p);
	return (p.x + p.y + p.z - s) * 0.57735027;
}

float shape(vec3 q, float s) {
	float tor = sd_torus(q, vec2((0.85 + bass * 0.45) * s, (0.16 + high * 0.15) * s));
	if (shape_mode == 1) return tor;
	float box = sd_box(q, vec3((0.5 + mid * 0.35) * s)) - 0.06 * s;
	if (shape_mode == 0) return mix(tor, box, morph);
	if (shape_mode == 2) return box;
	if (shape_mode == 3) return length(q) - (0.7 + bass * 0.4) * s;
	if (shape_mode == 4) return sd_octa(q, (0.95 + bass * 0.5) * s);
	float w = (0.14 + high * 0.1) * s;
	float l = (0.95 + bass * 0.4) * s;
	return min(sd_box(q, vec3(l, w, w)), min(sd_box(q, vec3(w, l, w)), sd_box(q, vec3(w, w, l))));
}

// x = distância, y = 1 se é uma forma (0 em célula vazia; não conta para o glow).
// p está no espaço do campo (mundo + deslocamento do voo).
vec2 map_info(vec3 p) {
	vec3 id = floor(p / cell + 0.5);
	vec3 q = p - cell * id;
	// Centro da célula no mundo: as zonas livres ficam fixas no mundo, não no campo.
	vec3 world_center = cell * id + vec3(0.0, 0.0, travel);
	float shrink = clear_radius > 0.0 ? smoothstep(clear_radius, clear_radius + cell * 1.5, length(world_center)) : 1.0;
	bool in_corridor = corridor && id.x == 0.0 && id.y == 0.0;
	if (in_corridor || shrink < 0.02 || hy_hash(id.xy + id.z * vec2(7.13, 3.71)) > density) {
		vec3 b = cell * 0.5 - abs(q);
		return vec2(max(min(b.x, min(b.y, b.z)), 0.0) + 0.05, 0.0);
	}
	float r = t * 0.6 * twist + dot(id, vec3(1.3, 2.1, 0.7));
	q.xy = hy_rot(r) * q.xy;
	q.yz = hy_rot(r * 0.7 + bass * 1.5 * twist) * q.yz;
	float s = size * shrink * cell / 5.0;
	float d = shape(q, s);
	d += sin(q.x * 7.0 + t * 2.0) * sin(q.y * 7.0) * sin(q.z * 7.0) * displace * (0.3 + high * 2.0);
	return vec2(d, 1.0);
}

float map(vec3 p) {
	return map_info(p).x;
}

vec3 calc_normal(vec3 p) {
	const vec2 k = vec2(1.0, -1.0);
	const float h = 0.002;
	return normalize(
		k.xyy * map(p + k.xyy * h) +
		k.yyx * map(p + k.yyx * h) +
		k.yxy * map(p + k.yxy * h) +
		k.xxx * map(p + k.xxx * h));
}

void fragment() {
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 rd = normalize((INV_VIEW_MATRIX * vec4(normalize(view.xyz / view.w), 0.0)).xyz);
	vec3 ro_world = CAMERA_POSITION_WORLD;
	vec3 offset = vec3(0.0, 0.0, -travel);
	vec3 ro = ro_world + offset;

	float dist = 0.0;
	float glow = 0.0;
	bool hit = false;
	for (int i = 0; i < 96; i++) {
		vec2 info = map_info(ro + rd * dist);
		float d = info.x;
		glow += info.y * exp(-abs(d) * 14.0);
		if (d < 0.001 + dist * 0.001) {
			hit = true;
			break;
		}
		dist += d * 0.75;
		if (dist > 80.0) {
			break;
		}
	}

	vec3 glow_col = glow * glow_amount * mix(color_b, color_c, 0.5) * (0.4 + bass * 2.5 + kick * 2.0);
	if (!hit) {
		if (dot(glow_col, vec3(1.0)) < 0.01) {
			discard;
		}
		ALBEDO = glow_col * intensity;
		DEPTH = 0.0; // plano distante (Z reverso): qualquer outra camada fica na frente
	} else {
		vec3 p = ro + rd * dist;
		vec3 n = calc_normal(p);
		float diff = max(dot(n, normalize(vec3(0.4, 1.0, 0.3))), 0.0);
		float fres = pow(1.0 - max(dot(n, -rd), 0.0), 3.0);
		vec3 o = hy_osc(p.z * 0.08 + p.x * 0.05, 4.0, 1.0, 2.1, t);
		vec3 base = hy_palette(o, color_a, color_b, color_c);
		vec3 col = base * (0.2 + diff * 1.2) + color_c * fres * (0.4 + high * 3.0);
		col *= exp(-dist * fog);
		ALBEDO = (col + glow_col) * intensity;
		vec3 world_hit = ro_world + rd * dist;
		vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_hit, 1.0);
		DEPTH = clip.z / clip.w;
	}
}
