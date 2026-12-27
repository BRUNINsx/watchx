shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Faíscas: posição, velocidade e nascimento vão uma vez; o resto do voo é conta da placa de vídeo.
// Na matriz da cópia: [0][0] tamanho, [1][1] gravidade, [2][2] duração. No dado extra: velocidade e hora.
uniform float agora = 0.0;
varying float vida;
void vertex() {
	float tam = MODEL_MATRIX[0][0]; float g = MODEL_MATRIX[1][1]; float dur = MODEL_MATRIX[2][2];
	float t = agora - INSTANCE_CUSTOM.w;
	float q = clamp(t / dur, 0.0, 1.0);
	vec3 v = INSTANCE_CUSTOM.xyz;
	vec3 p = MODEL_MATRIX[3].xyz + v * (t - 0.35 * t * t / dur) - vec3(0.0, 0.5 * g * t * t, 0.0);
	p.y = max(p.y, 0.15);
	vec3 vt = (VIEW_MATRIX * vec4(v * (1.0 - 0.7 * q) - vec3(0.0, g * t, 0.0), 0.0)).xyz;
	vec2 d = length(vt.xy) > 0.5 ? normalize(vt.xy) : vec2(0.0, 1.0);
	float s = tam * (1.0 - q) * step(0.0, t) * step(t, dur);
	float e = 1.0 + min(length(vt.xy) * 0.10, 2.6);
	vec4 o = VIEW_MATRIX * vec4(p, 1.0);
	o.xy += (d * VERTEX.y * e + vec2(d.y, -d.x) * VERTEX.x) * s;
	VERTEX = (inverse(MODELVIEW_MATRIX) * o).xyz;
	vida = q;
}
void fragment() { ALBEDO = mix(vec3(1.0), COLOR.rgb, smoothstep(0.0, 0.25, vida)); }
