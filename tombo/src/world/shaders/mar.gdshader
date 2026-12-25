shader_type spatial;
// Mar: ondas só na normal, cor por ângulo e espuma perto da areia (UV.y = 0 na praia).
render_mode specular_schlick_ggx;

uniform sampler2D mancha_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 raso : source_color = vec3(0.16, 0.56, 0.56);
uniform vec3 fundo : source_color = vec3(0.02, 0.17, 0.27);

varying vec3 mundo;

float onda(vec2 p) {
	float a = texture(mancha_tex, p * 0.031 + TIME * vec2(0.006, 0.011)).r;
	float b = texture(mancha_tex, p * 0.083 - TIME * vec2(0.013, 0.007)).r;
	return a * 0.65 + b * 0.35;
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float e = 0.6;
	float h = onda(mundo.xz);
	vec3 n = normalize(vec3((h - onda(mundo.xz + vec2(e, 0.0))) * 2.2, 1.0, (h - onda(mundo.xz + vec2(0.0, e))) * 2.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float longe = smoothstep(0.0, 45.0, mundo.z - 146.0);
	vec3 c = mix(raso, fundo, longe);
	float linha = mundo.z - 147.5 - sin(TIME * 0.7 + mundo.x * 0.05) * 1.1 - (h - 0.5) * 7.0;
	float espuma = smoothstep(1.7, 0.2, abs(linha)) * smoothstep(0.35, 0.6, h + 0.12);
	espuma = max(espuma, smoothstep(0.74, 0.86, h) * 0.5 * (1.0 - longe));
	ALBEDO = mix(c, vec3(0.92, 0.95, 0.93), espuma);
	ALPHA = clamp(0.45 + longe * 1.2 + espuma, 0.0, 1.0);
	ROUGHNESS = mix(0.12, 0.6, espuma);
	SPECULAR = 0.6;
}
