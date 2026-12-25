shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Fita de pneu: cada instância é um trecho; o mais velho do anel vai sumindo.

uniform float head = 0.0;
uniform float capacity = 1024.0;
varying float dark;

void vertex() {
	float age = mod(head - float(INSTANCE_ID) + capacity, capacity) / capacity;
	dark = mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, UV.y) * (1.0 - smoothstep(0.7, 0.98, age));
}

void fragment() {
	ALBEDO = vec3(0.035, 0.033, 0.035);
	float edge = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float groove = 0.8 + 0.2 * step(0.12, abs(UV.x - 0.36)) * step(0.12, abs(UV.x - 0.64));
	ALPHA = dark * edge * groove * 0.62;
}
