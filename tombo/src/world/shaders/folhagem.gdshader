shader_type spatial;
// Plantas: cor por vértice, luz macia pelo verso da folha e vento.
// UV2.y guarda quanto o vértice balança.
render_mode diffuse_lambert_wrap, cull_disabled, specular_disabled;

uniform float vento = 0.09;

varying vec3 tinta;

void vertex() {
	tinta = COLOR.rgb * COLOR.rgb;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float f = TIME * 1.3 + w.x * 0.21 + w.z * 0.17;
	float peso = UV2.y * vento * min(VERTEX.y * 0.35, 1.0);
	VERTEX.x += (sin(f) + 0.45 * sin(f * 2.7 + w.y)) * peso;
	VERTEX.z += cos(f * 0.8 + w.y * 0.6) * peso * 0.7;
}

void fragment() {
	ALBEDO = tinta;
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + vec3(0.0, 0.25, 0.0));
	ROUGHNESS = 0.85;
	BACKLIGHT = tinta * 0.45;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.45;
}
