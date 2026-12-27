shader_type spatial;
// Contorno preto: a mesma malha do avesso, inflada pela normal média guardada na tangente.
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
#include "res://assets/shaders/mexe.gdshaderinc"
uniform float grosso = 0.011;
uniform float olhos = 1.0;
uniform vec4 traco : source_color = vec4(0.10, 0.055, 0.06, 1.0);
void vertex() {
	mexe(VERTEX, UV, MODEL_MATRIX[3].xyz);
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += TANGENT * grosso * clamp(d / 22.0, 0.55, 2.4);
	if (UV.y > 2.5 || (UV.y > 0.9 && olhos < 0.95)) VERTEX = vec3(0.0, 1.6, 0.0); // boca e olho fechado não levam traço
}
void fragment() { ALBEDO = traco.rgb; }
