shader_type spatial;
// Um material para todas as pessoas. UV.x diz qual cor da pessoa pinta o ponto;
// COLOR escurece dobras ou, no grupo 5, é a própria cor.
render_mode cull_back;

instance uniform vec4 tone_skin : source_color = vec4(0.72, 0.5, 0.37, 1.0);
instance uniform vec4 tone_hair : source_color = vec4(0.1, 0.07, 0.05, 1.0);
instance uniform vec4 tone_top : source_color = vec4(0.3, 0.45, 0.6, 1.0);
instance uniform vec4 tone_legs : source_color = vec4(0.15, 0.18, 0.26, 1.0);
instance uniform vec4 tone_feet : source_color = vec4(0.12, 0.12, 0.13, 1.0);

varying flat float group;

void vertex() {
	group = UV.x;
}

void fragment() {
	int g = int(group + 0.5);
	vec3 base = g == 0 ? tone_skin.rgb : g == 1 ? tone_hair.rgb : g == 2 ? tone_top.rgb : g == 3 ? tone_legs.rgb : g == 4 ? tone_feet.rgb : vec3(1.0);
	ALBEDO = base * COLOR.rgb;
	ROUGHNESS = g == 5 ? 0.35 : (g == 0 ? 0.62 : 0.88);
	SPECULAR = 0.35;
}
