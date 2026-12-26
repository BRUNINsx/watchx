shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
// Fogo que vira fumaça. A textura guarda relevo (RG) e densidade (B): a nuvem
// some por limiar, comendo as bordas e dobras, em vez de ficar transparente
// inteira; e o miolo mais denso é o que fica quente por mais tempo.
// INSTANCE_CUSTOM: x ângulo, y idade 0..1, z sorteio.

uniform sampler2D map : filter_linear_mipmap;
uniform float heat = 1.6;          // 0 = só fumaça
uniform float cooling = 2.7;       // quão rápido o fogo apaga
uniform float soft = 0.2;           // borda: fogo é recortado, fumaça é macia
uniform float fade_from = 0.5;
uniform float glow = 1.35;
varying flat vec4 v_cell;          // xy canto do quadro; zw cos/sen do giro
varying flat float v_age;

void vertex() {
	float a = INSTANCE_CUSTOM.x;
	v_age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	float cell = floor(min(INSTANCE_CUSTOM.z, 0.999) * 4.0);
	v_cell = vec4(mod(cell, 2.0) * 0.5, floor(cell * 0.5) * 0.5, cos(a), sin(a));
	float s = length(MODEL_MATRIX[0].xyz);
	vec2 p = mat2(vec2(v_cell.z, v_cell.w), vec2(-v_cell.w, v_cell.z)) * VERTEX.xy * s;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), MODEL_MATRIX[3]);
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(0, 0, 0, 1) + vec4(p, 0, 0));
}

void fragment() {
	vec3 t = texture(map, v_cell.xy + clamp(UV, 0.01, 0.99) * 0.5).rgb;
	float gone = smoothstep(fade_from, 1.0, v_age);
	float body = smoothstep(gone * 1.02, gone * 1.02 + soft + 0.4 * gone, t.b);
	if (body < 0.01) {
		discard;
	}
	// Relevo em tela, desfeito o giro: luz sempre de cima.
	vec2 n = t.rg * 2.0 - 1.0;
	n.y = -n.y;
	n = vec2(v_cell.z * n.x - v_cell.w * n.y, v_cell.w * n.x + v_cell.z * n.y);
	float light = clamp(0.45 + (0.95 - soft) * n.y - 0.2 * n.x, 0.0, 1.2);
	vec3 smoke = COLOR.rgb * mix(vec3(0.20, 0.18, 0.17), vec3(1.55, 1.52, 1.5), light);
	float hot = heat * (0.55 + 0.75 * t.b) - v_age * cooling * (1.25 - 0.35 * t.b) - 0.30 * abs(n.x * n.y);
	hot = clamp(hot, 0.0, 1.0);
	vec3 fire = vec3(1.0, 0.16, 0.02) * smoothstep(0.0, 0.32, hot) + vec3(0.25, 0.42, 0.03) * smoothstep(0.22, 0.62, hot) + vec3(0.1, 0.42, 0.42) * smoothstep(0.62, 1.0, hot);
	float burning = smoothstep(0.02, 0.30, hot);
	ALBEDO = mix(smoke, fire * glow, burning) * body * COLOR.a;
	ALPHA = body * COLOR.a * mix(1.0, 0.86, burning);
}
