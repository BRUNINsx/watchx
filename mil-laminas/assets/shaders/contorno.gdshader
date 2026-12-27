shader_type spatial;
// Contorno preto: a mesma malha do avesso, inflada pela normal média guardada na tangente.
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform float grosso = 0.011;
uniform vec4 traco : source_color = vec4(0.10, 0.055, 0.06, 1.0);
void vertex() {
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += TANGENT * grosso * clamp(d / 22.0, 0.55, 2.4);
}
void fragment() { ALBEDO = traco.rgb; }
