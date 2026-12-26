// Pele, roupa e cabelo do voluntário. Cada tecido é um cinza normalizado; a cor vem por instância.
//   COLOR.rgb = sombra de contato; COLOR.a = quem tinge (1: A, 0,5: B, 0: ninguém)
//   UV2.x = quanto o porte engorda ali; UV2.y = 1 no globo do olho (a UV anda com o olhar)
//   tex_cor.a = quanto a tinta vale (nos fios: transparência)

uniform sampler2D tex_cor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float relevo = 1.0;
uniform float rim = 0.16;

// Claridade média do tecido (0,55 linear, a de art_src/humano/pintura.py). Como cor, vale nos
// dois renderizadores: o Mobile converte para linear, o GL Compatibility não.
uniform vec4 media : source_color = vec4(0.762, 0.762, 0.762, 1.0);

instance uniform vec4 tint_a : source_color = vec4(1.0);
instance uniform vec4 tint_b : source_color = vec4(1.0);
instance uniform vec4 uv_sel = vec4(0.0);          // zw: olhar
instance uniform vec3 corpo = vec3(0.0, 0.8, 0.0); // x: engordar (m), y: rugosidade, z: 1 = tinta A é pele, 2 = tinta B

varying vec3 v_tint;
varying float v_rough;
varying float v_skin;
varying float v_eye;
varying float v_tinge;

void vertex() {
	VERTEX += NORMAL * corpo.x * UV2.x;
	v_eye = step(0.5, UV2.y);
	UV += uv_sel.zw * v_eye;
	bool a = COLOR.a > 0.75;
	bool b = COLOR.a > 0.25 && !a;
	v_tinge = a || b ? 1.0 : 0.0;
	v_tint = a ? tint_a.rgb : (b ? tint_b.rgb : vec3(1.0));
	v_skin = (a && corpo.z > 0.5 && corpo.z < 1.5) || (b && corpo.z > 1.5) ? 1.0 : 0.0;
	v_rough = v_eye > 0.5 ? 0.12 : (corpo.z > 1.5 && b ? 0.55 : corpo.y);
}

void fragment() {
	vec4 t = texture(tex_cor, UV);
#ifdef FIO
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	float vale = v_tinge;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;   // o cartão do cabelo não escurece de costas
#else
	float vale = t.a * v_tinge;
#endif
	vec3 base = t.rgb * mix(vec3(1.0), v_tint / media.rgb, vale);
	// Dobra funda de pele puxa para o vermelho em vez de cinza.
	float ao = COLOR.r;
	base *= mix(vec3(ao), pow(vec3(ao), vec3(0.75, 1.05, 1.10)), v_skin);
	base *= mix(1.0, 0.90, v_skin);
	ALBEDO = min(base, vec3(0.92));
	NORMAL_MAP = texture(tex_normal, UV).rgb;
	NORMAL_MAP_DEPTH = relevo * (1.0 - v_eye);
	ROUGHNESS = v_rough;
	SPECULAR = mix(0.32, 0.5, v_eye);
	// Luz que atravessa a pele: a borda da sombra fica quente.
	BACKLIGHT = base * vec3(0.26, 0.10, 0.06) * v_skin;
	// Contorno de luz suave: destaca o personagem do cenário na tela pequena.
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = base * f * f * f * rim * (1.0 - v_eye);
}
