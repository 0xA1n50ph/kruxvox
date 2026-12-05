shader_type spatial;
// Esfera central deformada por ruído simplex 3D; amplitude e detalhe controlados pelo áudio.

uniform float radius = 1.6;
uniform float bass = 0.0;
uniform float mid = 0.0;
uniform float high = 0.0;
uniform float kick = 0.0;
uniform float t = 0.0;
uniform float amp = 1.0;
uniform float freq = 1.0;
uniform float intensity = 1.0;
uniform vec3 color_a : source_color = vec3(0.1, 0.9, 1.0);
uniform vec3 color_b : source_color = vec3(0.9, 0.1, 1.0);
uniform vec3 color_c : source_color = vec3(1.0, 0.8, 0.2);

varying float v_disp;

// Simplex noise 3D (Ashima Arts / Stefan Gustavson, licença MIT).
vec3 mod289_3(vec3 x) { return x - floor(x * (1.0 / 289.0)) * 289.0; }
vec4 mod289_4(vec4 x) { return x - floor(x * (1.0 / 289.0)) * 289.0; }
vec4 permute(vec4 x) { return mod289_4(((x * 34.0) + 1.0) * x); }
vec4 taylor_inv_sqrt(vec4 r) { return 1.79284291400159 - 0.85373472095314 * r; }

float snoise(vec3 v) {
	const vec2 C = vec2(1.0 / 6.0, 1.0 / 3.0);
	const vec4 D = vec4(0.0, 0.5, 1.0, 2.0);
	vec3 i = floor(v + dot(v, C.yyy));
	vec3 x0 = v - i + dot(i, C.xxx);
	vec3 g = step(x0.yzx, x0.xyz);
	vec3 l = 1.0 - g;
	vec3 i1 = min(g.xyz, l.zxy);
	vec3 i2 = max(g.xyz, l.zxy);
	vec3 x1 = x0 - i1 + C.xxx;
	vec3 x2 = x0 - i2 + C.yyy;
	vec3 x3 = x0 - D.yyy;
	i = mod289_3(i);
	vec4 p = permute(permute(permute(
			i.z + vec4(0.0, i1.z, i2.z, 1.0))
			+ i.y + vec4(0.0, i1.y, i2.y, 1.0))
			+ i.x + vec4(0.0, i1.x, i2.x, 1.0));
	float n_ = 0.142857142857;
	vec3 ns = n_ * D.wyz - D.xzx;
	vec4 j = p - 49.0 * floor(p * ns.z * ns.z);
	vec4 x_ = floor(j * ns.z);
	vec4 y_ = floor(j - 7.0 * x_);
	vec4 x = x_ * ns.x + ns.yyyy;
	vec4 y = y_ * ns.x + ns.yyyy;
	vec4 h = 1.0 - abs(x) - abs(y);
	vec4 b0 = vec4(x.xy, y.xy);
	vec4 b1 = vec4(x.zw, y.zw);
	vec4 s0 = floor(b0) * 2.0 + 1.0;
	vec4 s1 = floor(b1) * 2.0 + 1.0;
	vec4 sh = -step(h, vec4(0.0));
	vec4 a0 = b0.xzyw + s0.xzyw * sh.xxyy;
	vec4 a1 = b1.xzyw + s1.xzyw * sh.zzww;
	vec3 p0 = vec3(a0.xy, h.x);
	vec3 p1 = vec3(a0.zw, h.y);
	vec3 p2 = vec3(a1.xy, h.z);
	vec3 p3 = vec3(a1.zw, h.w);
	vec4 norm = taylor_inv_sqrt(vec4(dot(p0, p0), dot(p1, p1), dot(p2, p2), dot(p3, p3)));
	p0 *= norm.x;
	p1 *= norm.y;
	p2 *= norm.z;
	p3 *= norm.w;
	vec4 m = max(0.6 - vec4(dot(x0, x0), dot(x1, x1), dot(x2, x2), dot(x3, x3)), 0.0);
	m = m * m;
	return 42.0 * dot(m * m, vec4(dot(p0, x0), dot(p1, x1), dot(p2, x2), dot(p3, x3)));
}

float displacement(vec3 n) {
	float big = snoise(n * 1.3 * freq + vec3(t * 0.35, t * 0.2, 0.0)) * (0.12 + bass * 0.75 + kick * 0.35);
	float medium = snoise(n * 3.0 * freq + vec3(0.0, t * 0.6, t * 0.3)) * (0.04 + mid * 0.3);
	float fine = snoise(n * 8.0 * freq + vec3(t)) * (0.01 + high * 0.12);
	return (big + medium + fine) * amp;
}

vec3 surface(vec3 n) {
	return n * (radius + displacement(n));
}

void vertex() {
	vec3 n = normalize(VERTEX);
	vec3 helper = abs(n.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t1 = normalize(cross(n, helper));
	vec3 t2 = cross(n, t1);
	float eps = 0.01;
	vec3 p0 = surface(n);
	vec3 p1 = surface(normalize(n + t1 * eps));
	vec3 p2 = surface(normalize(n + t2 * eps));
	vec3 nn = normalize(cross(p1 - p0, p2 - p0));
	if (dot(nn, n) < 0.0) {
		nn = -nn;
	}
	v_disp = length(p0) - radius;
	VERTEX = p0;
	NORMAL = nn;
}

void fragment() {
	float d = clamp(v_disp * 1.8 + 0.5, 0.0, 1.0);
	vec3 base = mix(color_a, color_b, d);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = base * 0.25 * intensity;
	METALLIC = 0.6;
	ROUGHNESS = 0.25;
	EMISSION = (base * (0.25 + bass * 1.2 + kick * 1.5) * smoothstep(0.35, 1.0, d)
			+ color_c * fresnel * (0.6 + high * 4.0)) * intensity;
}
