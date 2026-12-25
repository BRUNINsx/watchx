// Amassados no espaço do carro. A conta é a mesma de VehicleDents.displace().
uniform int dent_count = 0;
uniform vec4 dent_point[16];   // xyz posição, w raio
uniform vec4 dent_push[16];    // xyz direção, w profundidade
instance uniform vec3 part_offset = vec3(0.0);

// Devolve o deslocamento; `crush` sai 0..1 para o amarrotado da normal.
vec3 dent_offset(vec3 p, out float crush) {
	vec3 sum = vec3(0.0);
	crush = 0.0;
	for (int i = 0; i < dent_count; i++) {
		vec3 d = dent_push[i].xyz;
		float depth = dent_push[i].w;
		vec3 rel = p - dent_point[i].xyz;
		float along = dot(rel, d);
		float r = dent_point[i].w;
		float fall = 1.0 - smoothstep(r * 0.45, r, length(rel - d * along));
		float k = fall * clamp(1.0 - along / (depth * 2.4 + 0.12), 0.0, 1.0);
		sum += d * (depth * k);
		crush = max(crush, k * smoothstep(0.01, 0.14, depth));
	}
	// Dobras da chapa: ondas curtas, mais fortes onde cedeu mais.
	vec3 w = sin(p.zxy * vec3(31.0, 27.0, 37.0) + p.yzx * 19.0);
	sum += w * w.yzx * crush * 0.022;
	return sum;
}
