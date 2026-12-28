shader_type spatial;
// Níveis 1 e 2 (trânsito): uma malha só. CUSTOM0 = centro da roda (xyz) e papel do
// vértice (w): 0 fixo, 1 roda que só gira, 2 roda que gira e esterça, 3 sanfona.
#include "vehicle_paint.gdshaderinc"

varying flat vec3 v_tint;
varying flat vec3 v_finish;                     // aspereza, metal, luz
varying flat float v_coat;

instance uniform vec4 pose = vec4(0.0);         // giro, esterço, dobra da articulação

vec2 turn(vec2 v, float a) {
	return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
}

void vertex() {
	vec3 tone;
	vec3 finish;
	float coat;
	read_surface(UV, tone, finish, coat);
	v_tint = tone;
	v_finish = finish;
	v_coat = coat;
	int role = int(CUSTOM0.w + 0.5);
	if (role == 1 || role == 2) {
		vec3 p = VERTEX - CUSTOM0.xyz;
		p.yz = turn(p.yz, -pose.x);
		NORMAL.yz = turn(NORMAL.yz, -pose.x);
		if (role == 2) {
			p.xz = turn(p.xz, pose.y);
			NORMAL.xz = turn(NORMAL.xz, pose.y);
		}
		VERTEX = p + CUSTOM0.xyz;
	} else if (role == 3) {
		// Cada gomo da sanfona acompanha uma fração do ângulo, em torno do pino.
		VERTEX.z -= CUSTOM0.z;
		VERTEX.xz = turn(VERTEX.xz, pose.z * CUSTOM0.x);
		VERTEX.z += CUSTOM0.z;
	}
}

void fragment() {
	vec3 base = texture(atlas, UV).rgb * v_tint;
	ALBEDO = base;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.55;
	ROUGHNESS = mix(v_finish.x, 0.18, v_coat);
	METALLIC = v_finish.y;
	SPECULAR = 0.5 * COLOR.r;
	EMISSION = base * v_finish.z;
}
