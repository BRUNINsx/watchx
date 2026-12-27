shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Fundo das cenas de finalização: uma redoma em volta dos dois lutadores e um disco no chão.
uniform sampler2D grao : repeat_enable, filter_linear_mipmap;
uniform vec4 cor : source_color = vec4(1.0);
uniform vec4 cor2 : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform int tipo = 0;
uniform bool chao = false;
uniform float t = 0.0;
uniform vec3 pa;
uniform vec3 pb;
varying vec3 loc;
varying vec3 mun;
void vertex() { loc = VERTEX; mun = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float n(vec2 p) { return textureLod(grao, p, 0.0).r; }
void fragment() {
	vec3 d = normalize(loc);
	float g = atan(d.x, d.z) / 6.2831853;
	float y = clamp(d.y, 0.0, 1.0);
	vec3 a = cor.rgb; vec3 b = cor2.rgb;
	vec3 c = mix(a * 0.55 + b * 0.45, b, smoothstep(0.0, 0.55, y));
	if (chao) {
		float r = length(loc.xz) / 44.0;
		c = mix(b * 0.8 + a * 0.10, a * 0.55 + b * 0.45, smoothstep(0.25, 1.0, r));
		if (tipo == 10 || tipo == 11) c = a;
		else {
			float e = n(loc.xz * 0.035 + t * (tipo == 3 || tipo == 2 ? 0.05 : 0.0));
			c += a * smoothstep(0.55, 0.8, e) * (tipo == 2 || tipo == 3 ? 0.55 : 0.12);
			c += a * 0.35 * smoothstep(0.012, 0.0, abs(fract(r * 3.0 - t * 0.35) - 0.5) - 0.01) * (1.0 - r);
			for (int i = 0; i < 2; i++) { vec3 p = i == 0 ? pa : pb; float s = 1.6 + p.y * 0.05; c *= 1.0 - 0.62 * smoothstep(s, s * 0.45, length(mun.xz - p.xz)) * clamp(1.0 - p.y * 0.05, 0.0, 1.0); }
		}
	} else if (tipo == 0) { // linhas de velocidade
		float f = n(vec2(g + t * 1.5, y * 7.0)); float h = n(vec2(g + t * 2.6, y * 21.0 + 0.37));
		c = mix(b, a, 0.35 + 0.5 * smoothstep(0.45, 0.62, f)); c = mix(c, vec3(1.0), smoothstep(0.60, 0.70, h) * 0.75);
	} else if (tipo == 1) { // noite com nebulosa e estrelas
		float e = n(vec2(g * 2.0, y * 0.8) + t * 0.004) * 0.6 + n(vec2(g * 5.0, y * 2.0) - t * 0.006) * 0.4;
		c = mix(b, a, smoothstep(0.42, 0.78, e) * 0.75);
		vec2 q = vec2(g * 90.0, d.y * 30.0); vec2 i = floor(q); float s = fract(sin(dot(i, vec2(12.9, 78.2))) * 43758.5);
		c += vec3(1.0, 0.95, 0.85) * step(0.90, s) * smoothstep(0.30, 0.0, length(fract(q) - 0.5)) * (0.6 + 0.4 * sin(t * 5.0 + s * 90.0));
	} else if (tipo == 2) { // fogo
		float e = n(vec2(g * 6.0, y * 1.1 - t * 0.55)) * 0.6 + n(vec2(g * 13.0, y * 2.3 - t * 0.9)) * 0.4;
		float f = e + 0.42 - y * 1.25; c = mix(b, a, smoothstep(0.38, 0.52, f)); c = mix(c, vec3(1.0, 0.93, 0.66), smoothstep(0.66, 0.76, f));
	} else if (tipo == 3) { // fundo do mar
		c = mix(a, b, smoothstep(0.75, 0.0, y)); float e = n(vec2(g * 5.0 + t * 0.03, y * 2.0 - t * 0.05)); float h = n(vec2(g * 5.0 - t * 0.04, y * 2.0 + 0.3));
		c += vec3(0.75, 1.0, 1.0) * smoothstep(0.06, 0.0, abs(e - h)) * 0.32 * (0.3 + y);
	} else if (tipo == 4) { // tempestade
		float e = n(vec2(g * 4.0 + t * 0.05, y * 1.7)) * 0.6 + n(vec2(g * 9.0 - t * 0.08, y * 3.5)) * 0.4;
		c = mix(b * 0.5, a * 0.75, smoothstep(0.35, 0.75, e)); c += vec3(0.9) * step(0.93, fract(sin(floor(t * 11.0)) * 917.3)) * smoothstep(0.4, 0.7, e);
	} else if (tipo == 5) { // poente com um sol enorme
		c = mix(a, b, smoothstep(0.0, 0.6, y)); float s = length(vec2(fract(g + 0.75) - 0.5, (d.y - 0.22) * 0.32)); float s2 = length(vec2(fract(g + 0.25) - 0.5, (d.y - 0.22) * 0.32)); s = min(s, s2);
		c = mix(c, vec3(1.0, 0.96, 0.84), smoothstep(0.070, 0.066, s)); float e = n(vec2(g * 3.0 + t * 0.01, y * 6.0)); c = mix(c, vec3(1.0), smoothstep(0.62, 0.66, e) * 0.35);
	} else if (tipo == 6) { // papel e tinta
		float e = n(vec2(g * 3.0, y * 1.2)) * 0.65 + n(vec2(g * 10.0, y * 6.0)) * 0.35; c = mix(vec3(0.95, 0.91, 0.82), vec3(0.09, 0.07, 0.09), smoothstep(0.60, 0.66, e + 0.18 - y * 0.35)); c = mix(c, a, smoothstep(0.70, 0.74, n(vec2(g * 4.0 + 0.5, y * 2.5))));
	} else if (tipo == 7) { // raios de luz subindo
		float e = n(vec2(g * 7.0 + t * 0.02, 0.2)) * 0.6 + n(vec2(g * 17.0 - t * 0.03, 0.7)) * 0.4; c = mix(b, a, smoothstep(0.40, 0.72, e) * (1.0 - y * 0.6)); c = mix(c, vec3(1.0), smoothstep(0.35, 0.0, y) * 0.55);
	} else if (tipo == 8) { // aurora
		float o = 0.35 + 0.12 * sin(g * 37.6991118 + t) + 0.1 * n(vec2(g * 4.0 + t * 0.02, 0.4)); float f = smoothstep(o - 0.03, o, y) * smoothstep(o + 0.45, o, y);
		c = mix(b, a, f * (0.45 + 0.55 * n(vec2(g * 24.0, t * 0.05)))); c += vec3(1.0) * step(0.985, n(vec2(g * 60.0, y * 25.0))) * 0.6;
	} else if (tipo == 9) { // vazio
		c = mix(a, b, smoothstep(0.0, 0.12, y)); c = mix(c, a, smoothstep(0.66, 0.72, n(vec2(g * 3.0 + t * 0.03, y * 1.5 - t * 0.02))) * 0.35);
	} else c = a;
	ALBEDO = c;
}
