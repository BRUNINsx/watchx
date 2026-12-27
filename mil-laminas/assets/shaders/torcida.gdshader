shader_type spatial;
render_mode specular_disabled;
uniform float festa = 0.0;
void vertex() {
	float f = float(INSTANCE_ID) * 1.7;
	float v = mix(2.2, 9.0, step(0.15, festa));
	VERTEX.y += abs(sin(TIME * v + f)) * mix(0.10, 1.5, festa);
	VERTEX.x += sin(TIME * v * 0.5 + f) * 0.12 * VERTEX.y * 0.4;
}
void fragment() { ALBEDO = COLOR.rgb; }
void light() { DIFFUSE_LIGHT += (0.55 + 0.45 * smoothstep(-0.05, 0.1, dot(NORMAL, LIGHT))) * LIGHT_COLOR / PI; }
