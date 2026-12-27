shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Face refletora: imagem da câmera do espelho com borda biselada e gotas na chuva.
uniform sampler2D view : source_color, filter_linear, repeat_disable;
uniform vec3 fallback : source_color = vec3(0.32, 0.36, 0.4);
uniform float live = 0.0;
uniform float wet = 0.0;
uniform float glow = 0.0;

float grain(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

void fragment() {
	vec2 uv = UV;
	vec2 cell = floor(UV * vec2(18.0, 11.0));
	vec2 in_cell = fract(UV * vec2(18.0, 11.0)) - 0.5;
	float drop = step(1.0 - wet * 0.35, grain(cell)) * smoothstep(0.42, 0.1, length(in_cell - (vec2(grain(cell + 7.0), grain(cell + 3.0)) - 0.5) * 0.4));
	uv += in_cell * drop * 0.09;
	vec3 seen = mix(fallback, texture(view, clamp(uv, 0.0, 1.0)).rgb, live);
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	seen *= 0.9 + 0.1 * smoothstep(0.0, 0.05, edge);
	ALBEDO = seen + vec3(1.0, 0.78, 0.2) * glow * smoothstep(0.06, 0.0, edge);
}
