shader_type spatial;
render_mode cull_disabled;
// Uma pessoa inteira num desenho só: todas dividem este material. A peça (camada das
// folhas de textura) vem no vértice e a cor de cada peça vem por instância.
//   CUSTOM0 = camada, índice da cor, rugosidade, 1 = pele (sombra quente)
//   COLOR.r = sombra de contato; UV2.x = quanto o porte engorda ali; cor.a = quanto a tinta vale

uniform sampler2DArray tex_cor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray tex_normal : hint_normal, filter_linear_mipmap, repeat_disable;
// Claridade média do tecido em sRGB: vale nos dois renderizadores.
uniform vec4 media : source_color = vec4(0.762, 0.762, 0.762, 1.0);

instance uniform vec4 c_pele : source_color = vec4(0.7, 0.45, 0.3, 1.0);
instance uniform vec4 c_cabelo : source_color = vec4(0.1, 0.07, 0.05, 1.0);
instance uniform vec4 c_cima : source_color = vec4(1.0);
instance uniform vec4 c_baixo : source_color = vec4(0.2, 0.3, 0.5, 1.0);
instance uniform vec4 c_pes : source_color = vec4(0.2, 0.2, 0.2, 1.0);
instance uniform vec4 c_chapeu : source_color = vec4(0.8, 0.1, 0.1, 1.0);
instance uniform float porte = 0.0;

varying vec3 v_tint;
varying flat float v_layer;
varying float v_tinge;
varying float v_rough;
varying float v_skin;

void vertex() {
	VERTEX += NORMAL * porte * UV2.x;
	v_layer = floor(CUSTOM0.x * 255.0 + 0.5);
	int k = int(CUSTOM0.y * 255.0 + 0.5);
	vec3 t[9] = vec3[](vec3(1.0), c_pele.rgb, c_cabelo.rgb, c_cima.rgb, c_baixo.rgb, c_pes.rgb, c_chapeu.rgb, vec3(0.9), vec3(0.015));
	v_tint = t[clamp(k, 0, 8)];
	v_tinge = k > 0 ? 1.0 : 0.0;
	v_rough = CUSTOM0.z;
	v_skin = CUSTOM0.w > 0.002 ? 1.0 : 0.0;
}

void fragment() {
	vec4 t = texture(tex_cor, vec3(UV, v_layer));
	// Fio de cabelo e cílio recortam; no pano o alfa só diz quanto a tinta vale.
	bool fio = (v_layer > 11.5 && v_layer < 14.5) || (v_layer > 0.5 && v_layer < 1.5);
	if (fio && t.a < 0.42) {
		discard;
	}
	vec3 base = t.rgb * mix(vec3(1.0), v_tint / media.rgb, fio ? v_tinge : t.a * v_tinge);
	float ao = COLOR.r;
	base *= mix(vec3(ao), pow(vec3(ao), vec3(0.75, 1.05, 1.10)), v_skin) * mix(1.0, 0.90, v_skin);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL_MAP = texture(tex_normal, vec3(UV, v_layer)).rgb;
	ALBEDO = min(base, vec3(0.92));
	ROUGHNESS = v_rough;
	SPECULAR = 0.35;
	BACKLIGHT = base * vec3(0.26, 0.10, 0.06) * v_skin;
}
