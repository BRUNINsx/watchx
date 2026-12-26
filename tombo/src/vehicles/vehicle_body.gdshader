shader_type spatial;
render_mode cull_disabled;
// Material único do carro: a cor e o tipo de superfície vêm dos vértices, então
// lataria, borracha, cromado e luzes saem numa só chamada de desenho.
// COLOR.rgb cor, COLOR.a oclusão | UV = aspereza, metal | UV2 = tinta, tipo.
// Tipo: 1-2 farol, 3-4 lanterna, 5 freio, 6 ré, 7 banda do pneu, 8 tecido do banco.
#include "vehicle_dents.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.9, 0.6, 0.1);
uniform vec3 accent : source_color = vec3(0.95, 0.95, 0.93);
uniform vec3 rim : source_color = vec3(0.8);
uniform float burn = 0.0;       // 1 = carcaça depois do fogo
uniform float heat = 0.0;       // brasa e alerta de incêndio
uniform float dirt = 0.0;       // 0 = lavado, 1 = coberto de terra
uniform vec3 dirt_color : source_color = vec3(0.36, 0.25, 0.15);
uniform float lamp[8];          // 0 = apagada; índice = UV2.y * 8

varying float v_crush;
varying flat float v_lamp;
varying flat int v_kind;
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

// Reflexo do cenário sem sonda: chão escuro embaixo, linha do horizonte e faixa clara de céu.
// Entra na cor (não na emissão), então acompanha a luz do mapa.
vec3 gloss(vec3 base, vec3 n, vec3 view, mat4 to_world, float facing, float force) {
	vec3 r = (to_world * vec4(reflect(-view, n), 0.0)).xyz;
	float line = 0.02 + 0.035 * sin(atan(r.x, r.z) * 5.0) + 0.02 * sin(atan(r.x, r.z) * 13.0);
	float sky = smoothstep(line - 0.05, line + 0.05, r.y);
	float band = sky * smoothstep(0.80, 0.10, r.y);
	float fresnel = 0.20 + 0.80 * pow(1.0 - facing, 3.0);
	base *= mix(1.0 - 0.42 * force, 1.0, sky);
	return mix(base, vec3(0.86, 0.92, 1.0), band * fresnel * force);
}

void vertex() {
	v_crush = 0.0;
	v_pos = VERTEX + part_offset;
	if (dent_count > 0) {
		VERTEX += dent_offset(v_pos, v_crush);
	}
	v_kind = int(UV2.y * 8.0 + 0.5);
	v_lamp = v_kind > 0 && v_kind < 7 ? lamp[v_kind - 1] : 0.0;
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
	vec3 glow = COLOR.rgb * v_lamp;
	float shine = mix(0.5, 0.65, is_body);
	float near = smoothstep(9.0, 2.5, -VERTEX.z);
	if (v_kind > 0) {
		if (v_kind == 7) {
			// Banda: blocos em espinha e sulcos.
			float a = atan(v_pos.y, v_pos.z) * 9.0;
			float zig = fract(a + abs(v_pos.x) * 16.0);
			float block = smoothstep(0.08, 0.16, abs(zig - 0.5)) ;
			base *= mix(0.35, 1.5, block);
		} else if (v_kind == 8) {
			// Gomos do estofado com pesponto claro.
			float u = v_pos.x * 17.0;
			float seam = abs(fract(u) - 0.5);
			base *= mix(0.55, 1.0, smoothstep(0.0, 0.12, seam));
			float stitch = smoothstep(0.03, 0.015, abs(seam - 0.075)) * step(0.4, fract(v_pos.z * 75.0 + v_pos.y * 75.0));
			base = mix(base, vec3(0.75, 0.66, 0.5), stitch * near * 0.8);
			base *= 0.9 + 0.2 * mix(0.5, hash(floor(v_pos * 260.0)), near);
		} else {
			// Lente frisada sobre refletor facetado.
			vec2 cell = v_kind < 3 ? vec2(46.0, 22.0) : vec2(62.0, 62.0);
			vec2 f = fract(v_pos.xy * cell) - 0.5;
			vec3 mx = (VIEW_MATRIX * MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
			vec3 my = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
			NORMAL = normalize(NORMAL + (mx * f.x * 0.55 + my * f.y * 0.4) * near);
			float cup = pow(clamp(1.0 - 2.4 * dot(f, f), 0.0, 1.0), 2.0);
			base *= mix(0.72, 0.4 + 0.75 * cup, near);
			glow *= mix(1.0, 0.7 + 0.6 * cup, near);
			shine = 0.8;
		}
	}
	if (is_body + is_accent > 0.5) {
		// Verniz sobre tinta metálica: cor funda, flocos de perto e o mundo refletido.
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float luma = dot(base, vec3(0.3, 0.59, 0.11));
		base = max(mix(vec3(luma), base, 1.0 + 0.55 * is_body), vec3(0.0)) * mix(1.0, 0.76, is_body);
		float fleck = hash(floor(v_pos * 420.0));
		base *= 1.0 + (fleck - 0.45) * 0.24 * near * facing;
		base = gloss(base, NORMAL, VIEW, INV_VIEW_MATRIX, facing, 0.8);
		rough = mix(rough, 0.13, 0.8);
		shine = 0.75;
	} else if (metal > 0.5 && v_kind == 0) {
		// Cromado e roda: contraste forte entre chão e céu.
		base = gloss(base, NORMAL, VIEW, INV_VIEW_MATRIX, clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.0);
	}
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
	if (burn > 0.0) {
		// Fuligem com manchas de ferrugem e cinza; a brasa apaga com o tempo.
		float soot = grain(v_pos * vec3(5.0, 7.0, 5.0));
		float ash = grain(v_pos * 34.0);
		vec3 charred = mix(vec3(0.018, 0.016, 0.015), vec3(0.11, 0.062, 0.036), smoothstep(0.55, 0.85, soot));
		charred = mix(charred, vec3(0.16, 0.155, 0.15), smoothstep(0.72, 0.95, ash) * 0.5);
		base = mix(base, charred, burn);
		rough = mix(rough, 0.92, burn);
		metal *= 1.0 - burn;
		glow = vec3(1.0, 0.24, 0.04) * heat * heat * smoothstep(0.66, 1.0, soot * 0.7 + ash * 0.35) * 1.5;
	} else {
		// Pegando fogo: a frente pisca em laranja.
		glow += vec3(1.0, 0.22, 0.03) * heat * 0.35 * is_body;
	}
	if (dirt > 0.01) {
		// Terra: sobe da saia, some no teto e respinga em manchas.
		float up = clamp(v_pos.y * 0.75, 0.0, 1.0);
		float mud = grain(v_pos * vec3(6.0, 9.0, 5.0)) * 0.6 + grain(v_pos * 31.0) * 0.4;
		float cover = smoothstep(0.62, 0.3, mud * 0.55 + up * 0.75 + 0.42 - dirt * 0.85);
		vec3 soil = dirt_color * (0.65 + 0.6 * mud);
		base = mix(base, soil, cover * 0.94);
		rough = mix(rough, 0.95, cover);
		metal *= 1.0 - cover;
		glow *= 1.0 - 0.5 * cover;
	}
	float ao = COLOR.a;
	if (!FRONT_FACING) {
		// Avesso da chapa: aparece quando capô, porta ou vidro vão embora.
		base = mix(vec3(0.2, 0.195, 0.185), vec3(0.03), burn);
		rough = 0.9;
		metal = 0.0;
		ao = 0.8;
		shine = 0.2;
	}
	ALBEDO = base * mix(0.25, 1.0, ao);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = shine;
	AO = ao;
	EMISSION = glow;
}
