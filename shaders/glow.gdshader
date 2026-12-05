shader_type spatial;
render_mode unshaded;
// Cor HDR sem iluminação: valores > 1 acionam o glow do Environment.
// Em MultiMesh, COLOR traz a cor por instância.

uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 2.0;

void fragment() {
	ALBEDO = COLOR.rgb * tint.rgb * strength;
}
