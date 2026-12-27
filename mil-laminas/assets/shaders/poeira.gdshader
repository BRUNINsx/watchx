shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Nuvem de poeira de desenho: bolinha recortada que cresce e se desfaz. Na matriz: [0][0] tamanho, [1][1] subida, [2][2] duração.
uniform float agora = 0.0;
varying float q; varying flat float s;
void vertex() {
	float dur = MODEL_MATRIX[2][2]; float t = agora - INSTANCE_CUSTOM.w; q = clamp(t / dur, 0.0, 1.0); s = INSTANCE_CUSTOM.y;
	float e = 1.0 - (1.0 - q) * (1.0 - q); vec3 p = MODEL_MATRIX[3].xyz + vec3(INSTANCE_CUSTOM.x, 0.0, INSTANCE_CUSTOM.z) * e * 0.42 + vec3(0.0, MODEL_MATRIX[1][1] * e, 0.0);
	float r = MODEL_MATRIX[0][0] * (0.24 + 0.34 * e) * step(0.0, t) * step(t, dur); vec4 o = VIEW_MATRIX * vec4(p, 1.0); o.xy += VERTEX.xy * r; VERTEX = (inverse(MODELVIEW_MATRIX) * o).xyz;
}
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float r = length(u); float g = atan(u.y, u.x) + s * 6.28; float b = 0.80 + 0.12 * sin(g * 3.0) + 0.08 * sin(g * 5.0 + s * 9.0);
	float furo = length(u - vec2(cos(s * 6.28), sin(s * 6.28)) * 0.25); float a = step(r, b) * step(q * 1.7 - 0.45, furo);
	if (a < 0.5) discard; // recorte seco: nuvens sobrepostas não viram um borrão transparente
	ALBEDO = COLOR.rgb * (u.y > 0.15 - 0.3 * s ? 0.88 : 1.06);
}
