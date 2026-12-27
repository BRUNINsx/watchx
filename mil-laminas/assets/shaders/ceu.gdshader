shader_type sky;
// Fim de tarde pintado: degradê, sol e nuvens em camadas chapadas.
uniform vec3 alto : source_color = vec3(0.20, 0.47, 0.66);
uniform vec3 meio : source_color = vec3(0.53, 0.78, 0.80);
uniform vec3 baixo : source_color = vec3(1.0, 0.86, 0.66);
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(baixo, meio, smoothstep(0.0, 0.22, h));
	c = mix(c, alto, smoothstep(0.18, 0.75, h));
	vec3 s = normalize(vec3(-0.55, 0.42, -0.72));
	float k = dot(d, s);
	c = mix(c, vec3(1.0, 0.95, 0.80), smoothstep(0.9965, 0.9972, k));
	c += vec3(1.0, 0.72, 0.40) * pow(max(k, 0.0), 40.0) * 0.35;
	if (d.y > 0.02) {
		vec2 p = d.xz / (d.y + 0.16);
		float n = texture(grao, p * vec2(0.055, 0.11) + TIME * 0.0011).r * 0.65 + texture(grao, p * 0.21 - TIME * 0.0007).r * 0.35;
		float m = smoothstep(0.02, 0.12, d.y);
		c = mix(c, mix(baixo, vec3(1.0), 0.45), smoothstep(0.545, 0.565, n) * m * 0.75);
		c = mix(c, vec3(1.0, 0.99, 0.95), smoothstep(0.60, 0.62, n) * m * 0.8);
	}
	COLOR = c;
}
