shader_type spatial;
render_mode specular_disabled;
// Cada torcedor pula no próprio ritmo; na ola, levantam em sequência em volta da arena.
uniform float festa = 0.0;
uniform float ola = -9.0; // de 0 a 1, a volta completa
void vertex() {
	float f = float(INSTANCE_ID) * 1.7; float s = fract(sin(float(INSTANCE_ID) * 12.9) * 437.5);
	float a = atan(MODEL_MATRIX[3].x, MODEL_MATRIX[3].z) / 6.2831853 + 0.5;
	float o = exp(-pow((ola - a - 0.12) * 14.0, 2.0)); float g = clamp(festa + o, 0.0, 1.0);
	float v = mix(2.2, 8.0 + s * 2.5, step(0.15, festa));
	float braco = smoothstep(0.62, 0.9, abs(VERTEX.x)) * smoothstep(2.2, 3.9, VERTEX.y);
	VERTEX.y -= braco * (1.0 - g) * step(0.45, s) * 1.9; // em descanso, parte da torcida fica de braços baixos
	VERTEX.x += sin(TIME * (3.0 + s * 3.0) + f) * braco * mix(0.12, 0.55, g); // e acena
	VERTEX.y += abs(sin(TIME * v + f)) * mix(0.10, 1.5, festa) + o * 1.7;
	VERTEX.x += sin(TIME * v * 0.5 + f) * 0.12 * VERTEX.y * 0.4;
	VERTEX.z += sin(TIME * 0.9 + f) * 0.05 * VERTEX.y;
}
void fragment() { ALBEDO = COLOR.rgb; }
void light() { DIFFUSE_LIGHT += (0.55 + 0.45 * smoothstep(-0.05, 0.1, dot(NORMAL, LIGHT))) * LIGHT_COLOR / PI; }
