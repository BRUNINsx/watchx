shader_type spatial;
// Luz em degraus, como desenho animado. A cor vem dos vértices.
render_mode specular_disabled;
uniform vec4 tinta : source_color = vec4(1.0);
uniform float tingir : hint_range(0.0, 1.0) = 0.0;
uniform float clarao : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec3 c = COLOR.rgb;
	c = mix(c, tinta.rgb, tingir);
	ALBEDO = c;
	float borda = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * borda * 0.45 + vec3(1.0, 0.95, 0.85) * clarao;
}
void light() {
	float d = dot(NORMAL, LIGHT);
	float s = smoothstep(-0.03, 0.05, d) * 0.72 + smoothstep(0.52, 0.6, d) * 0.28;
	DIFFUSE_LIGHT += s * min(ATTENUATION, 1.0) * LIGHT_COLOR / PI;
}
