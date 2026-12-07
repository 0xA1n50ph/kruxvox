shader_type canvas_item;
// Modo seguro contra flashes: o estado do limitador, num SubViewport de 1 x 1 (HDR, para ter
// precisão) que alterna com outro a cada quadro, como o feedback. Guarda a luminância média
// máxima que a tela pode ter: ela acompanha a imagem quando o brilho cai, mas só pode subir
// `rise` por quadro (0,3 de luminância relativa por segundo). Uma variação de 10% (o limiar de
// flash da WCAG) leva então pelo menos 1/3 s, o que deixa no máximo 3 flashes por segundo,
// venham eles do áudio, do feedback ou de um shader. post_color escurece o quadro até esse limite.

#include "res://shaders/color_ops.gdshaderinc"

uniform sampler2D frame_tex : filter_linear;    // a imagem que post_color vai graduar
uniform sampler2D prev_tex : filter_nearest;    // o estado do quadro anterior
uniform float rise = 0.005;                     // subida máxima neste quadro
uniform bool reset = false;                     // ao ligar: começa no brilho atual, sem escurecer
uniform bool auto_gain = true;
uniform float gain_target = 0.4;
uniform float brightness = 0.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform float invert = 0.0;

const int GRID_X = 16;
const int GRID_Y = 9;

void fragment() {
	// Média da imagem numa grade de 16 x 9 pontos (a textura não tem mipmaps).
	vec3 sum = vec3(0.0);
	for (int y = 0; y < GRID_Y; y++) {
		for (int x = 0; x < GRID_X; x++) {
			vec2 uv = (vec2(float(x), float(y)) + 0.5) / vec2(float(GRID_X), float(GRID_Y));
			sum += textureLod(frame_tex, uv, 0.0).rgb;
		}
	}
	vec3 mean_in = sum / float(GRID_X * GRID_Y);
	float now = graded_luminance(mean_in, auto_gain, gain_target, brightness, contrast, saturation, invert);
	float prev = reset ? now : texture(prev_tex, vec2(0.5)).r;
	COLOR = vec4(min(now, prev + rise), now, 0.0, 1.0);
}
