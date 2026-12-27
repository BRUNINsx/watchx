shader_type spatial;
render_mode depth_draw_never, shadows_disabled, cull_disabled;
// Vidro: por fora fumê e espelhado de raspão; por dentro só um reflexo leve do painel
// e do céu, para o motorista perceber que há vidro sem perder a visão.
instance uniform float smoke = 0.35;

void fragment() {
	float grazing = 1.0 - abs(dot(NORMAL, VIEW));
	float edge = grazing * grazing * grazing;
	ALBEDO = vec3(0.012, 0.02, 0.022);
	ROUGHNESS = 0.03;
	if (FRONT_FACING) {
		SPECULAR = 0.8;
		ALPHA = clamp(smoke + (1.0 - smoke) * edge * 0.8, 0.0, 1.0);
	} else {
		SPECULAR = 0.6;
		ALPHA = 0.03 + 0.16 * edge;
	}
}
