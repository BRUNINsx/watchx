shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Pássaros em bando no céu e borboletas no pátio: o voo inteiro é conta da placa de vídeo. A posição da cópia guarda números da sorte.
uniform bool borboleta = false;
vec3 rota(vec3 k, float t) {
	if (borboleta) { float a = t * (0.35 + k.x * 0.3) + k.z * 2.1; return vec3((k.z - 4.0) * 3.4 + sin(a) * 3.2 + sin(a * 2.7) * 1.1, 2.6 + k.y * 3.0 + sin(a * 3.1) * 1.2, 79.0 + cos(a * 0.8 + k.x * 6.0) * 13.0); }
	float a = t * 0.085 - k.z * 0.030 + step(7.0, k.z) * 2.4; float r = 105.0 + mod(k.z, 2.0) * 7.0 + k.x * 6.0; return vec3(sin(a) * r, 44.0 + k.y * 5.0 + sin(t * 0.4 + k.z) * 2.0 + step(7.0, k.z) * 12.0, cos(a) * r);
}
void vertex() {
	vec3 k = MODEL_MATRIX[3].xyz; vec3 p = rota(k, TIME); vec3 d = normalize(rota(k, TIME + 0.05) - p); vec3 l = normalize(cross(vec3(0.0, 1.0, 0.0), d)); vec3 c = cross(d, l);
	float plana = borboleta ? 1.0 : smoothstep(-0.3, 0.4, sin(TIME * 0.7 + k.z)); float b = sin(TIME * (borboleta ? 17.0 : 8.0) + k.z * 1.3) * mix(0.12, borboleta ? 1.15 : 0.75, plana) + 0.15;
	float e = borboleta ? 0.30 : 2.1; vec3 v = VERTEX; vec3 q = l * v.x * cos(b * UV.x) + c * abs(v.x) * sin(b) - d * v.z;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p + q * e, 1.0)).xyz;
}
void fragment() { ALBEDO = COLOR.rgb; }
