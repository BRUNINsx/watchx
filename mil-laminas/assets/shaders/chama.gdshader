shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Chama de desenho, em duas cores chapadas, com brasas subindo.
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform vec3 c1 : source_color = vec3(0.98, 0.42, 0.10);
uniform vec3 c2 : source_color = vec3(1.0, 0.74, 0.22);
uniform vec3 c3 : source_color = vec3(1.0, 0.96, 0.72);
uniform float forca = 1.0;
uniform float oca = 0.0; // aura: vazada no meio, para não cobrir quem está dentro
varying flat float s;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; s = fract(o.x * 0.37 + o.z * 0.61);
	vec3 r = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z)); vec3 p = o + r * VERTEX.x + vec3(0.0, VERTEX.y, 0.0); VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y); float t = TIME * 0.9 + s * 9.0;
	float n = texture(grao, vec2(u.x * 0.16 + s, u.y * 0.20 - t * 0.55)).r * 0.65 + texture(grao, vec2(u.x * 0.34 - s, u.y * 0.42 - t * 0.9)).r * 0.35;
	float x = u.x + (n - 0.5) * u.y * 1.2; float f = 1.0 - abs(x) * (1.5 + u.y * 1.9) - u.y * 1.05 + (n - 0.45) * 1.1;
	float a = step(0.22, f) * smoothstep(0.0, 0.06, u.y);
	vec3 c = mix(c1, c2, step(0.46, f)); c = mix(c, c3, step(0.70, f));
	vec2 q = vec2(u.x * 5.0 + sin(u.y * 6.0 + t * 2.0) * 0.6, u.y * 6.0 - t * 2.4); vec2 i = floor(q); float h = fract(sin(dot(i, vec2(12.9, 78.2)) + s * 50.0) * 437.5);
	float br = step(0.86, h) * step(length(fract(q) - 0.5), 0.17) * step(abs(u.x), 0.75) * step(0.2, u.y);
	ALBEDO = mix(c2, c, a); ALPHA = max(a * mix(0.94, 0.80 * (1.0 - smoothstep(0.35, 0.95, f)), oca), br * (1.0 - u.y)) * forca;
}
