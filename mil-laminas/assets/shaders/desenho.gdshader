shader_type spatial;
// Luz em degraus, como desenho animado. A cor vem dos vértices.
render_mode specular_disabled;
#include "res://assets/shaders/mexe.gdshaderinc"
uniform vec4 tinta : source_color = vec4(1.0);
uniform float tingir : hint_range(0.0, 1.0) = 0.0;
uniform float clarao : hint_range(0.0, 1.0) = 0.0;
uniform vec3 pele = vec3(0.9, 0.7, 0.55);
uniform float olhos = 1.0; // 0 fechado, 1 aberto
uniform float boca = 0.0;  // 0 fechada, 1 gritando
varying float parte;
void vertex() { parte = UV.y; mexe(VERTEX, UV, MODEL_MATRIX[3].xyz); }
void fragment() {
	vec3 c = COLOR.rgb;
	if (parte > 0.9) { // rosto: a pálpebra desce e a boca abre só trocando a cor
		if (parte < 2.1) {
			float v = (parte - 1.5) * 2.0; float p = mix(-0.62, 1.05, olhos);
			if (v > p) c = pele * 0.96;
			if (olhos < 0.93 && abs(v - p) < 0.13) c = vec3(0.11, 0.07, 0.09);
		} else if (parte < 4.1) {
			float v = (parte - 3.5) * 2.0; if (abs(v) < boca) c = v < -boca * 0.25 ? vec3(0.78, 0.34, 0.34) : vec3(0.30, 0.07, 0.10);
		} else if (parte < 5.5) { if (olhos < 0.75) c = pele * 0.96; }
		else if (boca > 0.12) c = vec3(0.30, 0.07, 0.10);
	}
	c = mix(c, tinta.rgb, tingir);
	ALBEDO = c;
	float borda = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * borda * 0.45 + vec3(1.0, 0.95, 0.85) * clarao;
}
void light() {
	float d = dot(NORMAL, LIGHT);
	float s = smoothstep(-0.03, 0.05, d) * 0.72 + smoothstep(0.52, 0.6, d) * 0.28;
	DIFFUSE_LIGHT += s * min(ATTENUATION, 1.0) * LIGHT_COLOR / PI;
}
