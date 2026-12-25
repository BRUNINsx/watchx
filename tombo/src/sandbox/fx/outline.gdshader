shader_type spatial;
// Realce por cima do material do objeto: brilho na borda, sem escondê-lo.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 color : source_color = vec4(0.21, 0.76, 1.0, 1.0);
uniform float fill = 0.12;
uniform float pulse = 0.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.8);
	ALBEDO = color.rgb;
	ALPHA = clamp(fill + rim * 0.75 + pulse * 0.12 * sin(TIME * 7.0), 0.0, 1.0) * color.a;
}
