shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// Partícula circular suave, sempre virada para a câmera.

uniform float strength = 3.0;

void vertex() {
	mat4 billboard = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard * mat4(
			vec4(s.x, 0.0, 0.0, 0.0),
			vec4(0.0, s.y, 0.0, 0.0),
			vec4(0.0, 0.0, s.z, 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = smoothstep(1.0, 0.0, d);
	a *= a;
	ALBEDO = COLOR.rgb * strength;
	ALPHA = a * COLOR.a;
}
