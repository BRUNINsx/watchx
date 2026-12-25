shader_type spatial;
render_mode cull_disabled;
// Material único do carro: a cor e o tipo de superfície vêm dos vértices, então
// lataria, borracha, cromado e luzes saem numa só chamada de desenho.
// COLOR.rgb cor, COLOR.a oclusão | UV = aspereza, metal | UV2 = tinta, luz.
#include "vehicle_dents.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.9, 0.6, 0.1);
uniform vec3 accent : source_color = vec3(0.95, 0.95, 0.93);
uniform vec3 rim : source_color = vec3(0.8);
uniform float lamp[8];          // 0 = apagada; índice = UV2.y * 8

varying float v_crush;
varying flat float v_lamp;
varying vec3 v_pos;

void vertex() {
	v_crush = 0.0;
	v_pos = VERTEX + part_offset;
	if (dent_count > 0) {
		VERTEX += dent_offset(v_pos, v_crush);
	}
	int id = int(UV2.y * 8.0 + 0.5);
	v_lamp = id > 0 ? lamp[id - 1] : 0.0;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float mask = UV2.x;
	float is_body = step(0.85, mask);
	float is_accent = step(0.5, mask) * (1.0 - is_body);
	float is_rim = step(0.2, mask) * (1.0 - is_body) * (1.0 - is_accent);
	base = mix(base, paint * COLOR.rgb, is_body);
	base = mix(base, accent * COLOR.rgb, is_accent);
	base = mix(base, rim * COLOR.rgb, is_rim);
	float rough = UV.x;
	float metal = UV.y;
	if (v_crush > 0.02) {
		// Chapa amarrotada: normal por face e tinta lascada.
		vec3 nf = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		nf = dot(nf, VIEW) < 0.0 ? -nf : nf;
		NORMAL = normalize(mix(NORMAL, nf, clamp(v_crush * 0.85, 0.0, 0.85)));
		float n = sin(v_pos.x * 41.0 + sin(v_pos.z * 33.0) * 2.0) * sin(v_pos.y * 47.0 + sin(v_pos.x * 29.0) * 2.0);
		float chip = smoothstep(0.35, 0.5, n * v_crush + v_crush * 0.12) * max(is_body, is_accent);
		base = mix(base, vec3(0.16, 0.16, 0.17), chip);
		rough = mix(rough, 0.6, v_crush * 0.7);
	}
	float ao = COLOR.a;
	float shine = mix(0.5, 0.65, is_body);
	if (!FRONT_FACING) {
		// Avesso da chapa: aparece quando capô, porta ou vidro vão embora.
		base = vec3(0.03, 0.03, 0.032);
		rough = 0.9;
		metal = 0.0;
		ao = 0.6;
		shine = 0.2;
	}
	ALBEDO = base * mix(0.25, 1.0, ao);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = shine;
	AO = ao;
	EMISSION = COLOR.rgb * v_lamp;
}
