shader_type spatial;
render_mode specular_disabled;
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
varying vec2 m;
void vertex() { m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float n = texture(grao, m * 0.012 + TIME * 0.012).r + texture(grao, m * vec2(0.03, 0.02) - TIME * 0.015).r;
	vec3 c = mix(vec3(0.16, 0.48, 0.58), vec3(0.42, 0.76, 0.76), smoothstep(0.75, 1.25, n));
	ALBEDO = mix(c, vec3(0.97, 0.98, 0.92), smoothstep(1.24, 1.27, n));
}
