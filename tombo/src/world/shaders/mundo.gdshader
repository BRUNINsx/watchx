shader_type spatial;
// Material único do cenário e dos objetos: uma lista de texturas, camada no
// UV2.x, brilho no UV2.y, acima de 1 = luz própria,
// cor no vértice (sRGB) e oclusão no alfa.
// Um material só = uma chamada de desenho por setor do mapa.
render_mode diffuse_lambert;

uniform sampler2DArray cor_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nr_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D mancha_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float mancha = 0.35;
// Pintura do Sandbox: cor em rgb, força no alfa.
uniform vec4 pintura : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// Camadas metálicas (bit por índice): metal e chapa ondulada.
const int METAIS = (1 << 9) | (1 << 10);
// Chão natural mistura duas camadas em manchas: grama com terra (12+13), terra
// e barro seco com areia (13, 23 + 14), areia com barro seco (14 + 23).
const int MISTOS = (1 << 12) | (1 << 13) | (1 << 14) | (1 << 23);

varying flat float camada;
varying flat float metalico;
varying flat float outra;
varying float altura_muro;
varying vec2 mundo_uv;
varying vec3 tinta;

void vertex() {
	camada = floor(UV2.x + 0.5);
	metalico = (METAIS & (1 << int(camada))) != 0 ? 0.45 : 0.0;
	int c = int(camada);
	outra = (MISTOS & (1 << c)) == 0 ? -1.0 : (c == 12 ? 13.0 : (c == 14 ? 23.0 : 14.0));
	// Parede: o brilho negativo guarda a altura acima da calçada.
	altura_muro = max(-UV2.y - 0.02, 0.0);   // folga: a malha comprimida arredonda o zero
	tinta = COLOR.rgb * COLOR.rgb;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mundo_uv = (w.xz + w.y * vec2(0.37, 0.61)) * 0.045;
}

void fragment() {
	vec3 a = texture(cor_tex, vec3(UV, camada)).rgb;
	vec3 nr = texture(nr_tex, vec3(UV, camada)).rgb;
	float m = texture(mancha_tex, mundo_uv).r;
	if (outra >= 0.0) {
		float grao = dot(a, vec3(0.33)) - 0.5;
		float k = smoothstep(0.50, 0.60, texture(mancha_tex, mundo_uv * 0.61 + 0.37).r + grao * 0.22);
		a = mix(a, texture(cor_tex, vec3(UV * 0.83, outra)).rgb, k * 0.85);
	}
	if (altura_muro > 0.0) {
		// Barro respingado e umidade no pé, escorrido mais acima.
		float borra = texture(mancha_tex, vec2(mundo_uv.x + mundo_uv.y, altura_muro * 0.02) * 9.0).r;
		float pe = 1.0 - smoothstep(0.05, 0.55 + borra * 1.1, altura_muro);
		a *= mix(vec3(1.0), vec3(0.60, 0.53, 0.44), pe * 0.8);
		a *= 1.0 - smoothstep(0.56, 0.8, borra) * 0.22;
	}
	// Pintado: o desenho da textura fica, a cor vira a escolhida.
	float luz = dot(a * tinta, vec3(0.3, 0.59, 0.11));
	vec3 pintado = pintura.rgb * clamp(0.55 + luz * 1.4, 0.0, 1.15);
	ALBEDO = mix(a * tinta, pintado, pintura.a) * mix(1.0, m * 2.0, mancha);
	NORMAL_MAP = vec3(nr.rg, 1.0);
	ROUGHNESS = mix(nr.b, 0.06, clamp(UV2.y, 0.0, 1.0));
	EMISSION = ALBEDO * max(UV2.y - 1.0, 0.0);
	METALLIC = metalico;
	SPECULAR = 0.4;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.25;
}
