shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Marcas no chão, um quadro por instância; o mais velho do anel vai sumindo.
// INSTANCE_CUSTOM: x,y = força no começo e no fim; z = 0 pneu, 1 pé esquerdo,
// 2 pé direito; w = cor (0 borracha, 1 areia, 2 neve, 3 terra).

uniform float head = 0.0;
uniform float capacity = 1024.0;
varying float dark;
varying flat vec2 what;

float ellipse(vec2 p, vec2 c, vec2 r) {
	vec2 d = (p - c) / r;
	return 1.0 - smoothstep(0.72, 1.0, dot(d, d));
}

void vertex() {
	float age = mod(head - float(INSTANCE_ID) + capacity, capacity) / capacity;
	dark = mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, UV.y) * (1.0 - smoothstep(0.7, 0.98, age));
	what = INSTANCE_CUSTOM.zw;
}

void fragment() {
	vec3 tone = what.y < 0.5 ? vec3(0.035, 0.033, 0.035) : (what.y < 1.5 ? vec3(0.42, 0.30, 0.17) : (what.y < 2.5 ? vec3(0.36, 0.47, 0.62) : vec3(0.13, 0.085, 0.05)));
	ALBEDO = tone;
	float a;
	if (what.x < 0.5) {
		float edge = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
		float groove = 0.8 + 0.2 * step(0.12, abs(UV.x - 0.36)) * step(0.12, abs(UV.x - 0.64));
		a = edge * groove * 0.8;
	} else {
		// Sola de tênis: salto, bico e o vão do arco do lado de dentro.
		vec2 p = vec2(what.x < 1.5 ? UV.x : 1.0 - UV.x, UV.y);
		a = max(ellipse(p, vec2(0.52, 0.19), vec2(0.30, 0.19)), ellipse(p, vec2(0.50, 0.68), vec2(0.42, 0.32)));
		a = max(a, ellipse(p, vec2(0.40, 0.42), vec2(0.20, 0.26)));
		a *= 0.72 + 0.28 * step(0.35, fract(UV.y * 9.0));
	}
	ALPHA = dark * a;
}
