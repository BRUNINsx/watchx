shader_type particles;
// Movimento único para todos os efeitos: sai em cone na direção do nó (+Y),
// freia no ar, quica num piso plano e some. Cada efeito só muda os números.

uniform vec2 speed = vec2(2.0, 5.0);
uniform float spread = 0.6;          // 0 = reto, 1 = meia esfera
uniform float radius = 0.1;
uniform float gravity = 9.8;
uniform float drag = 0.5;
uniform vec2 size = vec2(0.1, 0.2);
uniform vec3 shape = vec3(1.0);
uniform float grow = 0.0;            // quanto cresce até morrer (fumaça)
uniform float shrink = 0.0;          // 1 = some encolhendo (caco)
uniform float spin = 0.0;            // rad/s
uniform bool tumble = false;         // gira em 3D (caco) ou só no plano (tufo)
uniform float bounce = -1.0;         // < 0 atravessa o piso
uniform float floor_y = -10000.0;
uniform vec4 color_a : source_color = vec4(1.0);
uniform vec4 color_b : source_color = vec4(1.0);
uniform vec4 color_end : source_color = vec4(1.0);
uniform float end_mix = 0.0;         // quanto a cor caminha para color_end
uniform vec4 tint = vec4(1.0);        // cor do chão que levantou
uniform float rainbow = 0.0;
uniform float power = 1.0;           // força da batida
uniform float bulk = 1.0;            // escala do efeito inteiro (explosão pequena ou grande)
uniform float squash = 0.0;          // 1 = sai rente ao chão

float rnd(uint n, uint s) {
	n = (n + s * 7919u) * 1103515245u + 12345u;
	n = (n ^ (n >> 15u)) * 2654435761u;
	n = n ^ (n >> 13u);
	return float(n & 0xFFFFFFu) / 16777215.0;
}

mat3 turn(vec3 k, float a) {
	float c = cos(a), s = sin(a), t = 1.0 - c;
	return mat3(vec3(t * k.x * k.x + c, t * k.x * k.y + s * k.z, t * k.x * k.z - s * k.y),
		vec3(t * k.x * k.y - s * k.z, t * k.y * k.y + c, t * k.y * k.z + s * k.x),
		vec3(t * k.x * k.z + s * k.y, t * k.y * k.z - s * k.x, t * k.z * k.z + c));
}

void start() {
	uint n = NUMBER + RANDOM_SEED;
	float around = rnd(n, 1u) * TAU;
	float lean = sqrt(rnd(n, 2u)) * spread * PI * 0.5;
	vec3 dir = vec3(cos(around) * sin(lean), cos(lean), sin(around) * sin(lean));
	dir.y *= 1.0 - squash;
	mat3 face = mat3(normalize(EMISSION_TRANSFORM[0].xyz), normalize(EMISSION_TRANSFORM[1].xyz), normalize(EMISSION_TRANSFORM[2].xyz));
	VELOCITY = face * dir * mix(speed.x, speed.y, rnd(n, 3u)) * power * bulk;
	vec3 off = (vec3(rnd(n, 4u), rnd(n, 5u), rnd(n, 6u)) - 0.5) * 2.0 * radius * bulk;
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = EMISSION_TRANSFORM[3].xyz + off;
	COLOR = mix(color_a, color_b, rnd(n, 7u)) * tint;
	if (rainbow > 0.0) {
		vec3 hue = clamp(abs(fract(rnd(n, 8u) + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
		COLOR.rgb = mix(COLOR.rgb, mix(vec3(1.0), hue, 0.8), rainbow);
	}
	CUSTOM = vec4(rnd(n, 9u) * TAU, 0.0, rnd(n, 10u), COLOR.a);
	USERDATA1 = vec4(normalize(vec3(rnd(n, 11u), rnd(n, 12u), rnd(n, 13u)) - 0.499), rnd(n, 14u));
	USERDATA2 = vec4(COLOR.rgb, 0.0);
}

void process() {
	CUSTOM.y += DELTA / LIFETIME;
	float age = clamp(CUSTOM.y, 0.0, 1.0);
	VELOCITY.y -= gravity * DELTA;
	VELOCITY *= exp(-drag * DELTA);
	float s = mix(size.x, size.y, USERDATA1.w) * bulk;
	if (bounce >= 0.0 && TRANSFORM[3].y < floor_y + s * 0.3 && VELOCITY.y < 0.0) {
		TRANSFORM[3].y = floor_y + s * 0.3;
		VELOCITY.y *= -bounce;
		VELOCITY.xz *= 0.55;
	}
	CUSTOM.x += spin * (USERDATA1.w - 0.5) * 2.0 * DELTA * (bounce >= 0.0 ? clamp(length(VELOCITY) * 0.4, 0.0, 1.0) : 1.0);
	s *= 1.0 + grow * (1.0 - pow(1.0 - age, 2.0));
	s *= 1.0 - shrink * smoothstep(0.7, 1.0, age);
	vec3 pos = TRANSFORM[3].xyz;
	mat3 b = tumble ? turn(normalize(USERDATA1.xyz + vec3(0.001)), CUSTOM.x) : mat3(1.0);
	TRANSFORM = mat4(vec4(b[0] * s * shape.x, 0.0), vec4(b[1] * s * shape.y, 0.0), vec4(b[2] * s * shape.z, 0.0), vec4(pos, 1.0));
	COLOR.rgb = mix(USERDATA2.rgb, color_end.rgb, end_mix * age);
	COLOR.a = CUSTOM.w * (shrink > 0.0 ? 1.0 : smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(0.35, 1.0, age)));
}
