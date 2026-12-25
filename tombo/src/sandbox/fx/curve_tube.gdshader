shader_type spatial;
// Tubo unitário (z de 0 a 1) dobrado numa curva quadrática. Corda, elástico e o
// feixe da Mão física usam a mesma malha e o mesmo material.
render_mode cull_back, diffuse_lambert, specular_disabled;

instance uniform vec3 p0 = vec3(0.0);
instance uniform vec3 p1 = vec3(0.0, 0.0, -0.5);
instance uniform vec3 p2 = vec3(0.0, 0.0, -1.0);
instance uniform float radius = 0.03;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float glow = 0.0;    // 1 = feixe de energia
instance uniform float stripes = 0.0; // listras por metro (corda trançada)

varying float along;

void vertex() {
	float t = VERTEX.z;
	vec3 a = mix(p0, p1, t);
	vec3 b = mix(p1, p2, t);
	vec3 center = mix(a, b, t);
	vec3 dir = b - a;
	dir = length(dir) > 0.0001 ? normalize(dir) : vec3(0.0, 0.0, -1.0);
	vec3 ref = abs(dir.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 side = normalize(cross(dir, ref));
	vec3 up = cross(side, dir);
	float wave = 1.0 + glow * 0.35 * sin(t * 26.0 - TIME * 18.0);
	vec3 offset = side * VERTEX.x + up * VERTEX.y;
	VERTEX = center + offset * radius * wave;
	NORMAL = normalize(offset);
	along = t * distance(p0, p2);
}

void fragment() {
	float band = step(0.5, fract(along * stripes + UV.x));
	ALBEDO = tint.rgb * mix(1.0, 0.72, band * step(0.01, stripes));
	EMISSION = tint.rgb * glow * (0.9 + 0.5 * sin(along * 5.0 - TIME * 14.0));
	ROUGHNESS = 0.9;
}
