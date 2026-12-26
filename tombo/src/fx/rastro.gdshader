shader_type particles;
// Estilhaços em chamas deixando rastro. Cada grupo de partículas divide o mesmo
// lançamento; a posição sai da conta do arremesso, então cada tufo nasce no
// ponto e na hora em que o estilhaço passou ali. Um emissor, um desenho.

uniform float groups = 6.0;
uniform float flight = 1.45;          // s de voo do estilhaço
uniform float puff_life = 1.1;
uniform vec2 speed = vec2(7.0, 13.0);
uniform vec2 size = vec2(0.6, 1.05);
uniform float gravity = 11.0;
uniform float bulk = 1.0;
uniform float power = 1.0;
uniform float total = 130.0;
uniform float floor_y = -10000.0;
uniform vec4 color_a : source_color = vec4(0.16, 0.15, 0.15, 0.85);

float rnd(uint n, uint s) {
	n = (n + s * 7919u) * 1103515245u + 12345u;
	n = (n ^ (n >> 15u)) * 2654435761u;
	n = n ^ (n >> 13u);
	return float(n & 0xFFFFFFu) / 16777215.0;
}

void start() {
	float g = mod(float(NUMBER), groups);
	uint seed = uint(g) + RANDOM_SEED;
	float along = floor(float(NUMBER) / groups) / max(floor(total / groups) - 1.0, 1.0);
	float t = along * flight;
	float around = (g + rnd(seed, 1u) * 0.8) / groups * TAU;
	float lean = mix(0.25, 1.15, rnd(seed, 2u));
	vec3 v = vec3(cos(around) * sin(lean), cos(lean), sin(around) * sin(lean)) * mix(speed.x, speed.y, rnd(seed, 3u)) * mix(bulk, 1.0, 0.4);
	vec3 p = EMISSION_TRANSFORM[3].xyz + v * t - vec3(0.0, 0.5 * gravity * t * t, 0.0);
	if (p.y < floor_y) {
		p.y = -20000.0;
	}
	uint own = NUMBER + RANDOM_SEED;
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = p + (vec3(rnd(own, 4u), rnd(own, 5u), rnd(own, 6u)) - 0.5) * 0.12;
	VELOCITY = v * 0.05 + vec3(0.0, 0.5, 0.0);
	COLOR = color_a;
	CUSTOM = vec4(rnd(own, 7u) * TAU, 0.0, rnd(own, 8u), 0.0);
	USERDATA1 = vec4(t, along, 0.0, 0.0);
	TRANSFORM[0].xyz *= 0.0;
	TRANSFORM[1].xyz *= 0.0;
	TRANSFORM[2].xyz *= 0.0;
}

void process() {
	USERDATA1.z += DELTA;
	float age = (USERDATA1.z - USERDATA1.x) / puff_life;
	float s = 0.0;
	if (age > 0.0 && age < 1.0) {
		s = mix(size.x, size.y, CUSTOM.z) * bulk * (1.0 - 0.55 * USERDATA1.y) * (0.6 + 1.1 * sqrt(age));
	} else {
		VELOCITY = vec3(0.0);
	}
	CUSTOM.y = clamp(age, 0.0, 1.0);
	TRANSFORM[0].xyz = vec3(s, 0.0, 0.0);
	TRANSFORM[1].xyz = vec3(0.0, s, 0.0);
	TRANSFORM[2].xyz = vec3(0.0, 0.0, s);
}
