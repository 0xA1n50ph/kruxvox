// Operações de cor da etapa final (post_color), em funções puras para serem usadas também
// pelo limitador de flashes (flash_state), que precisa estimar o brilho que a tela vai ter.

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

// Ganho do anti-estouro: escurece quando a média da tela passa do alvo.
float color_gain(bool auto_gain, float gain_target, float mean_luma) {
	if (!auto_gain) {
		return 1.0;
	}
	return clamp(pow(gain_target / max(mean_luma, 0.001), 0.75), 0.3, 1.0);
}

// Brilho, contraste, saturação e inversão (as operações do Hydra que ficam fora do feedback).
vec3 color_tone(vec3 col, float brightness, float contrast, float saturation, float invert) {
	col = (col - 0.5) * contrast + 0.5 + brightness;
	float luma = dot(col, LUMA);
	col = mix(vec3(luma), col, saturation);
	return mix(col, 1.0 - col, invert);
}

// Luminância relativa (linear, 0..1) de uma cor já codificada em gama, como na definição de flash da WCAG.
float relative_luminance(vec3 col) {
	return dot(pow(clamp(col, 0.0, 1.0), vec3(2.2)), LUMA);
}

// Luminância média estimada da tela depois da etapa de cor, a partir da cor média de entrada.
// Ignora posterize e vinheta, que mudam pouco a média.
float graded_luminance(vec3 mean_in, bool auto_gain, float gain_target,
		float brightness, float contrast, float saturation, float invert) {
	vec3 c = mean_in * color_gain(auto_gain, gain_target, dot(mean_in, LUMA));
	return relative_luminance(color_tone(c, brightness, contrast, saturation, invert));
}
