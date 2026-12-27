shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
// Um sombreador só para todos os efeitos. tipo escolhe o desenho; k é a idade de 0 a 1.
uniform vec4 cor : source_color = vec4(1.0);
uniform float alfa = 1.0;
uniform float k = 0.0;
uniform float brilho : hint_range(0.0, 1.0) = 0.35;
uniform float giro = 0.0;
uniform float sentido = 1.0;
uniform int tipo = 0;
varying vec3 vn;
void vertex() {
	if (tipo == 3 || tipo == 8) { // sempre de frente para a câmera
		float s = length(MODEL_MATRIX[0].xyz);
		vec2 c = vec2(cos(giro), sin(giro));
		vec2 q = vec2(VERTEX.x * c.x - VERTEX.y * c.y, VERTEX.x * c.y + VERTEX.y * c.x) * s;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y, 1.0)).xyz;
	}
	vn = NORMAL;
}
void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float r = length(u);
	float a = 1.0;
	vec3 c = cor.rgb;
	if (tipo == 0) { // forma cheia, mais clara na borda
		float b = 1.0 - abs(dot(normalize(NORMAL), VIEW));
		c = mix(c, vec3(1.0), b * 0.45);
		a = 0.72 + 0.28 * b;
	} else if (tipo == 1) { // rastro do corte: cabeça brilhante, cauda que some
		float g = atan(u.x, u.y) * sentido;
		float h = mix(-1.35, 1.55, min(1.0, k * 1.7));
		float d = h - g;
		float cauda = smoothstep(2.0, 0.0, d) * step(0.0, d) * smoothstep(1.75, 1.35, abs(g));
		float miolo = mix(0.80, 0.52, smoothstep(0.0, 1.4, d) * (1.0 - smoothstep(1.4, 2.0, d)));
		float f = smoothstep(miolo, 0.93, r) * smoothstep(1.0, 0.965, r);
		a = cauda * f;
		c = mix(c, vec3(1.0), smoothstep(0.45, 0.95, a));
		a = clamp(a * 1.5, 0.0, 1.0);
	} else if (tipo == 2) { // onda de choque no chão
		float l = mix(0.30, 0.05, k);
		a = smoothstep(1.0 - l * 2.0, 1.0 - l * 0.4, r) * smoothstep(1.0, 0.985, r);
		c = mix(c, vec3(1.0), smoothstep(0.55, 1.0, a) * 0.6);
	} else if (tipo == 3) { // clarão de impacto em estrela
		float g = atan(u.y, u.x);
		float p = 0.34 + 0.62 * pow(abs(cos(g * 2.0)), 9.0) + 0.28 * pow(abs(cos(g * 4.0 + 0.7)), 14.0);
		a = smoothstep(p, p * 0.72, r);
		c = mix(c, vec3(1.0), smoothstep(p * 0.95, p * 0.45, r));
	} else if (tipo == 4) { // coluna de luz
		float b = abs(dot(normalize(NORMAL), VIEW));
		a = smoothstep(0.0, 0.75, b) * smoothstep(0.0, 0.55, UV.y);
		c = mix(c, vec3(1.0), smoothstep(0.6, 1.0, b) * 0.75);
	} else if (tipo == 5) { // círculo no chão, girando
		float g = atan(u.y, u.x) + TIME * 1.6;
		a = (0.30 + 0.45 * smoothstep(0.55, 0.8, sin(g * 5.0 + r * 9.0) * 0.5 + 0.5)) * smoothstep(1.0, 0.97, r) + smoothstep(0.90, 0.94, r) * smoothstep(1.0, 0.98, r);
	} else if (tipo == 6) { // aviso de área: borda fixa e miolo que enche
		a = smoothstep(0.93, 0.95, r) * smoothstep(1.0, 0.98, r) + 0.34 * step(r, k) + 0.10 * step(r, 1.0);
	} else if (tipo == 7) { // lua crescente
		float d = length(u - vec2(0.0, -0.42));
		a = smoothstep(1.0, 0.96, r) * smoothstep(0.86, 0.98, d);
		c = mix(c, vec3(1.0), smoothstep(0.86, 0.96, r) * 0.7);
	} else if (tipo == 8) { // brilho redondo
		a = pow(max(0.0, 1.0 - r), 1.8);
		c = mix(c, vec3(1.0), smoothstep(0.5, 1.0, a));
	} else { // barreira da defesa: favos
		vec2 p = UV * vec2(9.0, 6.0); p.x += 0.5 * step(1.0, mod(p.y, 2.0));
		vec2 q = abs(fract(p) - 0.5);
		float b = smoothstep(0.40, 0.48, max(q.x, q.y));
		float e = smoothstep(0.75, 1.0, max(abs(u.x), abs(u.y)));
		a = 0.20 + 0.5 * b + 0.7 * e + k;
		c = mix(c, vec3(1.0), e * 0.5 + k);
	}
	a *= alfa;
	ALBEDO = c * a;
	ALPHA = a * (1.0 - brilho);
}
