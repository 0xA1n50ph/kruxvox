shader_type canvas_item;
render_mode unshaded;
// Pós-processamento estilo Hydra: combina a cena 3D com o frame anterior (feedback),
// com kaleid, modulate, pixelate, separação RGB e rotação de matiz.
// Roda em duas SubViewports alternadas (ping-pong): prev_tex é a saída da outra.

uniform sampler2D scene_tex : filter_linear, repeat_disable;
uniform sampler2D prev_tex : filter_linear, repeat_disable;
uniform float time = 0.0;
uniform float aspect = 1.7778;

uniform float feedback = 0.0;     // quanto do frame anterior permanece (0..~0.97)
uniform float fb_zoom = 1.0;      // >1 o rastro cresce (túnel), <1 encolhe
uniform float fb_rotate = 0.0;    // rotação do rastro por frame (rad)
uniform vec2 fb_shift = vec2(0.0);
uniform float fb_hue = 0.0;       // rotação de matiz do rastro por frame (rad)
uniform float fb_modulate = 0.0;  // Hydra modulate(o0): o rastro distorce a si mesmo

uniform int kaleid = 0;           // número de lados, < 2 desliga
uniform float kaleid_rot = 0.0;
uniform float modulate = 0.0;     // distorção ondulatória da cena
uniform float mod_freq = 8.0;
uniform float pixelate = 0.0;     // células na horizontal, 0 desliga
uniform float chroma = 0.0;       // separação RGB
uniform int blend_mode = 0;       // 0 max, 1 soma, 2 diferença
uniform int mirror = 0;           // 0 nenhum, 1 horizontal, 2 vertical, 3 ambos

vec3 hue_rotate(vec3 c, float a) {
	const vec3 k = vec3(0.57735);
	float ca = cos(a);
	return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}

vec2 kaleido(vec2 uv, int n, float rot) {
	vec2 p = uv - 0.5;
	p.x *= aspect;
	float a = atan(p.y, p.x) + rot;
	float r = length(p);
	float seg = TAU / float(n);
	a = mod(a, seg);
	a = abs(a - seg * 0.5);
	p = vec2(cos(a), sin(a)) * r;
	p.x /= aspect;
	return p + 0.5;
}

vec3 sample_scene(vec2 uv) {
	vec2 off = vec2(chroma, 0.0);
	return vec3(
		texture(scene_tex, uv + off).r,
		texture(scene_tex, uv).g,
		texture(scene_tex, uv - off).b);
}

void fragment() {
	vec2 uv = UV;
	if (pixelate > 1.0) {
		vec2 cells = vec2(pixelate, pixelate / aspect);
		uv = (floor(uv * cells) + 0.5) / cells;
	}

	vec2 suv = uv;
	if (mirror == 1 || mirror == 3) {
		suv.x = 0.5 - abs(suv.x - 0.5);
	}
	if (mirror == 2 || mirror == 3) {
		suv.y = 0.5 - abs(suv.y - 0.5);
	}
	if (kaleid > 1) {
		suv = kaleido(uv, kaleid, kaleid_rot);
	}
	suv += modulate * 0.04 * vec2(
		sin(suv.y * mod_freq + time * 1.3),
		cos(suv.x * mod_freq * 1.1 - time));
	vec3 scene = sample_scene(suv);

	vec2 p = uv - 0.5;
	p.x *= aspect;
	float c = cos(fb_rotate);
	float s = sin(fb_rotate);
	p = mat2(vec2(c, s), vec2(-s, c)) * p / fb_zoom;
	p.x /= aspect;
	vec2 fuv = p + 0.5 + fb_shift;
	vec3 here = texture(prev_tex, uv).rgb;
	fuv += (here.rg - 0.5) * fb_modulate * 0.04;
	vec3 prev = hue_rotate(texture(prev_tex, fuv).rgb, fb_hue) * feedback;
	// Evita que bordas fora da textura "vazem" para dentro.
	prev *= step(0.0, fuv.x) * step(fuv.x, 1.0) * step(0.0, fuv.y) * step(fuv.y, 1.0);

	vec3 col;
	if (blend_mode == 1) {
		col = scene + prev;
	} else if (blend_mode == 2) {
		col = abs(scene - prev) + scene * 0.5;
	} else {
		col = max(scene, prev);
	}
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
