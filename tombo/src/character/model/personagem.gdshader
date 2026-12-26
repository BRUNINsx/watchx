shader_type spatial;
render_mode cull_back;
// Um material só para o personagem inteiro. A cor de cada peça vem por instância,
// então todos os personagens dividem o mesmo material e os mesmos dois atlas.
//   COLOR.rgb = cor base com sombra de contato (sRGB); COLOR.a = quem tinge (1: A, 0,5: B, 0: ninguém)
//   UV2.x = quanto o corpo engorda ali; UV2.y = desloca o atlas (0,5: boca, 1: olho) ou marca o forro (0,125)
//   atlas.a = quanto a tinta vale naquele desenho
//   CUSTOM0.xy = UV do atlas de detalhe, assado do modelo fino:
//     detalhe.a, .g = normal tangente x, y; .r = claridade (0,5 = igual); .b = rugosidade (0,5 = igual)

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D detalhe : filter_linear_mipmap, repeat_disable;
uniform float rim = 0.22;

instance uniform vec4 tint_a : source_color = vec4(1.0);
instance uniform vec4 tint_b : source_color = vec4(1.0);
instance uniform vec4 uv_sel = vec4(0.0);          // xy: boca, zw: olho
instance uniform vec3 corpo = vec3(0.0, 0.8, 0.0); // x: engordar (m), y: rugosidade, z: 1 = tinta A é pele, 2 = tinta B

varying vec3 v_tint;
varying vec2 v_det;
varying float v_rough;
varying float v_skin;

void vertex() {
	bool forro = UV2.y > 0.05 && UV2.y < 0.2;   // olha para dentro, mas acompanha o pano
	VERTEX += (forro ? -NORMAL : NORMAL) * corpo.x * UV2.x;
	UV += UV2.y > 0.75 ? uv_sel.zw : (UV2.y > 0.25 ? uv_sel.xy : vec2(0.0));
	v_det = CUSTOM0.x + CUSTOM0.y > 0.0 ? CUSTOM0.xy : vec2(0.9922, 0.9922);   // rosto não tem: célula neutra
	bool a = COLOR.a > 0.75;
	bool b = COLOR.a > 0.25 && !a;
	v_tint = a ? tint_a.rgb : (b ? tint_b.rgb : vec3(1.0));
	v_skin = (a && corpo.z > 0.5 && corpo.z < 1.5) || (b && corpo.z > 1.5) ? 1.0 : 0.0;
	v_rough = UV2.y > 0.75 ? 0.10 : (corpo.z > 1.5 && b ? 0.58 : corpo.y);
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	vec4 t = texture(atlas, UV);
	vec4 d = texture(detalhe, v_det);
	vec3 base = t.rgb * COLOR.rgb * mix(vec3(1.0), v_tint, t.a);
	// Dobra funda de pele puxa para o vermelho em vez de cinza.
	float luz = d.r * 2.0;
	base *= mix(vec3(luz), pow(vec3(luz), vec3(0.80, 1.05, 1.10)), v_skin);
	ALBEDO = base;
	NORMAL_MAP = vec3(d.a, d.g, 1.0);
	ROUGHNESS = clamp(v_rough * d.b * 2.0, 0.05, 1.0);
	SPECULAR = 0.35;
	// Luz que atravessa a pele: a borda da sombra fica quente.
	BACKLIGHT = base * vec3(0.26, 0.10, 0.06) * v_skin;
	// Contorno de luz suave: destaca o personagem do cenário na tela pequena.
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = base * f * f * f * rim;
}
