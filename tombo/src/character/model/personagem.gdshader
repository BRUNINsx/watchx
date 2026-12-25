shader_type spatial;
render_mode cull_back;
// Um material só para o personagem inteiro. A cor de cada peça vem por instância,
// então todos os personagens dividem o mesmo material e o mesmo atlas.
//   COLOR.rgb = cor base com sombra de contato (sRGB); COLOR.a = quem tinge (1: A, 0,5: B, 0: ninguém)
//   UV2.x = quanto o corpo engorda ali; UV2.y = desloca o atlas (0,5: boca, 1: olho)
//   atlas.a = quanto a tinta vale naquele desenho

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float rim = 0.35;

instance uniform vec4 tint_a : source_color = vec4(1.0);
instance uniform vec4 tint_b : source_color = vec4(1.0);
instance uniform vec4 uv_sel = vec4(0.0);          // xy: boca, zw: olho
instance uniform vec2 corpo = vec2(0.0, 0.8);      // x: engordar (m), y: rugosidade

varying vec3 v_tint;
varying float v_rough;

void vertex() {
	VERTEX += NORMAL * corpo.x * UV2.x;
	UV += UV2.y > 0.75 ? uv_sel.zw : (UV2.y > 0.25 ? uv_sel.xy : vec2(0.0));
	v_rough = UV2.y > 0.75 ? 0.12 : corpo.y;
	v_tint = COLOR.a > 0.75 ? tint_a.rgb : (COLOR.a > 0.25 ? tint_b.rgb : vec3(1.0));
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	vec4 t = texture(atlas, UV);
	ALBEDO = t.rgb * COLOR.rgb * mix(vec3(1.0), v_tint, t.a);
	ROUGHNESS = v_rough;
	SPECULAR = 0.35;
	// Contorno de luz suave: destaca o personagem do cenário na tela pequena.
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = ALBEDO * f * f * f * rim;
}
