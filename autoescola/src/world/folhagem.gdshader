shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Copa e tronco na mesma textura com recorte. COLOR = tom da espécie; COLOR.a = balanço.

uniform sampler2D folhas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
	vec3 m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float v = sin(TIME * 1.3 + m.x * 0.35 + m.z * 0.27) + 0.5 * sin(TIME * 2.9 + m.x * 1.7);
	VERTEX.xz += vec2(0.05, 0.035) * v * COLOR.a;
}

void fragment() {
	vec4 t = texture(folhas, UV);
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 0.9;
	BACKLIGHT = ALBEDO * 0.35;
}
