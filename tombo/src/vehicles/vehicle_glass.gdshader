shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Vidro: fumê barato com brilho de borda; `crack` desenha a teia da pancada.
#include "vehicle_dents.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.05, 0.08, 0.1);
uniform float density = 0.42;
instance uniform vec4 crack = vec4(0.0);   // xyz ponto da pancada, w intensidade

varying vec3 v_pos;

void vertex() {
	float c = 0.0;
	v_pos = VERTEX + part_offset;
	if (dent_count > 0) {
		VERTEX += dent_offset(v_pos, c);
	}
}

float web(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float bend = sin(r * 23.0) * 0.06;
	float ray = abs(fract((a + bend) * 2.55 + sin(floor(r * 5.0)) * 0.07) - 0.5);
	float ring = abs(fract(r * 6.5 + sin(a * 7.0) * 0.18) - 0.5);
	float w = 0.02 + 0.012 / (r + 0.12);
	float lines = 1.0 - smoothstep(0.0, w * 2.2, 0.5 - ray);
	lines = max(lines, (1.0 - smoothstep(0.0, 0.07, 0.5 - ring)) * step(fract(sin(floor(a * 2.55) * 12.9 + floor(r * 6.5)) * 43.7), 0.6));
	return lines * (1.0 - smoothstep(0.35, 1.3, r)) + (1.0 - smoothstep(0.0, 0.05, r));
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = tint;
	ALPHA = mix(density, 0.88, edge);
	if (crack.w > 0.0) {
		vec3 d = v_pos - crack.xyz;
		float l = clamp(web(vec2(d.x + d.z * 0.7, d.y * 1.2 + d.z * 0.35)), 0.0, 1.0) * crack.w;
		ALBEDO = mix(ALBEDO, vec3(0.85, 0.9, 0.92), l);
		ALPHA = max(ALPHA, l * 0.85);
	}
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.75;
}
