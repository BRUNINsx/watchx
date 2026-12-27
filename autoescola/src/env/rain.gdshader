shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Cada gota mora num lugar fixo de uma caixa que se repete em volta da câmera: nada é
// calculado na CPU. O risco aponta para a velocidade relativa ao olho.
uniform vec3 tint : source_color;
uniform float amount;          // 0..1: quantas gotas existem
uniform vec3 fall = vec3(0.7, -8.5, 0.3);
uniform vec3 eye;
uniform vec3 eye_speed;
uniform mat4 car_inverse;
uniform vec3 car_mid;
uniform vec3 car_half;         // zero = não há cabine a proteger
uniform vec4 beam;             // xyz = de onde sai o farol, w = força
uniform vec3 beam_dir;
const vec3 BOX = vec3(18.0, 11.0, 18.0);
varying float soft;

void vertex() {
	vec3 p = VERTEX * BOX + fall * TIME * (0.9 + 0.2 * CUSTOM0.x);
	p = mod(p - eye + BOX * 0.5, BOX) - BOX * 0.5 + eye;
	vec3 rel = fall - eye_speed;
	vec3 streak = rel * 0.034;
	vec3 view = p - eye;
	float dist = length(view);
	vec3 side = normalize(cross(streak, view) + vec3(1e-4));
	float wide = max(0.0035, dist * 0.003);
	vec3 inside = abs((car_inverse * vec4(p, 1.0)).xyz - car_mid) - car_half;
	bool dry = car_half.x > 0.0 && max(inside.x, max(inside.y, inside.z)) < 0.0;
	bool gone = CUSTOM0.y > amount || dry || dist < 0.45;
	VERTEX = gone ? eye : p + side * (UV.x - 0.5) * wide + streak * (UV.y - 0.5);
	vec3 to = p - beam.xyz;
	float lit = beam.w * smoothstep(0.86, 0.97, dot(normalize(to), beam_dir)) * clamp(1.0 - length(to) / 22.0, 0.0, 1.0);
	soft = (0.5 + 0.45 * lit) * smoothstep(9.0, 6.0, dist);
	COLOR.rgb = mix(tint, vec3(1.0, 0.96, 0.88), lit);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = soft * (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y);
}
