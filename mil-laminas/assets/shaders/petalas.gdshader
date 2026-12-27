shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Pétalas caindo em volta da câmera, sem custo de processador.
uniform vec3 centro;
void vertex() {
	vec3 b = vec3(MODEL_MATRIX[3].xyz);
	float t = TIME;
	vec3 p = b + vec3(sin(t * 0.7 + b.z) * 2.0 + t * 1.3, -t * (2.0 + fract(b.x) * 1.2), cos(t * 0.6 + b.x) * 2.0);
	p.xz = mod(p.xz - centro.xz + 40.0, 80.0) - 40.0 + centro.xz;
	p.y = mod(p.y, 30.0);
	float a = t * 2.4 + b.x * 3.0; float c = t * 1.7 + b.z;
	mat3 r = mat3(vec3(cos(a), sin(a), 0.0), vec3(-sin(a), cos(a), 0.0), vec3(0.0, 0.0, 1.0)) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(c), sin(c)), vec3(0.0, -sin(c), cos(c)));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p + r * VERTEX, 1.0)).xyz;
}
void fragment() { ALBEDO = COLOR.rgb; }
