shader_type spatial;
render_mode cull_disabled;
// Material único do carro: a cor e o tipo de superfície vêm dos vértices, então
// lataria, borracha, cromado e luzes saem numa só chamada de desenho.
// COLOR.rgb cor, COLOR.a oclusão | UV = aspereza, metal | UV2 = tinta, luz.
#include "vehicle_dents.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.9, 0.6, 0.1);
uniform vec3 accent : source_color = vec3(0.95, 0.95, 0.93);
uniform vec3 rim : source_color = vec3(0.8);
uniform float burn = 0.0;       // 1 = carcaça depois do fogo
uniform float heat = 0.0;       // brasa e alerta de incêndio
uniform float lamp[8];          // 0 = apagada; índice = UV2.y * 8

varying float v_crush;
varying flat float v_lamp;
varying vec3 v_pos;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(hash(i), hash(i + vec3(1, 0, 0)), hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)));
	vec4 b = vec4(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), hash(i + vec3(0, 1, 1)), hash(i + vec3(1)));
	vec4 m = mix(a, b, f.z);
	vec2 n = mix(m.xz, m.yw, f.x);
	return mix(n.x, n.y, f.y);
}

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
		// Riscos finos onde raspou e lascas maiores onde a chapa dobrou.
		float n = grain(v_pos * vec3(13.0, 120.0, 34.0)) * 0.55 + grain(v_pos * 38.0) * 0.45;
		float wear = v_crush * max(is_body, is_accent);
		float edge = mix(0.86, 0.5, wear);
		base *= 1.0 - 0.25 * wear;
		base = mix(base, base * 0.35 + 0.22, smoothstep(edge - 0.05, edge, n) * step(0.05, wear));
		base = mix(base, vec3(0.2, 0.2, 0.21), smoothstep(edge, edge + 0.05, n) * step(0.05, wear));
		rough = mix(rough, 0.6, v_crush * 0.7);
	}
	vec3 glow = COLOR.rgb * v_lamp;
	if (burn > 0.0) {
		// Fuligem com manchas de ferrugem e cinza; a brasa apaga com o tempo.
		float soot = grain(v_pos * vec3(5.0, 7.0, 5.0));
		float ash = grain(v_pos * 34.0);
		vec3 charred = mix(vec3(0.018, 0.016, 0.015), vec3(0.11, 0.062, 0.036), smoothstep(0.55, 0.85, soot));
		charred = mix(charred, vec3(0.16, 0.155, 0.15), smoothstep(0.72, 0.95, ash) * 0.5);
		base = mix(base, charred, burn);
		rough = mix(rough, 0.92, burn);
		metal *= 1.0 - burn;
		glow = vec3(1.0, 0.24, 0.04) * heat * smoothstep(0.6, 0.9, soot * 0.7 + ash * 0.35) * 1.6;
	} else {
		// Pegando fogo: a frente pisca em laranja.
		glow += vec3(1.0, 0.22, 0.03) * heat * 0.35 * is_body;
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
	EMISSION = glow;
}
