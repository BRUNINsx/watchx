shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
// Coisas soltas no ar em volta da câmera: folha, floco, areia, poeira e risco de
// velocidade. A posição é conta direta do tempo, dobrada numa caixa que anda com
// a câmera: nenhum cálculo por quadro fora da GPU, uma chamada de desenho.

uniform vec3 box = vec3(26.0, 13.0, 26.0);
uniform vec3 wind = vec3(1.5, -0.5, 0.4);
uniform float flutter = 0.6;
uniform vec2 size = vec2(0.05, 0.1);
uniform int look = 0;                // 0 folha, 1 floco/poeira, 2 risco ao longo de `stretch`
uniform vec3 stretch = vec3(0.0);
uniform vec4 color_a : source_color = vec4(1.0);
uniform vec4 color_b : source_color = vec4(1.0);
uniform float strength = 1.0;
varying vec4 v_color;

vec4 rnd(float n) {
	return fract(sin(vec4(n, n + 17.3, n + 41.7, n + 93.1) * vec4(12.9898, 78.233, 37.719, 9.151)) * 43758.5453);
}

void vertex() {
	vec4 a = rnd(float(INSTANCE_ID) + 1.0);
	vec4 b = rnd(float(INSTANCE_ID) + 501.0);
	vec3 p = a.xyz * box + wind * TIME * (0.7 + 0.6 * a.w);
	p += flutter * vec3(sin(TIME * (0.9 + b.x) + b.y * 6.3), 0.4 * sin(TIME * (1.7 + b.z) + b.x * 6.3), cos(TIME * (0.8 + b.w) + b.z * 6.3));
	vec3 rel = mod(p - CAMERA_POSITION_WORLD, box) - box * 0.5;
	float s = mix(size.x, size.y, b.w);
	vec3 at = (VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + rel, 1.0)).xyz;
	vec2 c = UV - 0.5;
	vec3 view;
	if (look == 2) {
		vec3 axis = mat3(VIEW_MATRIX) * stretch;
		vec3 side = normalize(cross(axis, at) + vec3(0.0001));
		view = at + axis * c.y + side * c.x * s;
	} else {
		float t = TIME * (1.2 + 2.0 * b.x) + b.y * 6.3;
		vec3 u = look == 0 ? vec3(cos(t), 0.35 * sin(t * 1.3), sin(t)) : vec3(1.0, 0.0, 0.0);
		vec3 v = look == 0 ? normalize(vec3(0.3 * sin(t * 0.7), 1.0, 0.5 * cos(t))) : vec3(0.0, 1.0, 0.0);
		view = at + (u * c.x * (look == 0 ? 0.62 : 1.0) + v * c.y) * s;
	}
	VERTEX = view;
	vec3 edge = abs(rel) / (box * 0.5);
	float fade = 1.0 - smoothstep(0.7, 1.0, max(edge.x, max(edge.y, edge.z)));
	v_color = mix(color_a, color_b, b.z);
	v_color.a *= fade * smoothstep(0.7, 1.8, length(rel)) * strength;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	vec3 tint = v_color.rgb;
	if (look == 0) {
		// Folha: duas curvas que se fecham nas pontas e a nervura no meio.
		float half_width = 0.85 * (1.0 - p.y * p.y);
		a = 1.0 - smoothstep(half_width - 0.12, half_width, abs(p.x));
		tint *= 0.78 + 0.22 * smoothstep(0.02, 0.12, abs(p.x));
	} else if (look == 1) {
		a = 1.0 - smoothstep(0.25, 1.0, length(p));
	} else {
		a = (1.0 - smoothstep(0.0, 1.0, abs(p.x))) * (1.0 - p.y * p.y);
	}
	ALBEDO = tint;
	ALPHA = v_color.a * a;
}
