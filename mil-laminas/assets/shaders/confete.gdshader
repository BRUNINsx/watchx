shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Papel picado: sobe da arquibancada, flutua girando e pousa.
uniform vec3 centro; uniform float t = 0.0;
void vertex() {
	vec3 k = MODEL_MATRIX[3].xyz; float q = max(0.0, t - k.x * 0.5); float g = k.y * 6.2831853; float r = 3.0 + sqrt(k.z) * 15.0;
	vec3 p = centro + vec3(cos(g) * r, 0.0, sin(g) * r); p.y = 11.0 + k.x * 9.0 - q * (3.4 + k.z * 2.4) + 3.0 * (1.0 - exp(-q * 4.0)); p.x += sin(q * 2.6 + g) * 1.0; p.z += cos(q * 2.2 + g * 2.0) * 1.0;
	float solo = step(p.y, 0.12); p.y = max(p.y, 0.12); float a = mix(q * 7.0 + g, 1.5708, solo); float b = mix(q * 5.0 + k.z * 9.0, g, solo);
	vec3 v = VERTEX * step(0.001, q) * (1.0 - smoothstep(4.2, 5.0, t)); v = vec3(v.x, v.y * cos(a), v.y * sin(a)); v = vec3(v.x * cos(b) - v.z * sin(b), v.y, v.x * sin(b) + v.z * cos(b));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p + v, 1.0)).xyz;
}
void fragment() { ALBEDO = COLOR.rgb; }
