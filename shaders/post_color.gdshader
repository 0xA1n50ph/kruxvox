shader_type canvas_item;
// Etapa final, desenhada sobre a imagem já exibida (lê a tela): anti-estouro automático
// e operações de cor do Hydra (posterize, brightness, contrast, saturate, invert),
// mais vinheta. Fica fora do loop de feedback, então nada disso se acumula.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform bool auto_gain = true;
uniform float gain_target = 0.4;
uniform float posterize = 0.0;    // níveis por canal, < 2 desliga
uniform float brightness = 0.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform float invert = 0.0;
uniform float vignette = 0.0;

void fragment() {
	vec3 col = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	if (auto_gain) {
		// O último mipmap é a média da tela inteira.
		vec3 avg = textureLod(screen_tex, vec2(0.5), 12.0).rgb;
		float l = dot(avg, vec3(0.299, 0.587, 0.114));
		col *= clamp(pow(gain_target / max(l, 0.001), 0.75), 0.3, 1.0);
	}
	if (posterize > 1.5) {
		col = floor(col * posterize + 0.5) / posterize;
	}
	col = (col - 0.5) * contrast + 0.5 + brightness;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);
	col = mix(col, 1.0 - col, invert);
	vec2 d = UV - 0.5;
	col *= 1.0 - vignette * dot(d, d) * 2.5;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
