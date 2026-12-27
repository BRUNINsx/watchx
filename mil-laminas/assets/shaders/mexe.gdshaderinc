// O que balança sozinho na placa de vídeo: usado pelo desenho e pelo contorno, para o traço acompanhar.
uniform vec3 balanco = vec3(0.0); // para onde cabelo e panos são puxados, no espaço do corpo
uniform float vento = 0.0;
uniform float arvore = 0.0;       // copa que balança: só no cenário
uniform float capim = 0.0;
void mexe(inout vec3 v, vec2 uv, vec3 mundo) {
	if (uv.x > 0.0) v += balanco * uv.x + vec3(sin(TIME * 5.3 + v.y * 11.0), 0.25 * sin(TIME * 7.1 + v.x * 9.0), cos(TIME * 4.3 + v.y * 9.0)) * vento * uv.x * 0.05;
	if (capim > 0.0) v.xz += vec2(sin(TIME * 1.8 + mundo.x * 0.35 + mundo.z * 0.2), cos(TIME * 1.4 + mundo.z * 0.3)) * capim * v.y * v.y;
	if (arvore > 0.0) { float h = max(v.y - 1.0, 0.0); v.x += (sin(TIME * 0.9 + mundo.x * 0.05 + mundo.z * 0.04) + 0.35 * sin(TIME * 2.7 + v.y + mundo.x)) * arvore * h; v.z += cos(TIME * 0.7 + mundo.z * 0.06 + v.x * 0.2) * arvore * h * 0.6; }
}
