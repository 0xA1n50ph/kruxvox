shader_type canvas_item;
// Etapa final, desenhada sobre a imagem já exibida (lê a tela): anti-estouro automático
// e operações de cor do Hydra (posterize, brightness, contrast, saturate, invert),
// mais vinheta. Fica fora do loop de feedback, então nada disso se acumula.
// No modo seguro contra flashes, escurece o quadro quando o brilho médio sobe mais rápido do
// que o limite guardado em flash_state (ver flash_state.gdshader).

#include "res://shaders/color_ops.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform bool auto_gain = true;
uniform float gain_target = 0.4;
uniform float posterize = 0.0;    // níveis por canal, < 2 desliga
uniform float brightness = 0.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform float invert = 0.0;
uniform float vignette = 0.0;
uniform bool flash_safe = false;
// 1 x 1: r = luminância máxima permitida neste quadro.
uniform sampler2D flash_state : filter_nearest;

void fragment() {
	vec3 col = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	// O último mipmap é a média da tela inteira.
	vec3 avg = textureLod(screen_tex, vec2(0.5), 12.0).rgb;
	col *= color_gain(auto_gain, gain_target, dot(avg, LUMA));
	if (posterize > 1.5) {
		col = floor(col * posterize + 0.5) / posterize;
	}
	col = color_tone(col, brightness, contrast, saturation, invert);
	if (flash_safe) {
		float now = graded_luminance(avg, auto_gain, gain_target, brightness, contrast, saturation, invert);
		// Folga de 5%: o estado mede numa grade e aqui pelo mipmap; sem ela, a diferença entre as
		// duas medidas escureceria a imagem um pouco o tempo todo.
		float allowed = texture(flash_state, vec2(0.5)).r * 1.05 + 0.002;
		if (now > allowed) {
			// A luminância é linear e a cor está em gama: escala a cor pela raiz 2.2 da razão.
			col *= pow(max(allowed, 0.0) / now, 1.0 / 2.2);
		}
	}
	vec2 d = UV - 0.5;
	col *= 1.0 - vignette * dot(d, d) * 2.5;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
