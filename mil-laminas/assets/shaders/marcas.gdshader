shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
// Marcas no chão. No dado extra: tipo, hora em que nasceu, duração e um número da sorte.
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform float agora = 0.0;
varying flat vec4 d;
void vertex() { d = INSTANCE_CUSTOM; }
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float r = length(u); float a = 0.0; vec3 c = COLOR.rgb; float v = clamp((agora - d.y) / d.z, 0.0, 1.0);
	float g = texture(grao, UV * 0.21 + d.w * 7.0).r;
	if (d.x < 0.5) { // sandália: sola e calcanhar
		float s = length((u - vec2(0.0, 0.28)) / vec2(0.62, 0.52)); float k = length((u + vec2(0.0, 0.56)) / vec2(0.46, 0.32)); a = smoothstep(1.0, 0.7, min(s, k));
	} else if (d.x < 1.5) { // risco de freada
		float l = abs(fract(u.x * 2.5 + 0.5) - 0.5) * 2.0; a = smoothstep(1.0, 0.3, abs(u.x)) * smoothstep(1.0, 0.1, abs(u.y)) * smoothstep(0.75, 0.2, l + (g - 0.5));
	} else if (d.x < 2.5) { // rachadura: raios tortos a partir do centro
		float t = atan(u.y, u.x) / 6.2831853 + (texture(grao, u * 0.13 + d.w).r - 0.5) * 0.22; float n = 9.0; float l = abs(fract(t * n) - 0.5) * 2.0; float w = mix(0.30, 0.03, r) / max(r, 0.12);
		float comp = 0.55 + 0.45 * fract(sin(floor(t * n) * 12.9 + d.w * 91.0) * 437.5); a = smoothstep(w * 0.55, w * 0.25, 1.0 - l) * smoothstep(comp, comp * 0.8, r) + smoothstep(0.24, 0.10, r + (g - 0.5) * 0.3) * 0.8;
	} else if (d.x < 3.5) { // corte de lâmina
		float w = 0.55 * (1.0 - u.y * u.y); a = smoothstep(w, w * 0.4, abs(u.x + (g - 0.5) * 0.3)); c = mix(c, vec3(0.98, 0.90, 0.72), smoothstep(0.1, 0.5, u.x) * 0.6);
	} else a = smoothstep(1.0, 0.35, r + (g - 0.5) * 0.9) * 0.85; // queimado
	ALBEDO = c; ALPHA = clamp(a, 0.0, 1.0) * COLOR.a * (1.0 - smoothstep(0.65, 1.0, v));
}
