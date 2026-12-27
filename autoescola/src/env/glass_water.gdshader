shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Água no para-brisa (ou na viseira). Cada ponto sabe há quanto tempo a borracha
// passou nele; gotas nascem, crescem e se juntam numa película leitosa.
uniform vec3 tint : source_color;
uniform float level;           // quanto o vidro pode acumular, 0..1
uniform float rate;            // enchimento por segundo
uniform float clock;
uniform float rush;            // vento: 0 a gota escorre para baixo, 1 sobe
uniform float up_scale = 1.0;  // altura do veículo -> comprimento sobre o vidro
uniform float front = -1e4;    // só o vidro à frente deste z
uniform vec4 pivots;           // xy de cada braço
uniform vec4 arm;              // ângulo de repouso, curso, raio interno e externo
uniform float passed[24];      // relógio da última passada em cada fatia do curso
varying vec3 spot;
varying float ahead;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float since(vec2 p, vec2 pivot) {
	vec2 d = p - pivot;
	float r = length(d);
	float k = (atan(d.y, d.x) - arm.x) / arm.y;
	if (r < arm.z || r > arm.w || k < 0.0 || k > 1.0) {
		return 1e3;
	}
	float at = k * 23.0;
	int i = int(at);
	return clock - mix(passed[i], passed[min(i + 1, 23)], fract(at));
}

// Uma gota por célula, com sorteio de lugar, tamanho e hora de nascer.
vec2 drops(vec2 p, float cell, float wet, float seed) {
	vec2 g = p / cell;
	vec2 id = floor(g);
	float born = hash(id + seed);
	float grown = smoothstep(born * 0.9, born * 0.9 + 0.25, wet);
	vec2 mid = vec2(hash(id + seed + 3.1), hash(id + seed + 7.7)) * 0.5 + 0.25;
	vec2 q = (fract(g) - mid) * vec2(1.15, 0.9);
	float r = (0.12 + 0.17 * hash(id + seed + 5.3)) * grown + 1e-4;
	float inside = smoothstep(r, r * 0.72, length(q)) * step(0.02, grown);
	return vec2(inside, clamp(q.y / r * 0.5 + 0.5, 0.0, 1.0));
}

void vertex() {
	spot = VERTEX;
	ahead = abs(NORMAL.z);
}

void fragment() {
	if (front > -1e3 && (spot.z > front || ahead < 0.25)) {
		discard;
	}
	vec2 p = vec2(spot.x, spot.y * up_scale);
	float age = 1e3;
	if (arm.w > 0.0) {
		age = min(since(p, pivots.xy), since(p, pivots.zw));
	}
	float wet = level * (1.0 - exp(-max(age, 0.0) * rate));
	vec2 fine = drops(p, 0.011, wet * 1.15, 1.0);
	vec2 big = drops(p + vec2(0.004, 0.0), 0.028, wet * wet, 17.0);
	// Fios que correm: para baixo devagar, para cima com o vento.
	float lane = floor(p.x / 0.034);
	float run = p.y * 2.2 + clock * mix(0.35, -1.5, rush) * (0.6 + 0.8 * hash(vec2(lane, 2.0))) + hash(vec2(lane, 9.0)) * 7.0;
	float head = fract(run);
	float wave = sin(p.y * 38.0 + lane * 4.0) * 0.12;
	float lined = smoothstep(0.16, 0.05, abs(fract(p.x / 0.034) - 0.5 + wave)) * smoothstep(0.35, 1.0, mix(1.0 - head, head, rush)) * step(hash(vec2(lane, floor(run))), wet * 0.75);
	float mask = max(max(fine.x, big.x), lined * 0.7);
	float shade = big.x > 0.3 ? big.y : (fine.x > 0.3 ? fine.y : 0.5);
	// Gota é lente: mostra o céu embaixo e o chão em cima.
	vec3 lens = tint * mix(1.25, 0.42, shade);
	float film = wet * wet * (0.52 + 0.14 * sin(p.x * 23.0 + sin(p.y * 17.0) * 2.0));
	ALBEDO = mix(tint * 0.92, lens, mask);
	ALPHA = clamp(max(film, mask * 0.72), 0.0, 0.9);
}
