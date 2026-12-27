shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Respingo no asfalto: metade é o anel que abre na água, metade a coroa que pula.
uniform vec3 tint : source_color;
uniform float amount;
uniform vec3 eye;
uniform vec3 ground;           // um ponto do chão
uniform vec3 ground_up = vec3(0.0, 1.0, 0.0);
uniform mat4 car_inverse;
uniform vec3 car_mid;
uniform vec3 car_half;
const float BOX = 18.0;
varying float age;
varying flat float crown;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

void vertex() {
	float beat = TIME * (2.2 + CUSTOM0.x) + CUSTOM0.y * 7.0;
	age = fract(beat);
	float turn = floor(beat);
	vec2 at = vec2(hash(vec2(turn, VERTEX.x * 91.0)), hash(vec2(VERTEX.z * 77.0, turn))) * BOX;
	at = mod(at - eye.xz + BOX * 0.5, BOX) - BOX * 0.5 + eye.xz;
	float y = ground.y - dot(ground_up.xz, at - ground.xz) / max(ground_up.y, 0.3);
	vec3 p = vec3(at.x, y + 0.012, at.y);
	crown = step(0.5, CUSTOM0.z);
	vec2 q = UV * 2.0 - 1.0;
	float dist = distance(p, eye);
	vec3 inside = abs((car_inverse * vec4(p + vec3(0.0, 0.3, 0.0), 1.0)).xyz - car_mid) - car_half;
	bool dry = car_half.x > 0.0 && max(inside.x, inside.z) < 0.0;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), p - eye) + vec3(1e-4));
	vec3 ring = vec3(q.x, 0.0, q.y) * (0.012 + 0.045 * age);
	vec3 jump = side * q.x * 0.026 + vec3(0.0, 0.032 * (1.0 - q.y), 0.0) * sin(age * PI);
	VERTEX = (CUSTOM0.w > amount || dry || dist > BOX * 0.5) ? eye : p + mix(ring, jump, crown);
	COLOR = vec4(tint, smoothstep(9.0, 3.0, dist));
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float ring = smoothstep(0.55, 0.8, r) * smoothstep(1.0, 0.85, r);
	float arc = abs(q.x) * 1.1 + 0.1;
	float beads = smoothstep(0.35, 0.1, abs(-q.y + 0.3 - arc * arc * 0.9)) * smoothstep(1.0, 0.6, abs(q.x)) * step(0.35, fract(q.x * 3.5 + 0.2));
	ALBEDO = COLOR.rgb;
	ALPHA = mix(ring * 0.28, beads * 0.4, crown) * (1.0 - age) * COLOR.a;
}
