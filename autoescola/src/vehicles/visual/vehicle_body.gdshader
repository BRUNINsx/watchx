shader_type spatial;
// Nível 0 (jogador): verniz na pintura e grão fino no plástico, no tecido e no couro,
// que ficam a um palmo da câmera na vista do motorista.
#include "vehicle_paint.gdshaderinc"

varying flat vec3 v_tint;
varying flat vec3 v_finish;                     // aspereza, metal, luz
varying flat float v_coat;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
instance uniform vec4 pose = vec4(0.0);         // z = dobra da articulação (sanfona do ônibus)

varying vec2 v_grain;

void vertex() {
	vec3 tone;
	vec3 finish;
	float coat;
	read_surface(UV, tone, finish, coat);
	v_tint = tone;
	v_finish = finish;
	v_coat = coat;
	vec3 n = abs(NORMAL);
	v_grain = (n.x > n.y && n.x > n.z ? VERTEX.zy : (n.y > n.z ? VERTEX.xz : VERTEX.xy)) * 9.0;
	if (UV2.x > 0.0 && pose.z != 0.0) {
		// UV2 = (fração do ângulo, distância do pino): cada gomo gira um pouco.
		float a = pose.z * UV2.x;
		VERTEX.xz = vec2(VERTEX.x * cos(a) - VERTEX.z * sin(a), VERTEX.x * sin(a) + VERTEX.z * cos(a));
	}
}

void fragment() {
	vec3 base = texture(atlas, UV).rgb * v_tint;
	float ao = COLOR.r;
	float rough = v_finish.x;
	float soft = smoothstep(0.45, 0.65, rough) * (1.0 - v_finish.y) * smoothstep(2.5, 0.5, -VERTEX.z);
	if (soft > 0.0) {
		float g = texture(grain, v_grain).r - 0.5;
		base *= 1.0 + g * 0.24 * soft;
		rough = clamp(rough + g * 0.35 * soft, 0.0, 1.0);
	}
	ALBEDO = base;
	AO = ao;
	AO_LIGHT_AFFECT = 0.55;
	ROUGHNESS = rough;
	METALLIC = v_finish.y;
	SPECULAR = 0.5 * ao;
	CLEARCOAT = v_coat * ao;
	CLEARCOAT_ROUGHNESS = 0.04;
	EMISSION = base * v_finish.z;
}
