shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Marca de queimado e onda de choque no chão: a mesma malha plana, dois usos.
// INSTANCE_CUSTOM.x = 1 marca (fica), 2 onda; y = idade 0..1.

uniform sampler2D map : filter_linear_mipmap;
varying flat vec2 v_what;

void vertex() {
	v_what = INSTANCE_CUSTOM.xy;
}

void fragment() {
	if (v_what.x < 1.5) {
		float a = texture(map, UV).r;
		ALBEDO = vec3(0.018, 0.015, 0.013);
		ALPHA = a * 0.9 * (1.0 - smoothstep(0.8, 1.0, v_what.y));
	} else {
		float r = length(UV - 0.5) * 2.0;
		float front = 1.0 - pow(1.0 - v_what.y, 2.4);
		float ring = smoothstep(front - 0.34, front, r) * (1.0 - smoothstep(front, front + 0.05, r));
		ALBEDO = mix(vec3(1.0, 0.86, 0.62), vec3(0.86, 0.80, 0.72), v_what.y);
		ALPHA = ring * ring * 0.62 * (1.0 - v_what.y) * step(r, 1.0);
	}
}
