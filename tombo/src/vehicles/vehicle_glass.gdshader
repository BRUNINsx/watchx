shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Vidro: fumê barato com brilho de borda; `crack` desenha a teia da pancada.
#include "vehicle_dents.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.05, 0.08, 0.1);
uniform float density = 0.42;
instance uniform vec4 crack = vec4(0.0);   // xyz ponto da pancada, w intensidade

varying vec3 v_pos;
varying float v_side;

void vertex() {
	float c = 0.0;
	v_pos = VERTEX + part_offset;
	v_side = abs(NORMAL.x);
	if (dent_count > 0) {
		VERTEX += dent_offset(v_pos, c);
	}
}

float hash1(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// Raios retos em leque irregular e cordas retas entre um raio e outro.
float web(vec2 p) {
	const float RAYS = 13.0;
	float r = length(p);
	float a = (atan(p.y, p.x) / TAU + 0.5) * RAYS;
	float id = floor(a);
	float lo = id + (hash1(id) - 0.5) * 0.5;
	float up = id + 1.0 + (hash1(mod(id + 1.0, RAYS)) - 0.5) * 0.5;
	// Quem caiu fora do leque pertence ao vizinho.
	float s = id;
	if (a < lo) { s = id - 1.0; up = lo; lo = s + (hash1(mod(s + RAYS, RAYS)) - 0.5) * 0.5; }
	else if (a > up) { s = id + 1.0; lo = up; up = s + 1.0 + (hash1(mod(s + 1.0, RAYS)) - 0.5) * 0.5; }
	s = mod(s + RAYS, RAYS);
	float arc = TAU / RAYS;
	float px = max(fwidth(p.x), fwidth(p.y)) * 0.8;
	float ray = min(abs(a - lo), abs(up - a)) * arc * r;
	float reach = 0.35 + hash1(s + 3.0) * 0.75;
	float w = 0.0022 + px;
	float line = (1.0 - smoothstep(w * 0.4, w, ray)) * (1.0 - smoothstep(reach * 0.7, reach, r));
	float chord = r * cos((a - (lo + up) * 0.5) * arc) * (1.0 + hash1(s + 7.0) * 0.35);
	float k = pow(chord * 3.2, 0.7) * 2.0;
	float ring = abs(fract(k) - 0.5) / max(fwidth(k), 0.0001);
	float keep = step(hash1(s * 5.0 + floor(k)), 0.75 - r * 0.7);
	line = max(line, (1.0 - smoothstep(0.5, 1.4, ring)) * keep * 0.8);
	return max(line, 0.75 * (1.0 - smoothstep(0.015, 0.045, r)));
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Céu refletido na metade de cima, com a linha do horizonte: o vidro ganha volume.
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float sky = smoothstep(-0.02, 0.06, r.y + 0.03 * sin(atan(r.x, r.z) * 5.0)) * smoothstep(0.95, 0.10, r.y);
	ALBEDO = mix(tint, vec3(0.62, 0.74, 0.84), sky * (0.16 + 0.6 * edge));
	ALPHA = mix(density, 0.88, max(edge, sky * 0.35));
	if (crack.w > 0.0) {
		vec3 d = v_pos - crack.xyz;
		float l = clamp(web(v_side > 0.6 ? d.zy : vec2(d.x, d.y * 1.35)), 0.0, 1.0) * crack.w;
		ALBEDO = mix(ALBEDO, vec3(0.85, 0.9, 0.92), l);
		ALPHA = max(ALPHA, l * 0.85);
	}
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.75;
}
