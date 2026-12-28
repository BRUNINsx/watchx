shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Um material para chão, pintura, prédios e placas: a camada da textura vem no vértice.
// UV2.x = camada; UV2.y = quanto a peça acende à noite; COLOR = cor e oclusão.

uniform sampler2DArray cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray relevo : repeat_enable, filter_linear_mipmap;
uniform sampler2D luz : repeat_disable, filter_linear;   // R = luz dos postes, G = altura do chão / 32
uniform vec4 limite;                                      // x0, z0, largura, profundidade
uniform float noite = 0.0;
global uniform float wetness;

const float TINTA = 21.0;
const float VAR = 22.0;

varying flat float camada;
varying float acende;
varying vec3 mundo;
varying vec3 cima;

void vertex() {
	camada = round(UV2.x);
	acende = UV2.y;
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cima = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (camada == TINTA) {
		v *= 0.9985;                                      // tinta um fio à frente do asfalto
	}
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}

void fragment() {
	vec3 a = texture(cor, vec3(UV, camada)).rgb;
	vec3 r = texture(relevo, vec3(UV, camada)).rgb;
	float chao = smoothstep(0.55, 0.85, cima.y);
	float mancha = texture(cor, vec3(mundo.xz * 0.021, VAR)).r;
	a *= COLOR.rgb * mix(1.0, 0.72 + 0.9 * mancha, chao);
	float aspero = r.z;
	// Molhado: escurece, alisa e junta água nas manchas.
	float agua = wetness * chao;
	float poca = agua * smoothstep(0.22, 0.12, mancha);
	a *= 1.0 - agua * 0.38;
	ALBEDO = a;
	NORMAL_MAP = vec3(mix(r.xy, vec2(0.5), poca), 1.0);
	ROUGHNESS = mix(mix(aspero, aspero * 0.55, agua), 0.06, poca);
	SPECULAR = mix(0.4, 0.6, agua);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.35;
	vec3 brilho = vec3(0.0);
	if (noite > 0.01) {
		vec2 l = texture(luz, (mundo.xz - limite.xy) / limite.zw).rg;
		float h = mundo.y - l.g * 32.0;
		float poste = l.r * smoothstep(9.0, 5.0, h) * (0.35 + 0.65 * max(cima.y, 0.0));
		brilho = a * vec3(1.0, 0.86, 0.66) * poste * 1.1 * COLOR.a;
		// Janela acende só no vidro; letreiro acende inteiro.
		float vidro = camada > 0.5 && camada < 12.5 ? smoothstep(0.35, 0.15, r.z) : 1.0;
		vec3 quente = camada < 12.5 ? vec3(1.0, 0.74, 0.42) * (0.25 + a * 2.0) : a;
		brilho += quente * acende * vidro;
		brilho *= noite;
	}
	EMISSION = brilho;
}
