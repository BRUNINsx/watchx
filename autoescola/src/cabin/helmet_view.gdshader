shader_type canvas_item;
// O que se vê de dentro do capacete: casco em volta, viseira descendo na frente.
uniform float worn = 0.0;    // 0 fora, 1 vestido
uniform float visor = 0.0;   // 0 aberta, 1 fechada
uniform float aspect = 1.78;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float drop = (1.0 - worn) * 1.7;
	vec2 q = vec2(p.x / (0.96 * aspect * 0.5 + 0.06), (p.y + drop) / 0.56);
	float shell = pow(abs(q.x), 3.4) + pow(abs(q.y), 3.4);
	float dark = smoothstep(0.86, 1.02, shell) * step(0.001, worn);
	dark = max(dark, smoothstep(0.0, 0.02, -p.y - 0.62 + drop * 0.0) * worn);
	float lower = -0.5 + visor * 1.02;               // borda de baixo da viseira
	float behind = step(p.y, lower) * step(0.001, worn) * step(0.001, visor);
	float rim = smoothstep(0.012, 0.0, abs(p.y - lower)) * step(0.001, visor) * (1.0 - step(0.999, visor)) * worn;
	float streak = smoothstep(0.02, 0.0, abs(p.y + p.x * 0.16 + 0.27)) * 0.05 * behind;
	vec3 col = mix(vec3(0.1, 0.12, 0.14), vec3(0.015), dark);
	COLOR = vec4(col + streak + rim * 0.35, clamp(max(dark, behind * 0.13 + rim * 0.6 + streak), 0.0, 1.0));
}
