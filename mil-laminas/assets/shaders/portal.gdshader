shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled;
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform vec4 cor : source_color = vec4(0.95, 0.22, 0.16, 1.0);
uniform float fechado = 0.0;
void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float n = texture(grao, UV * vec2(0.5, 0.8) + vec2(0.0, TIME * 0.10)).r + texture(grao, UV * vec2(0.9, 0.5) - vec2(TIME * 0.05, -TIME * 0.06)).r;
	float b = max(abs(u.x), abs(u.y));
	float a = smoothstep(0.86, 1.18, n + b * 0.32) * 0.75 + smoothstep(0.88, 1.0, b) * 0.6 + 0.05;
	a = mix(a, max(a, 0.72), fechado);
	vec3 c = mix(cor.rgb, vec3(1.0, 0.85, 0.5), smoothstep(1.15, 1.35, n + b * 0.3));
	a *= 0.5;
	ALPHA = a * 0.8; ALBEDO = c * a;
}
