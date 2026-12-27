shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Bandeiras: UV.y = 0 na ponta presa. O vento é só conta na placa de vídeo.
varying vec3 cor;
void vertex() {
	vec3 m = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float f = UV.y;
	VERTEX += NORMAL * sin(TIME * 3.1 + f * 4.0 + UV.x * 1.5 + m.x + VERTEX.x * 0.35 + VERTEX.z * 0.3) * 0.55 * f;
	cor = COLOR.rgb;
}
void fragment() { ALBEDO = cor; }
void light() { DIFFUSE_LIGHT += (0.65 + 0.35 * step(0.0, dot(NORMAL, LIGHT))) * LIGHT_COLOR / PI; }
